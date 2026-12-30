import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final bool isOffline;

  ApiException(
    String rawMessage, {
    this.statusCode = 0,
    this.isOffline = false,
  }) : message = ApiService.sanitizeUserMessage(rawMessage);

  @override
  String toString() => message;
}

class ApiService {
  String _baseUrl;
  String? _accessToken;
  String? _refreshToken;
  void Function(String accessToken, String refreshToken)? onTokensRefreshed;

  ApiService({String? customBaseUrl})
      : _baseUrl = (customBaseUrl != null && customBaseUrl.trim().isNotEmpty)
            ? _normalizeBase(customBaseUrl)
            : defaultBaseUrl;

  static String _normalizeBase(String raw) {
    var url = raw.trim();
    if (url.endsWith('/')) url = url.substring(0, url.length - 1);
    if (!url.endsWith('/api/v1')) {
      url = '$url/api/v1';
    }
    return url;
  }

  String get baseUrl => _baseUrl;
  String? get accessToken => _accessToken;

  /// Silently pings `/health` in the background without blocking UI rendering.
  Future<void> warmUpServer() async {
    try {
      var root = _baseUrl;
      if (root.endsWith('/api/v1')) {
        root = root.substring(0, root.length - '/api/v1'.length);
      }
      await http
          .get(Uri.parse('$root/health'))
          .timeout(const Duration(seconds: 25));
    } catch (_) {}
  }

  void setBaseUrl(String raw) {
    if (raw.trim().isEmpty) {
      _baseUrl = defaultBaseUrl;
    } else {
      _baseUrl = _normalizeBase(raw);
    }
  }

  void setTokens({String? accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  Map<String, String> _headers({bool auth = true}) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Timezone-Offset-Minutes':
          DateTime.now().timeZoneOffset.inMinutes.toString(),
    };
    if (auth && _accessToken != null && _accessToken!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_accessToken';
    }
    return map;
  }

