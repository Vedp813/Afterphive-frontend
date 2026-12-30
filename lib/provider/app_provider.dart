import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/models.dart';
import '../service/api_service.dart';
import '../service/firebase_auth_service.dart';
import '../service/notification_service.dart';

class AppProvider extends ChangeNotifier with WidgetsBindingObserver {
  static const String _kAccessToken = 'afterphive_access_token';
  static const String _kRefreshToken = 'afterphive_refresh_token';
  static const String _kCachedUser = 'afterphive_cached_user';
  static const String _kCachedFeed = 'afterphive_cached_feed_v2';
  static const String _kCachedGroups = 'afterphive_cached_groups_v2';
  static const String _kCachedChats = 'afterphive_cached_chats_v2';
  static const String _kCachedMatches = 'afterphive_cached_matches_v2';
  static const String _kCachedTonight = 'afterphive_cached_tonight_v2';
  static const String _kPendingActions = 'afterphive_pending_actions_v2';
  static const String _kAcknowledgedMatches = 'afterphive_ack_matches_v2';
  static const String _kThemeMode = 'afterphive_theme_mode_v2';
  static const String _kNotifPrimerDone = 'afterphive_notif_primer_done_v2';
  static const String _kCustomApiUrl = 'afterphive_custom_api_url';
  static const int dailyLikesMax = 10;

  final ApiService api = ApiService();

  bool _initializing = true;
  bool _busy = false;
  bool _isReconnectingBannerVisible = false;
  ThemeMode _themeMode = ThemeMode.light;
  bool _notifPrimerDone = false;
  bool _pendingNotifPrimerPrompt = false;
  String? _pendingGamePassShortCode;
  int _sessionEpoch = 0;
  bool _observerAttached = false;

  UserProfile? _currentUser;
  HobbyCatalog _catalog = HobbyCatalog.fallback;

  List<UserProfile> _discoverFeed = [];
  List<TonightBeacon> _tonightBeacons = [];
  List<UserProfile> _freeTonightPlayers = [];
  bool _loadingFeed = false;
  String _selectedHobbyFilter = 'All';
  int _dailyLikesRemaining = dailyLikesMax;

  List<UserProfile> _likesYou = [];
  List<MatchItem> _matches = [];
  List<ConversationItem> _myConversations = [];
  List<ConversationItem> _publicGroups = [];
  List<GroupInviteItem> _pendingGroupInvites = [];
  final Set<String> _acknowledgedMatchConvIds = {};
  final List<SwipeResult> _matchCelebrationQueue = [];
  List<Map<String, dynamic>> _pendingOfflineQueue = [];
  bool _flushingQueue = false;

  bool _loadingGroups = false;
  bool _loadingChats = false;
  bool _disposed = false;
  Timer? _slowBannerTimer;
  Timer? _backoffTimer;

