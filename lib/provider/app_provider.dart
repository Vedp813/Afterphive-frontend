import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/models.dart';
import '../service/api_service.dart';
import '../service/firebase_auth_service.dart';
import '../service/notification_service.dart';

class AppProvider extends ChangeNotifier {
  static const String _kAccessToken = 'afterphive_access_token';
  static const String _kRefreshToken = 'afterphive_refresh_token';
  static const String _kCachedUser = 'afterphive_cached_user';
  static const String _kCustomApiUrl = 'afterphive_custom_api_url';
  static const int dailyLikesMax = 10;

  final ApiService api = ApiService();

  bool _initializing = true;
  bool _busy = false;
  UserProfile? _currentUser;
  HobbyCatalog _catalog = HobbyCatalog.fallback;

  List<UserProfile> _discoverFeed = [];
  bool _loadingFeed = false;
  String _selectedHobbyFilter = 'All';
  int _dailyLikesRemaining = dailyLikesMax;

  List<UserProfile> _likesYou = [];
  List<MatchItem> _matches = [];
  List<ConversationItem> _myConversations = [];
  List<ConversationItem> _publicGroups = [];
  bool _loadingGroups = false;
  bool _loadingChats = false;

  bool get initializing => _initializing;
  bool get busy => _busy;
  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isGuest => _currentUser?.isGuest == true;
  bool get needsOnboarding =>
      _currentUser != null &&
      (!_currentUser!.onboardingCompleted || _currentUser!.hobbies.isEmpty);

  HobbyCatalog get catalog => _catalog;
  List<UserProfile> get discoverFeed => _discoverFeed;
  bool get loadingFeed => _loadingFeed;
  String get selectedHobbyFilter => _selectedHobbyFilter;
  int get dailyLikesRemaining => _dailyLikesRemaining;
  bool get hasLikesRemaining => _dailyLikesRemaining > 0;

  /// Human-friendly countdown until the next 5:00 PM local "AfterPhive Drop".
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
  bool get loadingGroups => _loadingGroups;
  bool get loadingChats => _loadingChats;
  String get apiBaseUrl => api.baseUrl;

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();

    NotificationService.onNotificationReceived = () {
      if (_currentUser != null) {
        loadLikesYouAndMatches();
        loadConversations();
      }
    };

