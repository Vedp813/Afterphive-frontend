import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int statusCode;

  const ApiException(this.message, {this.statusCode = 0});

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

  /// Silently pings `/health` to wake Render free-tier containers while the user types on AuthScreen.
  Future<void> warmUpServer() async {
    try {
      var root = _baseUrl;
      if (root.endsWith('/api/v1')) {
        root = root.substring(0, root.length - '/api/v1'.length);
      }
      await http
          .get(Uri.parse('$root/health'))
          .timeout(const Duration(seconds: 30));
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

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool allowRetry = true,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    late http.Response resp;

    try {
      switch (method) {
        case 'GET':
          resp = await http
              .get(uri, headers: _headers(auth: auth))
              .timeout(apiTimeout);
          break;
        case 'POST':
          resp = await http
              .post(
                uri,
                headers: _headers(auth: auth),
                body: jsonEncode(body ?? <String, dynamic>{}),
              )
              .timeout(apiTimeout);
          break;
        case 'PATCH':
          resp = await http
              .patch(
                uri,
                headers: _headers(auth: auth),
                body: jsonEncode(body ?? <String, dynamic>{}),
              )
              .timeout(apiTimeout);
          break;
        default:
          throw const ApiException('Unsupported HTTP method');
      }
    } catch (e) {
      throw ApiException(
        'Cannot reach AfterPhive server ($_baseUrl). Make sure the backend is running or check Server Settings.',
      );
    }

    if ((resp.statusCode == 502 ||
            resp.statusCode == 503 ||
            resp.statusCode == 504) &&
        allowRetry) {
      // Render free-tier containers can briefly return 502/503 while waking up; retry once smoothly.
      await Future<void>.delayed(const Duration(seconds: 2));
      return _request(
        method,
        path,
        body: body,
        auth: auth,
        allowRetry: false,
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

    String errMsg = 'Request failed (${resp.statusCode})';
    final detail = decoded['detail'];
    if (detail is String && detail.isNotEmpty) {
      errMsg = detail;
    } else if (detail is List && detail.isNotEmpty) {
      final first = detail.first;
      if (first is Map && first['msg'] != null) {
        errMsg = first['msg'].toString();
      }
    }
    throw ApiException(errMsg, statusCode: resp.statusCode);
  }

  Future<bool> _tryRefresh() async {
    try {
      final uri = Uri.parse('$_baseUrl/auth/token/refresh-jwt');
      final resp = await http
          .post(
            uri,
            headers: _headers(auth: false),
            body: jsonEncode({'refresh_token': _refreshToken}),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final newAccess = (data['access_token'] ?? '').toString();
        final newRefresh = (data['refresh_token'] ?? '').toString();
        if (newAccess.isNotEmpty) {
          _accessToken = newAccess;
          if (newRefresh.isNotEmpty) _refreshToken = newRefresh;
          onTokensRefreshed?.call(_accessToken!, _refreshToken ?? '');
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  // ---------------- Auth ----------------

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

  Future<Map<String, dynamic>> loginAsGuest({String? name}) {
    return _request(
      'POST',
      '/auth/guest',
      auth: false,
      body: {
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

  Future<UserProfile> getMe() async {
    final data = await _request('GET', '/auth/me');
    return UserProfile.fromJson(data);
  }

  // ---------------- Hobbies & Profile ----------------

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
    return CityOption.fallbackList.where((c) {
      return c.city.toLowerCase().contains(q) ||
          c.country.toLowerCase().contains(q) ||
          c.areas.any((a) => a.toLowerCase().contains(q));
    }).toList();
  }

  Future<UserProfile> updateProfile(Map<String, dynamic> patch) async {
    final data = await _request('PATCH', '/profile/me', body: patch);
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

  // ---------------- Discover & Swipes ----------------

  Future<DiscoverFeedResult> fetchDiscoverFeedWithQuota({String? hobby}) async {
    var path = '/discover/feed?limit=40';
    if (hobby != null && hobby.isNotEmpty && hobby != 'All') {
      path += '&hobby=${Uri.encodeQueryComponent(hobby)}';
    }
    final data = await _request('GET', path);
    return DiscoverFeedResult.fromJson(data);
  }

  Future<List<UserProfile>> fetchDiscoverFeed({String? hobby}) async {
    final res = await fetchDiscoverFeedWithQuota(hobby: hobby);
    return res.items;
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

  // ---------------- Groups & Chats ----------------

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
    required String nextSessionText,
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
        'is_public': isPublic,
        'max_members': maxMembers,
        'member_ids': memberIds,
      },
    );
    return ConversationItem.fromJson(data);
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
    String text,
  ) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/messages',
      body: {
        'message_type': 'text',
        'text': text,
      },
    );
    return ChatMessage.fromJson(data);
  }

  Future<ChatMessage> sendPlanMessage({
    required String conversationId,
    required String hobby,
    required String title,
    required String whenText,
    required String locationText,
    int? maxSpots,
  }) async {
    final data = await _request(
      'POST',
      '/chats/$conversationId/messages',
      body: {
        'message_type': 'plan',
        'plan': {
          'hobby': hobby,
          'title': title,
          'when_text': whenText,
          'location_text': locationText,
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

  // ---------------- Safety ----------------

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
    await _request(
      'POST',
      '/safety/report',
      body: {
        'target_user_id': targetUserId,
        'reason': reason,
        'details': details,
      },
    );
  }
}