  @override
  void dispose() {
    _disposed = true;
    if (_observerAttached) {
      WidgetsBinding.instance.removeObserver(this);
      _observerAttached = false;
    }
    _slowBannerTimer?.cancel();
    _backoffTimer?.cancel();
    unawaited(NotificationService.closeSocketOnly());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_disposed &&
        _currentUser != null &&
        _pendingOfflineQueue.isNotEmpty) {
      unawaited(flushPendingOfflineQueue());
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  bool get initializing => _initializing;
  bool get busy => _busy;
  bool get isReconnectingBannerVisible => _isReconnectingBannerVisible;
  ThemeMode get themeMode => _themeMode;
  int get pendingOfflineActionsCount {
    final uid = _currentUser?.id ?? '';
    if (uid.isEmpty) return 0;
    return _pendingOfflineQueue
        .where((m) => (m['user_id'] ?? '').toString() == uid)
        .length;
  }
  bool get shouldShowNotificationPrimer =>
      _pendingNotifPrimerPrompt && !_notifPrimerDone && !isGuest;

  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isGuest => _currentUser?.isGuest == true;
  bool get needsOnboarding =>
      _currentUser != null &&
      (!_currentUser!.onboardingCompleted || _currentUser!.hobbies.isEmpty);

  HobbyCatalog get catalog => _catalog;
  List<UserProfile> get discoverFeed => _discoverFeed;
  List<TonightBeacon> get tonightBeacons => _tonightBeacons;
  List<UserProfile> get freeTonightPlayers => _freeTonightPlayers;
  bool get loadingFeed => _loadingFeed;
  String get selectedHobbyFilter => _selectedHobbyFilter;
  int get dailyLikesRemaining => _dailyLikesRemaining;
  bool get hasLikesRemaining => _dailyLikesRemaining > 0;

  SwipeResult? get nextQueuedMatchCelebration =>
      _matchCelebrationQueue.isEmpty ? null : _matchCelebrationQueue.first;

  String? get pendingGamePassShortCode => _pendingGamePassShortCode;

  void setPendingGamePassShortCode(String? code) {
    final clean = (code ?? '').trim();
    if (clean.isEmpty || clean == _pendingGamePassShortCode) return;
    _pendingGamePassShortCode = clean;
    notifyListeners();
  }

  String? takePendingGamePassShortCode() {
    final code = _pendingGamePassShortCode;
    _pendingGamePassShortCode = null;
    return code;
  }

  void popQueuedMatchCelebration() {
    if (_matchCelebrationQueue.isNotEmpty) {
      _matchCelebrationQueue.removeAt(0);
      notifyListeners();
    }
  }

  /// Server-synced unread messages + unacknowledged fresh matches.
  int get totalMessagesBadgeCount {
    int count = 0;
    for (final c in _myConversations) {
      count += c.unreadCount;
    }
    for (final m in _matches) {
      if (!m.hasMessages &&
          !_acknowledgedMatchConvIds.contains(m.conversationId)) {
        count += 1;
      }
    }
    return count;
  }

  String get resetCountdownText {
    final now = DateTime.now();
    var next5pm = DateTime(now.year, now.month, now.day, 17);
    if (!now.isBefore(next5pm)) {
      next5pm = next5pm.add(const Duration(days: 1));
    }
    final diff = next5pm.difference(now);
    final hrs = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    if (hrs > 0) {
      return '5:00 PM (in ${hrs}h ${mins}m)';
    }
    return '5:00 PM (in ${mins <= 0 ? 1 : mins}m)';
  }

  List<UserProfile> get likesYou => _likesYou;
  List<MatchItem> get matches => _matches;
  List<ConversationItem> get myConversations => _myConversations;
  List<ConversationItem> get publicGroups => _publicGroups;
  List<GroupInviteItem> get pendingGroupInvites => _pendingGroupInvites;
  bool get loadingGroups => _loadingGroups;
  bool get loadingChats => _loadingChats;

  /// < 50ms Local-First Non-Blocking Boot Coordinator:
  /// Hydrates strictly from local SharedPreferences and renders AuthScreen or cached MainShell
  /// immediately with ZERO network calls blocking first paint!
  Future<void> initialize() async {
    if (!_observerAttached) {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    }
    NotificationService.onNotificationReceived = () {
      if (_currentUser != null) {
        loadLikesYouAndMatches();
        loadConversations();
        loadPendingGroupInvites();
      }
    };

    api.onTokensRefreshed = (access, refresh) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAccessToken, access);
      if (refresh.isNotEmpty) {
        await prefs.setString(_kRefreshToken, refresh);
      }
    };

    final prefs = await SharedPreferences.getInstance();