  /// Strips any internal hostnames or URLs from error strings so production UI never leaks server details.
  static String sanitizeUserMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('onrender.com') ||
        lower.contains('server settings') ||
        lower.contains('http://') ||
        lower.contains('https://') ||
        lower.contains('127.0.0.1') ||
        lower.contains('localhost')) {
      return 'Connection interrupted. Please check your internet and try again.';
    }
    return raw;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool allowRetry = true,
    Duration? timeoutOverride,
  }) async {
    final timeout = timeoutOverride ?? apiTimeout;
    late http.Response resp;

    try {
      final uri = Uri.parse('$_baseUrl$path');
      switch (method) {
        case 'GET':
          resp = await http
              .get(uri, headers: _headers(auth: auth))
              .timeout(timeout);
          break;
        case 'POST':
          resp = await http
              .post(
                uri,
                headers: _headers(auth: auth),
                body: jsonEncode(body ?? <String, dynamic>{}),
              )
              .timeout(timeout);
          break;
        case 'PATCH':
          resp = await http
              .patch(
                uri,
                headers: _headers(auth: auth),
                body: jsonEncode(body ?? <String, dynamic>{}),
              )
              .timeout(timeout);
          break;
        case 'DELETE':
          resp = await http
              .delete(uri, headers: _headers(auth: auth))
              .timeout(timeout);
          break;
        default:
          throw ApiException('Unsupported action');
      }
    } catch (_) {
      throw ApiException(
        'You appear to be offline. Check your connection and try again.',
        isOffline: true,
      );
    }

    if ((resp.statusCode == 502 ||
            resp.statusCode == 503 ||
            resp.statusCode == 504) &&
        allowRetry) {
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      return _request(
        method,
        path,
        body: body,
        auth: auth,
        allowRetry: false,
        timeoutOverride: timeoutOverride,
      );
    }

    if (resp.statusCode == 401 &&
        auth &&
        allowRetry &&
        _refreshToken != null &&
        _refreshToken!.isNotEmpty) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return _request(
          method,
          path,
          body: body,
          auth: auth,
          allowRetry: false,
          timeoutOverride: timeoutOverride,
        );
      }
    }

    Map<String, dynamic> decoded = {};
    if (resp.body.isNotEmpty) {
      try {
        final raw = jsonDecode(resp.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (_) {}
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return decoded;
    }

    if (resp.statusCode >= 502 && resp.statusCode <= 504) {
      throw ApiException(
        'AfterPhive is reconnecting — please try again in a moment.',
        statusCode: resp.statusCode,
        isOffline: true,
      );
    }

    String errMsg = 'Something went wrong. Please try again.';
    final detail = decoded['detail'];
    if (detail is String && detail.isNotEmpty) {
      errMsg = sanitizeUserMessage(detail);
    } else if (detail is List && detail.isNotEmpty) {
      final first = detail.first;
      if (first is Map && first['msg'] != null) {
        errMsg = sanitizeUserMessage(first['msg'].toString());
      }
    }
    throw ApiException(errMsg, statusCode: resp.statusCode);
  }

  Future<bool> _tryRefresh() async {
    late http.Response resp;
    try {
      final uri = Uri.parse('$_baseUrl/auth/token/refresh-jwt');
      resp = await http
          .post(
            uri,
            headers: _headers(auth: false),
            body: jsonEncode({'refresh_token': _refreshToken}),
          )
          .timeout(apiTimeout);
    } catch (_) {
      throw ApiException(
        'AfterPhive is reconnecting — please try again in a moment.',
        isOffline: true,
      );
    }
    if (resp.statusCode == 200) {
      try {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final newAccess = (data['access_token'] ?? '').toString();
        final newRefresh = (data['refresh_token'] ?? '').toString();
        if (newAccess.isNotEmpty) {
          _accessToken = newAccess;
          if (newRefresh.isNotEmpty) _refreshToken = newRefresh;
          onTokensRefreshed?.call(_accessToken!, _refreshToken ?? '');
          return true;
        }
      } catch (_) {}
    }
    if (resp.statusCode >= 500) {
      throw ApiException(
        'AfterPhive is reconnecting — please try again in a moment.',
        statusCode: resp.statusCode,
        isOffline: true,
      );
    }
    return false;
  }

  // ---------------- Auth & Account Lifecycle ----------------

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
    String city = 'Bengaluru',
  }) {
    return _request(
      'POST',
      '/auth/register',
      auth: true,
      allowRetry: false,
      body: {
        'email': email.trim(),
        'password': password,
        'name': name.trim(),
        'city': city.trim(),
      },
    );
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) {
    return _request(
      'POST',
      '/auth/email-login',
      auth: true,
      allowRetry: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
  }

  Future<Map<String, dynamic>> loginAsGuest({
    String? name,
    String city = 'Bengaluru',
  }) {
    return _request(
      'POST',
      '/auth/guest',
      auth: false,
      body: {
        'city': city.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    );
  }

  Future<Map<String, dynamic>> loginWithFirebase({
    required String idToken,
    String? name,
    String city = 'Bengaluru',
  }) {
    return _request(
      'POST',
      '/auth/firebase',
      auth: true,
      allowRetry: false,
      body: {
        'id_token': idToken,
        'city': city,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    );
  }

  Future<Map<String, dynamic>> requestPasswordReset(String email) {
    return _request(
      'POST',
      '/auth/forgot-password',
      auth: false,
      body: {'email': email.trim()},
    );
  }

  Future<Map<String, dynamic>> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) {
    return _request(
      'POST',
      '/auth/reset-password',
      auth: false,
      body: {
        'email': email.trim(),
        'code': code.trim(),
        'new_password': newPassword,
      },
    );
  }

  Future<void> deleteMyAccount() async {
    await _request('DELETE', '/auth/account');
  }

  Future<UserProfile> getMe({Duration? timeoutOverride}) async {
    final data = await _request(
      'GET',
      '/auth/me',
      timeoutOverride: timeoutOverride,
    );
    return UserProfile.fromJson(data);
  }

  // ---------------- Hobbies, Cities & Profile ----------------

  Future<HobbyCatalog> fetchHobbyCatalog() async {
    final data = await _request('GET', '/hobbies', auth: false);
    return HobbyCatalog.fromJson(data);
  }

  Future<List<CityOption>> fetchCities({String? query}) async {
    try {
      final qs = (query != null && query.trim().isNotEmpty)
          ? '?q=${Uri.encodeQueryComponent(query.trim())}'
          : '';
      final data = await _request('GET', '/cities$qs', auth: false);
      final raw = (data['items'] as List<dynamic>? ?? []);
      final parsed = raw
          .whereType<Map<String, dynamic>>()
          .map(CityOption.fromJson)
          .toList();
      if (parsed.isNotEmpty || (query != null && query.trim().isNotEmpty)) {
        return parsed;
      }
    } catch (_) {}
    final q = (query ?? '').trim().toLowerCase();
    if (q.isEmpty) return CityOption.fallbackList;
    return CityOption.fallbackList.where((c) => c.matchesQuery(q)).toList();
  }

  Future<UserProfile> updateProfile(Map<String, dynamic> patch) async {
    final data = await _request('PATCH', '/profile/me', body: patch);
    return UserProfile.fromJson(data);
  }

  Future<UserProfile> setFreeTonightFlare({
    required bool active,
    String? activity,
    String? note,
  }) async {
    final data = await _request(
      'POST',
      '/profile/free-tonight',
      body: {
        'active': active,
        if (activity != null && activity.trim().isNotEmpty)
          'activity': activity.trim(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return UserProfile.fromJson(data);
  }

  Future<UserProfile> fetchUserProfile(String userId) async {
    final data = await _request('GET', '/profile/$userId');
    return UserProfile.fromJson(data);
  }

  Future<void> registerFcmToken(String token, {String platform = 'mobile'}) async {
    try {
      await _request(
        'POST',
        '/profile/fcm-token',
        body: {'token': token, 'platform': platform},
      );
    } catch (_) {}
  }

  Future<void> removeFcmToken(String token) async {
    try {
      await _request(
        'POST',
        '/profile/fcm-token/remove',
        body: {'token': token},
      );
    } catch (_) {}
  }

  // ---------------- Discover, Beacons & Swipes ----------------

  Future<DiscoverFeedResult> fetchDiscoverFeedWithQuota({String? hobby}) async {
    var path = '/discover/feed?limit=40';
    if (hobby != null && hobby.isNotEmpty && hobby != 'All') {
      path += '&hobby=${Uri.encodeQueryComponent(hobby)}';
    }
    final data = await _request('GET', path);
    return DiscoverFeedResult.fromJson(data);
  }

  Future<TonightFeedResult> fetchTonightBeacons() async {
    final data = await _request('GET', '/discover/tonight');
    return TonightFeedResult.fromJson(data);
  }

  Future<SwipeResult> sendSwipe({
    required String targetUserId,
    required String action,
    String? note,
    String? hobbyFocus,
  }) async {
    final data = await _request(
      'POST',
      '/discover/swipe',
      body: {
        'target_user_id': targetUserId,
        'action': action,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        if (hobbyFocus != null && hobbyFocus.trim().isNotEmpty)
          'hobby_focus': hobbyFocus.trim(),
      },
    );
    return SwipeResult.fromJson(data);
  }

  Future<UserProfile?> rewindPass() async {
    final data = await _request('POST', '/discover/rewind');
    if (data['rewound'] == true &&
        data['restored_profile'] is Map<String, dynamic>) {
      return UserProfile.fromJson(
        data['restored_profile'] as Map<String, dynamic>,
      );
    }
    return null;
  }

  Future<int> resetPasses() async {
    final data = await _request('POST', '/discover/reset-passes');
    return (data['reset_count'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> resetDemoProfiles() async {
    return _request('POST', '/discover/reset-demo');
  }

  Future<List<UserProfile>> fetchLikesYou() async {
    final data = await _request('GET', '/discover/likes-you');
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(UserProfile.fromJson)
        .toList();
  }

  Future<List<MatchItem>> fetchMatches() async {
    final data = await _request('GET', '/discover/matches');
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(MatchItem.fromJson)
        .toList();
  }

  // ---------------- Groups, Invites & Chats ----------------

  Future<List<ConversationItem>> fetchMyConversations({String? kind}) async {
    var path = '/chats';
    if (kind != null && kind.isNotEmpty) {
      path += '?kind=${Uri.encodeQueryComponent(kind)}';
    }
    final data = await _request('GET', path);
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ConversationItem.fromJson)
        .toList();
  }

  Future<ConversationItem> fetchConversationDetail(String conversationId) async {
    final data = await _request('GET', '/chats/$conversationId');
    return ConversationItem.fromJson(data);
  }

  Future<void> markConversationRead(String conversationId) async {
    try {
      await _request('POST', '/chats/$conversationId/read');
    } catch (_) {}
  }

  Future<ConversationItem> startDirectChat(String targetUserId) async {
    final data = await _request(
      'POST',
      '/chats/direct',
      body: {'target_user_id': targetUserId},
    );
    return ConversationItem.fromJson(data);
  }

  Future<List<ConversationItem>> fetchPublicGroups({
    String? hobby,
    String? query,
  }) async {
    final params = <String>[];
    if (hobby != null && hobby.isNotEmpty && hobby != 'All') {
      params.add('hobby=${Uri.encodeQueryComponent(hobby)}');
    }
    if (query != null && query.trim().isNotEmpty) {
      params.add('q=${Uri.encodeQueryComponent(query.trim())}');
    }
    final qs = params.isEmpty ? '' : '?${params.join('&')}';
    final data = await _request('GET', '/groups$qs');
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ConversationItem.fromJson)
        .toList();
  }

  Future<ConversationItem> createGroup({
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
    final data = await _request(
      'POST',
      '/groups',
      body: {
        'title': title,
        'hobby': hobby,
        'city': city,
        'description': description,
        'next_session_text': nextSessionText,
        if (startsAt != null && startsAt.isNotEmpty) 'starts_at': startsAt,
        'recurrence_rule': recurrenceRule,
        'venue_name': venueName,
        'is_public': isPublic,
        'max_members': maxMembers,
        'member_ids': memberIds,
      },
    );
    return ConversationItem.fromJson(data);
  }

  Future<List<GroupInviteItem>> fetchPendingGroupInvites() async {
    final data = await _request('GET', '/groups/invites/pending');
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(GroupInviteItem.fromJson)
        .toList();
  }

  Future<ConversationItem?> respondToGroupInvite(
    String inviteId, {
    required bool accept,
  }) async {
    final data = await _request(
      'POST',
      '/groups/invites/$inviteId/respond',
      body: {'accept': accept},
    );
    if (data['accepted'] == true &&
        data['conversation'] is Map<String, dynamic>) {
      return ConversationItem.fromJson(
        data['conversation'] as Map<String, dynamic>,
      );
    }
    return null;
  }

  Future<ConversationItem> joinGroup(String groupId) async {
    final data = await _request('POST', '/groups/$groupId/join');
    return ConversationItem.fromJson(data);
  }

  Future<ConversationItem> inviteToGroup(
    String groupId,
    List<String> memberIds,
  ) async {
    final data = await _request(
      'POST',
      '/groups/$groupId/members',
      body: {'member_ids': memberIds},
    );
    return ConversationItem.fromJson(data);
  }

  Future<void> leaveGroup(String groupId) async {
    await _request('POST', '/groups/$groupId/leave');
  }

  Future<List<ChatMessage>> fetchMessages(String conversationId) async {
    final data = await _request('GET', '/chats/$conversationId/messages');
    return (data['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList();
  }

  Future<ChatMessage> sendTextMessage(
    String conversationId,
    String text, {
    String? clientMessageId,
  }) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/messages',
      body: {
        'message_type': 'text',
        'text': text,
        if (clientMessageId != null && clientMessageId.isNotEmpty)
          'client_message_id': clientMessageId,
      },
    );
    return ChatMessage.fromJson(data);
  }

  Future<ChatMessage> sendPlanMessage({
    required String conversationId,
    required String hobby,
    required String title,
    required String whenText,
    String? startsAt,
    required String locationText,
    String skillTag = '',
    int? maxSpots,
    String? clientMessageId,
  }) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/messages',
      body: {
        'message_type': 'plan',
        if (clientMessageId != null && clientMessageId.isNotEmpty)
          'client_message_id': clientMessageId,
        'plan': {
          'hobby': hobby,
          'title': title,
          'when_text': whenText,
          if (startsAt != null && startsAt.isNotEmpty) 'starts_at': startsAt,
          'location_text': locationText,
          if (skillTag.trim().isNotEmpty) 'skill_tag': skillTag.trim(),
          if (maxSpots != null && maxSpots >= 2) 'max_spots': maxSpots,
        },
      },
    );
    return ChatMessage.fromJson(data);
  }

  Future<ConversationItem> setConversationNotificationMode(
    String conversationId,
    String mode,
  ) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/notifications',
      body: {'mode': mode},
    );
    return ConversationItem.fromJson(data);
  }

  Future<ChatMessage> togglePlanRsvp(
    String conversationId,
    String messageId,
  ) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/messages/$messageId/rsvp',
    );
    return ChatMessage.fromJson(data);
  }

  Future<Map<String, dynamic>> fetchGamePass(String shortCode) async {
    return _request(
      'GET',
      '/plans/${Uri.encodeComponent(shortCode.trim())}',
      auth: false,
    );
  }

  Future<Map<String, dynamic>> rsvpByShortCode(String shortCode) async {
    return _request(
      'POST',
      '/plans/${Uri.encodeComponent(shortCode.trim())}/rsvp',
    );
  }

  Future<ChatMessage> vouchPlanAttendance({
    required String conversationId,
    required String messageId,
    required List<String> attendedUserIds,
  }) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/messages/$messageId/vouch',
      body: {'attended_user_ids': attendedUserIds},
    );
    final msgMap = (data['message'] as Map<String, dynamic>? ?? data);
    return ChatMessage.fromJson(msgMap);
  }

  // ---------------- UGC Safety & Moderation ----------------

  Future<void> blockUser(String targetUserId, {String? reason}) async {
    await _request(
      'POST',
      '/safety/block',
      body: {
        'target_user_id': targetUserId,
        if (reason != null) 'reason': reason,
      },
    );
  }

  Future<void> reportUser(
    String targetUserId, {
    required String reason,
    String details = '',
  }) async {
    await reportContent(
      targetType: 'user',
      targetId: targetUserId,
      targetUserId: targetUserId,
      reason: reason,
      details: details,
    );
  }

  Future<void> reportContent({
    required String targetType,
    required String targetId,
    String? targetUserId,
    String? conversationId,
    required String reason,
    String details = '',
  }) async {
    await _request(
      'POST',
      '/safety/report',
      body: {
        'target_type': targetType,
        'target_id': targetId,
        if (targetUserId != null && targetUserId.isNotEmpty)
          'target_user_id': targetUserId,
        if (conversationId != null && conversationId.isNotEmpty)
          'conversation_id': conversationId,
        'reason': reason,
        'details': details,
      },
    );
  }
}