    api.onTokensRefreshed = (access, refresh) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAccessToken, access);
      if (refresh.isNotEmpty) {
        await prefs.setString(_kRefreshToken, refresh);
      }
    };

    try {
      final prefs = await SharedPreferences.getInstance();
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

      final access = prefs.getString(_kAccessToken);
      final refresh = prefs.getString(_kRefreshToken);
      final cachedJson = prefs.getString(_kCachedUser);

      if (access != null && access.isNotEmpty) {
        api.setTokens(accessToken: access, refreshToken: refresh);
        if (cachedJson != null && cachedJson.isNotEmpty) {
          try {
            _currentUser = UserProfile.fromJson(
              jsonDecode(cachedJson) as Map<String, dynamic>,
            );
          } catch (_) {}
        }

        try {
          final freshUser = await api.getMe();
          _currentUser = freshUser;
          await _cacheUser(freshUser);
        } catch (e) {
          if (e is ApiException && e.statusCode == 401) {
            await logout();
          }
        }
      }

      await _loadLocalDailyLikes();
      await _loadCatalogSilently();
      if (_currentUser != null) {
        NotificationService.connectForUser(api);
      }
      if (_currentUser != null && !needsOnboarding) {
        await refreshAllData();
      }
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<void> setCustomServerUrl(String rawUrl) async {
    final prefs = await SharedPreferences.getInstance();
    if (rawUrl.trim().isEmpty) {
      await prefs.remove(_kCustomApiUrl);
      api.setBaseUrl(defaultBaseUrl);
    } else {
      api.setBaseUrl(rawUrl);
      await prefs.setString(_kCustomApiUrl, api.baseUrl);
    }
    notifyListeners();
  }

  Future<void> _loadCatalogSilently() async {
    try {
      _catalog = await api.fetchHobbyCatalog();
      notifyListeners();
    } catch (_) {}
  }

  /// Current 5:00 PM -> next-day 5:00 PM local "AfterPhive Drop" cycle key.
  String _afterPhiveCycleKey() {
    final shifted = DateTime.now().subtract(const Duration(hours: 17));
    final m = shifted.month.toString().padLeft(2, '0');
    final d = shifted.day.toString().padLeft(2, '0');
    return '${shifted.year}-$m-$d';
  }

  String _likesPrefKey(String userId) =>
      'afterphive_5pm_likes_used_${userId}_${_afterPhiveCycleKey()}';

  Future<void> _loadLocalDailyLikes() async {
    final uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) {
      _dailyLikesRemaining = dailyLikesMax;
      return;
    }
    final prefs = await SharedPreferences.getInstance();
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

    api.setTokens(accessToken: access, refreshToken: refresh);
    _currentUser = UserProfile.fromJson(userMap);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAccessToken, access);
    await prefs.setString(_kRefreshToken, refresh);
    await _cacheUser(_currentUser!);
    await _loadLocalDailyLikes();
    NotificationService.connectForUser(api);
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
      await _loadCatalogSilently();
      if (!needsOnboarding) {
        await refreshAllData();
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
      await _loadCatalogSilently();
      if (!needsOnboarding) {
        await refreshAllData();
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> loginAsGuest({String? name}) async {
    _busy = true;
    notifyListeners();
    try {
      final res = await api.loginAsGuest(name: name);
      await _persistAuthPayload(res);
      await _loadCatalogSilently();
      if (!needsOnboarding) {
        await refreshAllData();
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
        return false; // User cancelled picker
      }
      final res = await api.loginWithFirebase(
        idToken: fbResult.idToken,
        name: fbResult.displayName,
        city: city,
      );
      await _persistAuthPayload(res);
      await _loadCatalogSilently();
      if (!needsOnboarding) {
        await refreshAllData();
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

  Future<void> logout() async {
    await NotificationService.disconnect(api);
    await FirebaseAuthService.signOutSafely();
    api.setTokens(accessToken: null, refreshToken: null);
    _currentUser = null;
    _discoverFeed = [];
    _likesYou = [];
    _matches = [];
    _myConversations = [];
    _publicGroups = [];
    _selectedHobbyFilter = 'All';
    _dailyLikesRemaining = dailyLikesMax;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kAccessToken);
    await prefs.remove(_kRefreshToken);
    await prefs.remove(_kCachedUser);
    notifyListeners();
  }

  Future<void> updateMyProfile(Map<String, dynamic> patch) async {
    _busy = true;
    notifyListeners();
    try {
      final updated = await api.updateProfile(patch);
      _currentUser = updated;
      await _cacheUser(updated);
      await refreshAllData();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshAllData() async {
    if (_currentUser == null) return;
    await Future.wait([
      loadDiscoverFeed(),
      loadLikesYouAndMatches(),
      loadConversations(),
      loadPublicGroups(),
    ]);
  }

  Future<void> setHobbyFilter(String hobby) async {
    _selectedHobbyFilter = hobby;
    notifyListeners();
    await loadDiscoverFeed();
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
      // Keep incoming invites separate in the dedicated Invites inbox (Hinge pattern)
      // so swiping or passing in Discover never deducts the Invites counter.
      _discoverFeed = feedRes.items.where((u) => !u.likedYou).toList();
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
    } catch (_) {}
  }

  Future<SwipeResult> swipeOnProfile({
    required UserProfile target,
    required String action,
    String? note,
    String? hobbyFocus,
  }) async {
    // Accepting an incoming invite (someone who already liked/invited you) is ALWAYS free!
    // Only outgoing 'like'/'spark' swipes from the Discover deck use 1 of your 10 daily likes.
    final isAcceptingInvite =
        target.likedYou || _likesYou.any((u) => u.id == target.id);
    final chargesDailyLike =
        (action == 'like' || action == 'spark') && !isAcceptingInvite;

    if (chargesDailyLike) {
      await _loadLocalDailyLikes();
      if (_dailyLikesRemaining <= 0) {
        notifyListeners();
        throw ApiException(
          "You've used all 10 daily likes! 10 fresh likes drop at $resetCountdownText.",
          statusCode: 429,
        );
      }
    }

    // Optimistically remove from visible stack & likes-you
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

      if (res.dailyLikesRemaining != null) {
        await _saveLocalDailyLikesRemaining(res.dailyLikesRemaining!);
        notifyListeners();
      }

      if (res.matched) {
        await Future.wait([
          loadLikesYouAndMatches(),
          loadConversations(),
        ]);
      }
      return res;
    } catch (e) {
      _discoverFeed = prevFeed;
      _likesYou = prevLikesYou;
      if (e is ApiException && e.statusCode == 429) {
        await _saveLocalDailyLikesRemaining(0);
      } else if (chargesDailyLike) {
        await _saveLocalDailyLikesRemaining(prevRemaining);
      }
      notifyListeners();
      rethrow;
    }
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

  Future<void> loadConversations() async {
    if (_currentUser == null) return;
    _loadingChats = true;
    notifyListeners();
    try {
      _myConversations = await api.fetchMyConversations();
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
    } catch (_) {
    } finally {
      _loadingGroups = false;
      notifyListeners();
    }
  }

  Future<ConversationItem> createNewGroup({
    required String title,
    required String hobby,
    required String city,
    required String description,
    required String nextSessionText,
    required bool isPublic,
    List<String> memberIds = const [],
  }) async {
    final grp = await api.createGroup(
      title: title,
      hobby: hobby,
      city: city,
      description: description,
      nextSessionText: nextSessionText,
      isPublic: isPublic,
      memberIds: memberIds,
    );
    await Future.wait([loadPublicGroups(), loadConversations()]);
    return grp;
  }

  Future<ConversationItem> joinPublicSquad(String groupId) async {
    final grp = await api.joinGroup(groupId);
    await Future.wait([loadPublicGroups(), loadConversations()]);
    return grp;
  }

  Future<void> leaveGroupSquad(String groupId) async {
    await api.leaveGroup(groupId);
    await Future.wait([loadPublicGroups(), loadConversations()]);
  }

  Future<void> blockBuddy(String targetUserId) async {
    await api.blockUser(targetUserId);
    _discoverFeed = _discoverFeed.where((u) => u.id != targetUserId).toList();
    _likesYou = _likesYou.where((u) => u.id != targetUserId).toList();
    _matches = _matches.where((m) => m.partner.id != targetUserId).toList();
    notifyListeners();
    await loadConversations();
  }
}