    // 1. Restore ThemeMode preference
    final savedTheme = prefs.getString(_kThemeMode) ?? 'light';
    if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
    } else if (savedTheme == 'system') {
      _themeMode = ThemeMode.system;
    } else {
      _themeMode = ThemeMode.light;
    }
    _notifPrimerDone = prefs.getBool(_kNotifPrimerDone) ?? false;

    // 2. Restore server base URL safely
    final savedUrl = prefs.getString(_kCustomApiUrl);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      final isStaleLocal = productionRenderUrl.isNotEmpty &&
          (savedUrl.contains('127.0.0.1') ||
              savedUrl.contains('localhost') ||
              savedUrl.contains('10.0.2.2'));
      if (isStaleLocal) {
        await prefs.remove(_kCustomApiUrl);
        api.setBaseUrl(defaultBaseUrl);
      } else {
        api.setBaseUrl(savedUrl);
      }
    }

    // 3. Hydrate persisted user + cached feed/squads/chats/queue from local disk in < 30ms
    final access = prefs.getString(_kAccessToken);
    final refresh = prefs.getString(_kRefreshToken);
    final cachedUserJson = prefs.getString(_kCachedUser);

    if (access != null &&
        access.isNotEmpty &&
        cachedUserJson != null &&
        cachedUserJson.isNotEmpty) {
      api.setTokens(accessToken: access, refreshToken: refresh);
      try {
        _currentUser = UserProfile.fromJson(
          jsonDecode(cachedUserJson) as Map<String, dynamic>,
        );
      } catch (_) {}
      _hydrateCachedCollectionsFromPrefs(prefs);
      await _loadLocalDailyLikes(prefsOverride: prefs);
    } else {
      // Clear partial orphan token if user cache doesn't exist
      api.setTokens(accessToken: null, refreshToken: null);
      _currentUser = null;
      unawaited(api.warmUpServer());
    }

    // Render first screen IMMEDIATELY — zero network calls blocking cold start!
    _initializing = false;
    notifyListeners();

    if (_currentUser != null && access != null && access.isNotEmpty) {
      unawaited(_syncSessionInBackground());
    } else {
      unawaited(_loadCatalogSilently());
    }
  }

  void _hydrateCachedCollectionsFromPrefs(SharedPreferences prefs) {
    try {
      final feedStr = prefs.getString(_kCachedFeed);
      if (feedStr != null && feedStr.isNotEmpty) {
        final raw = jsonDecode(feedStr) as List<dynamic>;
        _discoverFeed = raw
            .whereType<Map<String, dynamic>>()
            .map(UserProfile.fromJson)
            .toList();
      }
      final grpStr = prefs.getString(_kCachedGroups);
      if (grpStr != null && grpStr.isNotEmpty) {
        final raw = jsonDecode(grpStr) as List<dynamic>;
        _publicGroups = raw
            .whereType<Map<String, dynamic>>()
            .map(ConversationItem.fromJson)
            .toList();
      }
      final chatStr = prefs.getString(_kCachedChats);
      if (chatStr != null && chatStr.isNotEmpty) {
        final raw = jsonDecode(chatStr) as List<dynamic>;
        _myConversations = raw
            .whereType<Map<String, dynamic>>()
            .map(ConversationItem.fromJson)
            .toList();
      }
      final matchStr = prefs.getString(_kCachedMatches);
      if (matchStr != null && matchStr.isNotEmpty) {
        final raw = jsonDecode(matchStr) as List<dynamic>;
        _matches = raw
            .whereType<Map<String, dynamic>>()
            .map(MatchItem.fromJson)
            .toList();
      }
      final tonightStr = prefs.getString(_kCachedTonight);
      if (tonightStr != null && tonightStr.isNotEmpty) {
        final raw = jsonDecode(tonightStr) as List<dynamic>;
        _tonightBeacons = raw
            .whereType<Map<String, dynamic>>()
            .map(TonightBeacon.fromJson)
            .toList();
      }
      final queueStr = prefs.getString(_kPendingActions);
      if (queueStr != null && queueStr.isNotEmpty) {
        final raw = jsonDecode(queueStr) as List<dynamic>;
        _pendingOfflineQueue = raw
            .whereType<Map<String, dynamic>>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }
      final ackList = prefs.getStringList(_kAcknowledgedMatches);
      if (ackList != null) {
        _acknowledgedMatchConvIds
          ..clear()
          ..addAll(ackList);
      }
    } catch (_) {}
  }

  Future<void> _syncSessionInBackground() async {
    _slowBannerTimer?.cancel();
    _slowBannerTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!_disposed && _currentUser != null) {
        _isReconnectingBannerVisible = true;
        notifyListeners();
      }
    });

    const backoffs = [
      Duration(milliseconds: 500),
      Duration(milliseconds: 1500),
      Duration(milliseconds: 3500),
    ];

    try {
      UserProfile? freshUser;
      for (int attempt = 0; attempt <= backoffs.length; attempt++) {
        if (_disposed) return;
        try {
          freshUser = await api.getMe(
            timeoutOverride: const Duration(seconds: 12),
          );
          break;
        } on ApiException catch (e) {
          if (_disposed) return;
          if (e.statusCode == 401) {
            await logout();
            return;
          }
          if (attempt < backoffs.length) {
            final completer = Completer<void>();
            _backoffTimer?.cancel();
            _backoffTimer = Timer(backoffs[attempt], () {
              if (!completer.isCompleted) completer.complete();
            });
            await completer.future;
          }
        }
      }

      if (!_disposed && freshUser != null) {
        _currentUser = freshUser;
        await _cacheUser(freshUser);
        NotificationService.connectForUser(api, requestOsPermission: false);
        unawaited(_loadCatalogSilently());
        await flushPendingOfflineQueue();
        if (!needsOnboarding) {
          await refreshAllData();
        }
      }
    } finally {
      _slowBannerTimer?.cancel();
      _backoffTimer?.cancel();
      if (_isReconnectingBannerVisible) {
        _isReconnectingBannerVisible = false;
      }
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final val = mode == ThemeMode.dark
        ? 'dark'
        : (mode == ThemeMode.system ? 'system' : 'light');
    await prefs.setString(_kThemeMode, val);
  }

  void triggerDeferredNotificationPrimerIfEligible() {
    if (!_notifPrimerDone && !isGuest && !_pendingNotifPrimerPrompt) {
      _pendingNotifPrimerPrompt = true;
      notifyListeners();
    }
  }

  Future<void> completeNotificationPrimer({required bool enableAlerts}) async {
    _pendingNotifPrimerPrompt = false;
    _notifPrimerDone = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifPrimerDone, true);
    if (enableAlerts) {
      await NotificationService.requestSystemPushPermission(api);
    }
  }

  Future<void> _enqueueOfflineAction(Map<String, dynamic> action) async {
    final uid = _currentUser?.id ?? '';
    if (_currentUser == null || isGuest || uid.isEmpty) {
      return;
    }
    final stamped = <String, dynamic>{
      'action_id':
          'act_${DateTime.now().microsecondsSinceEpoch}_${_pendingOfflineQueue.length}',
      'user_id': uid,
      ...action,
    };
    _pendingOfflineQueue.add(stamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPendingActions, jsonEncode(_pendingOfflineQueue));
    notifyListeners();
  }

  Future<void> flushPendingOfflineQueue() async {
    if (_flushingQueue || _pendingOfflineQueue.isEmpty || _currentUser == null) {
      return;
    }
    _flushingQueue = true;
    final startEpoch = _sessionEpoch;
    final activeUid = _currentUser!.id;
    try {
      final completedIds = <String>{};
      final snapshot = List<Map<String, dynamic>>.from(_pendingOfflineQueue);
      for (final item in snapshot) {
        if (_disposed || _sessionEpoch != startEpoch || _currentUser == null) {
          return;
        }
        final actionId = (item['action_id'] ?? '').toString();
        final itemUid = (item['user_id'] ?? '').toString();
        if (itemUid.isEmpty) {
          if (actionId.isNotEmpty) completedIds.add(actionId);
          continue;
        }
        if (itemUid != activeUid) {
          continue;
        }
        try {
          final kind = (item['kind'] ?? '').toString();
          if (kind == 'swipe') {
            final res = await api.sendSwipe(
              targetUserId: (item['target_user_id'] ?? '').toString(),
              action: (item['action'] ?? 'pass').toString(),
              note: item['note']?.toString(),
              hobbyFocus: item['hobby_focus']?.toString(),
            );
            if (_sessionEpoch == startEpoch && res.matched) {
              _matchCelebrationQueue.add(res);
            }
          } else if (kind == 'text_message') {
            await api.sendTextMessage(
              (item['conversation_id'] ?? '').toString(),
              (item['text'] ?? '').toString(),
              clientMessageId: item['client_message_id']?.toString(),
            );
          } else if (kind == 'rsvp') {
            await api.togglePlanRsvp(
              (item['conversation_id'] ?? '').toString(),
              (item['message_id'] ?? '').toString(),
            );
          }
          if (actionId.isNotEmpty) {
            completedIds.add(actionId);
          }
        } on ApiException catch (e) {
          if (!e.isOffline && actionId.isNotEmpty) {
            completedIds.add(actionId);
          }
        }
      }
      if (_sessionEpoch == startEpoch) {
        _pendingOfflineQueue = _pendingOfflineQueue
            .where((m) => !completedIds.contains((m['action_id'] ?? '').toString()))
            .toList();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPendingActions, jsonEncode(_pendingOfflineQueue));
        notifyListeners();
      }
    } finally {
      _flushingQueue = false;
    }
  }

  Future<void> _loadCatalogSilently() async {
    try {
      _catalog = await api.fetchHobbyCatalog();
      notifyListeners();
    } catch (_) {}
  }

  String _afterPhiveCycleKey() {
    final shifted = DateTime.now().subtract(const Duration(hours: 17));
    final m = shifted.month.toString().padLeft(2, '0');
    final d = shifted.day.toString().padLeft(2, '0');
    return '${shifted.year}-$m-$d';
  }

  String _likesPrefKey(String userId) =>
      'afterphive_5pm_likes_used_${userId}_${_afterPhiveCycleKey()}';

  Future<void> _loadLocalDailyLikes({SharedPreferences? prefsOverride}) async {
    final uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) {
      _dailyLikesRemaining = dailyLikesMax;
      return;
    }
    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    final used = prefs.getInt(_likesPrefKey(uid)) ?? 0;
    _dailyLikesRemaining = (dailyLikesMax - used).clamp(0, dailyLikesMax);
  }

  Future<void> _saveLocalDailyLikesRemaining(int remaining) async {
    final clamped = remaining.clamp(0, dailyLikesMax);
    _dailyLikesRemaining = clamped;
    final uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_likesPrefKey(uid), dailyLikesMax - clamped);
  }

  Future<void> _persistAuthPayload(Map<String, dynamic> payload) async {
    final access = (payload['access_token'] ?? '').toString();
    final refresh = (payload['refresh_token'] ?? '').toString();
    final userMap = (payload['user'] as Map<String, dynamic>? ?? {});
    final nextUser = UserProfile.fromJson(userMap);
    final prevUid = _currentUser?.id;

    if (prevUid != null && prevUid != nextUser.id) {
      ++_sessionEpoch;
      _discoverFeed = [];
      _likesYou = [];
      _matches = [];
      _myConversations = [];
      _publicGroups = [];
      _pendingGroupInvites = [];
      _matchCelebrationQueue.clear();
      _acknowledgedMatchConvIds.clear();
    }

    api.setTokens(accessToken: access, refreshToken: refresh);
    _currentUser = nextUser;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccessToken, access);
    await prefs.setString(_kRefreshToken, refresh);
    await _cacheUser(_currentUser!);
    await _loadLocalDailyLikes(prefsOverride: prefs);

    // Connect realtime WS + silent FCM (never fires cold OS permission dialog!)
    unawaited(
      NotificationService.connectForUser(api, requestOsPermission: false),
    );
  }

  Future<void> _cacheUser(UserProfile user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCachedUser, jsonEncode(user.toJson()));
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
    String city = 'Bengaluru',
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final res = await api.register(
        email: email,
        password: password,
        name: name,
        city: city,
      );
      await _persistAuthPayload(res);
      unawaited(_loadCatalogSilently());
      if (!needsOnboarding) {
        unawaited(refreshAllData());
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final res = await api.login(email: email, password: password);
      await _persistAuthPayload(res);
      unawaited(_loadCatalogSilently());
      if (!needsOnboarding) {
        unawaited(refreshAllData());
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final res = await api.confirmPasswordReset(
        email: email,
        code: code,
        newPassword: newPassword,
      );
      await _persistAuthPayload(res);
      if (!needsOnboarding) {
        unawaited(refreshAllData());
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> loginAsGuest({
    String? name,
    String city = 'Bengaluru',
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final res = await api.loginAsGuest(name: name, city: city);
      await _persistAuthPayload(res);
      unawaited(_loadCatalogSilently());
      if (!needsOnboarding) {
        unawaited(refreshAllData());
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle({String city = 'Bengaluru'}) async {
    _busy = true;
    notifyListeners();
    try {
      final fbResult = await FirebaseAuthService.signInWithGoogle();
      if (fbResult == null) {
        return false;
      }
      final res = await api.loginWithFirebase(
        idToken: fbResult.idToken,
        name: fbResult.displayName,
        city: city,
      );
      await _persistAuthPayload(res);
      unawaited(_loadCatalogSilently());
      if (!needsOnboarding) {
        unawaited(refreshAllData());
      }
      return true;
    } catch (e) {
      await FirebaseAuthService.signOutSafely();
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> deleteAccount() async {
    _busy = true;
    notifyListeners();
    try {
      await api.deleteMyAccount();
      await logout();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _sessionEpoch++;
    await NotificationService.disconnect(api);
    await FirebaseAuthService.signOutSafely();
    api.setTokens(accessToken: null, refreshToken: null);
    _currentUser = null;
    _discoverFeed = [];
    _tonightBeacons = [];
    _freeTonightPlayers = [];
    _likesYou = [];
    _matches = [];
    _myConversations = [];
    _publicGroups = [];
    _pendingGroupInvites = [];
    _matchCelebrationQueue.clear();
    _pendingOfflineQueue = [];
    _acknowledgedMatchConvIds.clear();
    _selectedHobbyFilter = 'All';
    _dailyLikesRemaining = dailyLikesMax;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccessToken);
    await prefs.remove(_kRefreshToken);
    await prefs.remove(_kCachedUser);
    await prefs.remove(_kCachedFeed);
    await prefs.remove(_kCachedGroups);
    await prefs.remove(_kCachedChats);
    await prefs.remove(_kCachedMatches);
    await prefs.remove(_kCachedTonight);
    await prefs.remove(_kPendingActions);
    await prefs.remove(_kAcknowledgedMatches);
    notifyListeners();
  }

  Future<void> updateMyProfile(Map<String, dynamic> patch) async {
    _busy = true;
    notifyListeners();
    try {
      final updated = await api.updateProfile(patch);
      _currentUser = updated;
      await _cacheUser(updated);
      unawaited(refreshAllData());
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> toggleFreeTonightFlare({
    required bool active,
    String? activity,
    String? note,
  }) async {
    final updated = await api.setFreeTonightFlare(
      active: active,
      activity: activity,
      note: note,
    );
    _currentUser = updated;
    await _cacheUser(updated);
    notifyListeners();
    unawaited(loadTonightBeacons());
  }

  Future<void> refreshAllData() async {
    if (_currentUser == null) return;
    await flushPendingOfflineQueue();
    await Future.wait([
      _refreshCurrentUserSilently(),
      loadDiscoverFeed(),
      loadTonightBeacons(),
      loadLikesYouAndMatches(),
      loadConversations(),
      loadPublicGroups(),
      loadPendingGroupInvites(),
    ]);
  }

  Future<void> _refreshCurrentUserSilently() async {
    if (_currentUser == null) return;
    try {
      final fresh = await api.getMe();
      if (!_disposed && _currentUser != null) {
        _currentUser = fresh;
        await _cacheUser(fresh);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setHobbyFilter(String hobby) async {
    _selectedHobbyFilter = hobby;
    notifyListeners();
    await loadDiscoverFeed();
  }

  Future<void> loadTonightBeacons() async {
    if (_currentUser == null) return;
    try {
      final res = await api.fetchTonightBeacons();
      _tonightBeacons = res.beacons;
      _freeTonightPlayers = res.freePlayers;
      notifyListeners();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCachedTonight,
        jsonEncode(_tonightBeacons.map((b) => b.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<ConversationItem?> rsvpTonightBeacon(TonightBeacon beacon) async {
    final data = await api.rsvpByShortCode(beacon.shortCode);
    triggerDeferredNotificationPrimerIfEligible();
    await Future.wait([
      loadTonightBeacons(),
      loadPublicGroups(),
      loadConversations(),
    ]);
    if (data['conversation'] is Map<String, dynamic>) {
      return ConversationItem.fromJson(
        data['conversation'] as Map<String, dynamic>,
      );
    }
    return null;
  }

  Future<void> loadDiscoverFeed() async {
    if (_currentUser == null) return;
    _loadingFeed = true;
    notifyListeners();
    try {
      await _loadLocalDailyLikes();
      final feedRes =
          await api.fetchDiscoverFeedWithQuota(hobby: _selectedHobbyFilter);
      if (feedRes.dailyLikesRemaining != null) {
        await _saveLocalDailyLikesRemaining(feedRes.dailyLikesRemaining!);
      }
      _discoverFeed = feedRes.items;
      if (_selectedHobbyFilter == 'All') {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _kCachedFeed,
          jsonEncode(_discoverFeed.map((u) => u.toJson()).toList()),
        );
      }
    } catch (_) {
    } finally {
      _loadingFeed = false;
      notifyListeners();
    }
  }

  Future<void> loadLikesYouAndMatches() async {
    if (_currentUser == null) return;
    try {
      final results = await Future.wait([
        api.fetchLikesYou(),
        api.fetchMatches(),
      ]);
      _likesYou = results[0] as List<UserProfile>;
      _matches = results[1] as List<MatchItem>;
      notifyListeners();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCachedMatches,
        jsonEncode(_matches.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<SwipeResult> swipeOnProfile({
    required UserProfile target,
    required String action,
    String? note,
    String? hobbyFocus,
  }) async {
    final startEpoch = _sessionEpoch;
    final activeUid = _currentUser?.id ?? '';
    final isAcceptingInvite =
        target.likedYou || _likesYou.any((u) => u.id == target.id);
    final chargesDailyLike =
        (action == 'like' || action == 'spark') && !isAcceptingInvite;

    if (chargesDailyLike) {
      await _loadLocalDailyLikes();
      if (_dailyLikesRemaining <= 0) {
        notifyListeners();
        throw ApiException(
          'All 10 free daily likes used — resets at $resetCountdownText (or join open Squads anytime!).',
          statusCode: 429,
        );
      }
    }

    final prevFeed = _discoverFeed;
    final prevLikesYou = _likesYou;
    final prevRemaining = _dailyLikesRemaining;

    _discoverFeed = _discoverFeed.where((u) => u.id != target.id).toList();
    _likesYou = _likesYou.where((u) => u.id != target.id).toList();
    if (chargesDailyLike) {
      await _saveLocalDailyLikesRemaining(_dailyLikesRemaining - 1);
    }
    notifyListeners();

    try {
      final res = await api.sendSwipe(
        targetUserId: target.id,
        action: action,
        note: note,
        hobbyFocus: hobbyFocus,
      );

      if (_disposed ||
          _sessionEpoch != startEpoch ||
          _currentUser?.id != activeUid) {
        return res;
      }

      if (res.dailyLikesRemaining != null) {
        await _saveLocalDailyLikesRemaining(res.dailyLikesRemaining!);
      }

      if (action == 'like' || action == 'spark') {
        triggerDeferredNotificationPrimerIfEligible();
      }

      if (res.matched) {
        _matchCelebrationQueue.add(res);
        notifyListeners();
        unawaited(
          Future.wait([
            loadLikesYouAndMatches(),
            loadConversations(),
          ]),
        );
      } else {
        notifyListeners();
      }
      return res;
    } on ApiException catch (e) {
      if (_disposed ||
          _sessionEpoch != startEpoch ||
          _currentUser?.id != activeUid) {
        rethrow;
      }
      if (e.isOffline && !isGuest) {
        // Queue offline swipe seamlessly with optimistic UI & zero internal URL error toast!
        await _enqueueOfflineAction({
          'kind': 'swipe',
          'target_user_id': target.id,
          'action': action,
          if (note != null) 'note': note,
          if (hobbyFocus != null) 'hobby_focus': hobbyFocus,
        });
        return SwipeResult(
          matched: false,
          action: action,
          dailyLikesRemaining: _dailyLikesRemaining,
          queuedOffline: true,
        );
      }

      _discoverFeed = prevFeed;
      _likesYou = prevLikesYou;
      if (e.statusCode == 429) {
        await _saveLocalDailyLikesRemaining(0);
      } else if (chargesDailyLike) {
        await _saveLocalDailyLikesRemaining(prevRemaining);
      }
      notifyListeners();
      rethrow;
    }
  }

  Future<void> enqueueOfflineMessage({
    required String conversationId,
    required String text,
    required String clientMessageId,
  }) async {
    await _enqueueOfflineAction({
      'kind': 'text_message',
      'conversation_id': conversationId,
      'text': text,
      'client_message_id': clientMessageId,
    });
  }

  Future<void> enqueueOfflineRsvp({
    required String conversationId,
    required String messageId,
  }) async {
    await _enqueueOfflineAction({
      'kind': 'rsvp',
      'conversation_id': conversationId,
      'message_id': messageId,
    });
  }

  Future<bool> rewindLastPass() async {
    final restored = await api.rewindPass();
    if (restored != null) {
      if (restored.likedYou) {
        await loadLikesYouAndMatches();
      } else {
        _discoverFeed = [
          restored,
          ..._discoverFeed.where((u) => u.id != restored.id),
        ];
      }
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<int> recyclePassedProfiles() async {
    final count = await api.resetPasses();
    await Future.wait([
      loadDiscoverFeed(),
      loadLikesYouAndMatches(),
    ]);
    return count;
  }

  Future<int> reloadDemoProfilesForTesting() async {
    int count = 0;
    try {
      final data = await api.resetDemoProfiles();
      count = (data['reset_count'] as num?)?.toInt() ?? 0;
      if (data['daily_likes_remaining'] is num) {
        await _saveLocalDailyLikesRemaining(
          (data['daily_likes_remaining'] as num).toInt(),
        );
      }
    } catch (_) {
      count = await api.resetPasses();
    }
    await refreshAllData();
    return count;
  }

  Future<void> markConversationAsRead(String conversationId) async {
    final addedAck = _acknowledgedMatchConvIds.add(conversationId);
    bool changed = false;
    _myConversations = _myConversations.map((c) {
      if (c.id == conversationId && c.unreadCount > 0) {
        changed = true;
        return c.copyWith(unreadCount: 0);
      }
      return c;
    }).toList();
    if (changed || addedAck) {
      final prefs = await SharedPreferences.getInstance();
      if (changed) {
        unawaited(
          prefs.setString(
            _kCachedChats,
            jsonEncode(_myConversations.map((c) => c.toJson()).toList()),
          ),
        );
      }
      if (addedAck) {
        unawaited(
          prefs.setStringList(
            _kAcknowledgedMatches,
            _acknowledgedMatchConvIds.toList(),
          ),
        );
      }
    }
    notifyListeners();
    await api.markConversationRead(conversationId);
  }

  Future<void> loadConversations() async {
    if (_currentUser == null) return;
    _loadingChats = true;
    notifyListeners();
    try {
      _myConversations = await api.fetchMyConversations();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCachedChats,
        jsonEncode(_myConversations.map((c) => c.toJson()).toList()),
      );
    } catch (_) {
    } finally {
      _loadingChats = false;
      notifyListeners();
    }
  }

  Future<void> loadPublicGroups({String? hobby, String? query}) async {
    if (_currentUser == null) return;
    _loadingGroups = true;
    notifyListeners();
    try {
      _publicGroups = await api.fetchPublicGroups(hobby: hobby, query: query);
      if ((hobby == null || hobby == 'All') && (query == null || query.isEmpty)) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _kCachedGroups,
          jsonEncode(_publicGroups.map((g) => g.toJson()).toList()),
        );
      }
    } catch (_) {
    } finally {
      _loadingGroups = false;
      notifyListeners();
    }
  }

  Future<void> loadPendingGroupInvites() async {
    if (_currentUser == null || isGuest) return;
    try {
      _pendingGroupInvites = await api.fetchPendingGroupInvites();
      notifyListeners();
    } catch (_) {}
  }

  Future<ConversationItem?> respondToSquadInvite(
    String inviteId, {
    required bool accept,
  }) async {
    final joinedConv = await api.respondToGroupInvite(inviteId, accept: accept);
    _pendingGroupInvites =
        _pendingGroupInvites.where((i) => i.id != inviteId).toList();
    notifyListeners();
    if (accept) {
      triggerDeferredNotificationPrimerIfEligible();
      await Future.wait([loadPublicGroups(), loadConversations()]);
    }
    return joinedConv;
  }

  Future<ConversationItem> createNewGroup({
    required String title,
    required String hobby,
    required String city,
    required String description,
    String nextSessionText = '',
    String? startsAt,
    String recurrenceRule = '',
    String venueName = '',
    required bool isPublic,
    int maxMembers = 20,
    List<String> memberIds = const [],
  }) async {
    final grp = await api.createGroup(
      title: title,
      hobby: hobby,
      city: city,
      description: description,
      nextSessionText: nextSessionText,
      startsAt: startsAt,
      recurrenceRule: recurrenceRule,
      venueName: venueName,
      isPublic: isPublic,
      maxMembers: maxMembers,
      memberIds: memberIds,
    );
    triggerDeferredNotificationPrimerIfEligible();
    await Future.wait([loadPublicGroups(), loadConversations()]);
    return grp;
  }

  Future<ConversationItem> joinPublicSquad(String groupId) async {
    final grp = await api.joinGroup(groupId);
    triggerDeferredNotificationPrimerIfEligible();
    await Future.wait([
      loadPublicGroups(),
      loadConversations(),
      loadPendingGroupInvites(),
    ]);
    return grp;
  }

  Future<void> leaveGroupSquad(String groupId) async {
    await api.leaveGroup(groupId);
    await Future.wait([loadPublicGroups(), loadConversations()]);
  }

  Future<void> blockBuddy(String targetUserId) async {
    await api.blockUser(targetUserId);
    _removeUserLocally(targetUserId);
    await loadConversations();
  }

  Future<void> reportUserProfile(
    String targetUserId, {
    required String reason,
  }) async {
    await api.reportUser(targetUserId, reason: reason);
    _removeUserLocally(targetUserId);
    await loadConversations();
  }

  void _removeUserLocally(String targetUserId) {
    _discoverFeed = _discoverFeed.where((u) => u.id != targetUserId).toList();
    _freeTonightPlayers =
        _freeTonightPlayers.where((u) => u.id != targetUserId).toList();
    _likesYou = _likesYou.where((u) => u.id != targetUserId).toList();
    _matches = _matches.where((m) => m.partner.id != targetUserId).toList();
    notifyListeners();
  }

  Future<void> reportGroupSquad(String groupId, {required String reason}) async {
    await api.reportContent(
      targetType: 'group',
      targetId: groupId,
      conversationId: groupId,
      reason: reason,
    );
    _publicGroups = _publicGroups.where((g) => g.id != groupId).toList();
    _myConversations = _myConversations.where((c) => c.id != groupId).toList();
    _tonightBeacons =
        _tonightBeacons.where((b) => b.conversationId != groupId).toList();
    notifyListeners();
  }
}
