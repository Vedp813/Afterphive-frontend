import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:afterphive/component/city_picker_sheet.dart';
import 'package:afterphive/component/fun_widgets.dart';
import 'package:afterphive/component/guest_upgrade_sheet.dart';
import 'package:afterphive/component/hobby_swipe_card.dart';
import 'package:afterphive/component/match_celebration_dialog.dart';
import 'package:afterphive/models/models.dart';
import 'package:afterphive/provider/app_provider.dart';
import 'package:afterphive/screens/auth_screen.dart';
import 'package:afterphive/screens/chat_room_screen.dart';
import 'package:afterphive/screens/chats_screen.dart';
import 'package:afterphive/screens/discover_screen.dart';
import 'package:afterphive/screens/groups_screen.dart';
import 'package:afterphive/screens/main_shell.dart';
import 'package:afterphive/screens/onboarding_screen.dart';
import 'package:afterphive/screens/profile_screen.dart';
import 'package:afterphive/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
// EXTREME ADVERSARIAL FIXTURES
// ============================================================================

const String kValid1x1PngDataUri =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

/// Exact 60-character multi-word name
const String kExtremeName60 =
    'Thiruvananthapuram Krishnamurthy Subramanian Venkataraman Jr';

/// Exact 60-character single-token name (no spaces)
const String kExtremeSingleTokenName60 =
    'ThiruvenkatachalapathykrishnamurthysubramanianvenkataramanXX';

/// Exact 280-character bio WITHOUT ANY SPACES
final String kExtremeBio280NoSpaces =
    '${'BadmintonPickleballEveningWalkTableTennisVolleyballFootballX' * 4}'
    'EndBioNoSpaces280CharsTestString12345678';

const String kExtremeCity = 'Thiruvananthapuram · Kazhakkoottam';

const List<String> kExtreme20Hobbies = [
  'Badminton',
  'Football',
  'Basketball',
  'Pickleball',
  'Tennis',
  'Cricket',
  'Table Tennis',
  'Volleyball',
  'Evening Walk',
  'Running',
  'Cycling',
  'Gym Buddy',
  'Hiking',
  'Yoga',
  'Swimming',
  'Chess',
  'Board Games',
  'Guitar & Jamming',
  'Coding & Side Projects',
  'Competitive Beach Volleyball',
];

UserProfile buildExtremeUser({
  String id = 'u_extreme_me',
  String name = kExtremeName60,
  bool isGuest = false,
  bool onboardingCompleted = true,
  bool isFreeTonight = true,
  List<String> photos = const [kValid1x1PngDataUri, kValid1x1PngDataUri],
  List<String> hobbies = kExtreme20Hobbies,
}) {
  assert(kExtremeName60.length == 60);
  assert(kExtremeSingleTokenName60.length == 60);
  assert(kExtremeBio280NoSpaces.length == 280);
  assert(!kExtremeBio280NoSpaces.contains(' '));
  assert(kExtreme20Hobbies.length == 20);

  return UserProfile(
    id: id,
    email: 'adversarial.qa.engineer@afterphive.app',
    name: name,
    bio: kExtremeBio280NoSpaces,
    city: kExtremeCity,
    hobbies: hobbies,
    photos: photos,
    skillLevel: 'Casual / Just for Fun',
    availability: const [
      'Weekday Evenings (5–9 PM)',
      'Tonight / Spontaneous',
      'Early Mornings (6–8 AM)',
      'Weekends',
    ],
    onboardingCompleted: onboardingCompleted,
    isGuest: isGuest,
    verifiedMeetupsCount: 42,
    showUpCount: 42,
    reliabilityLabel: '42 Meetups · 100% Show-Up',
    isFreeTonight: isFreeTonight,
    freeTonightText:
        'Down for Competitive Beach Volleyball tonight in Kazhakkoottam, Thiruvananthapuram!',
    sharedHobbies: kExtreme20Hobbies.take(12).toList(),
    matchScore: 99,
    matchReason:
        'Both free weekday evenings in Kazhakkoottam for Badminton & Coding & Side Projects',
    distanceLabel: 'In Kazhakkoottam · 0.4 km away',
    likedYou: false,
    incomingSparkNote: kExtremeBio280NoSpaces.substring(0, 120),
  );
}

List<TonightBeacon> buildExtremeBeacons() {
  return [
    TonightBeacon(
      shortCode: 'TVM999',
      shareUrl: 'https://afterphive-backend.onrender.com/plan/TVM999',
      conversationId: 'grp_extreme_1',
      messageId: 'msg_plan_1',
      groupTitle:
          'Thiruvananthapuram Kazhakkoottam After-5 Badminton & Pickleball Squad',
      hobby: 'Coding & Side Projects',
      emoji: '🏸',
      title:
          'Kazhakkoottam Technopark Evening Doubles Marathon Championship Court 4',
      whenText: 'Tonight · 6:30 PM',
      startsAt: DateTime.now()
          .add(const Duration(hours: 1))
          .toUtc()
          .toIso8601String(),
      venueName:
          'Kazhakkoottam Smash Arena International Indoor Stadium Court #12',
      city: kExtremeCity,
      distanceLabel: '0.4 km away',
      rsvpCount: 15,
      maxSpots: 16,
      spotsLeft: 1,
      isRsvped: false,
      organizerName: kExtremeName60,
    ),
    TonightBeacon(
      shortCode: 'TVM998',
      shareUrl: 'https://afterphive-backend.onrender.com/plan/TVM998',
      conversationId: 'grp_extreme_2',
      messageId: 'msg_plan_2',
      groupTitle: 'Kazhakkoottam Sunset 10K Runners',
      hobby: 'Evening Walk',
      emoji: '🚶',
      title: 'Technopark Phase 3 Evening Walk',
      whenText: 'Tonight · 7:30 PM',
      venueName: 'Kazhakkoottam Bypass Walkway Gate 3',
      city: kExtremeCity,
      rsvpCount: 8,
      maxSpots: 8,
      spotsLeft: 0,
      isRsvped: true,
      organizerName: kExtremeSingleTokenName60,
    ),
  ];
}

List<ConversationItem> buildExtremeGroups() {
  final member1 = buildExtremeUser(id: 'm1');
  final member2 = buildExtremeUser(id: 'm2', name: kExtremeSingleTokenName60);
  return [
    ConversationItem(
      id: 'grp_extreme_1',
      type: 'group',
      isPublic: true,
      unreadCount: 142,
      title:
          'Thiruvananthapuram · Kazhakkoottam After-5 Competitive Badminton & Pickleball Doubles Squad',
      hobby: 'Coding & Side Projects',
      sharedHobbies: kExtreme20Hobbies.take(6).toList(),
      emoji: '🏸',
      city: kExtremeCity,
      distanceLabel: 'In Kazhakkoottam · 0.5 km',
      description: kExtremeBio280NoSpaces,
      nextSessionText:
          'Tonight · 6:30 PM @ Kazhakkoottam Smash Arena International Indoor Court 12',
      scheduleLabel: 'Weekdays · 6:30 PM',
      recurrenceRule: 'Weekdays',
      venueName:
          'Kazhakkoottam Smash Arena International Indoor Stadium Court #12',
      maxMembers: 24,
      memberCount: 18,
      memberIds: const ['u_extreme_me', 'm1', 'm2'],
      isMember: false,
      matchesMyHobby: true,
      membersPreview: [member1, member2, member1, member2],
      lastMessageText: kExtremeBio280NoSpaces,
      lastMessageAt: DateTime.now().toUtc().toIso8601String(),
    ),
    ConversationItem(
      id: 'grp_extreme_2',
      type: 'group',
      isPublic: true,
      unreadCount: 0,
      title: 'Kazhakkoottam Board Games & Chess',
      hobby: 'Board Games',
      sharedHobbies: const ['Board Games', 'Chess'],
      emoji: '🎲',
      city: kExtremeCity,
      description: 'Casual strategy board games after 6 PM.',
      nextSessionText: 'Tomorrow · 7:00 PM',
      venueName: 'Chai & Dice Cafe Kazhakkoottam',
      maxMembers: 16,
      memberCount: 16,
      memberIds: const ['u_extreme_me', 'm1'],
      isMember: true,
      matchesMyHobby: true,
      membersPreview: [member1],
      lastMessageText: 'Table reserved for 16 players!',
      lastMessageAt: DateTime.now().toUtc().toIso8601String(),
    ),
  ];
}

List<MatchItem> buildExtremeMatches() {
  return [
    MatchItem(
      matchId: 'match_1',
      conversationId: 'conv_fresh_1',
      hasMessages: false,
      sharedHobbies: const ['Coding & Side Projects', 'Badminton'],
      matchScore: 99,
      partner: buildExtremeUser(id: 'partner_1', name: kExtremeName60),
    ),
    MatchItem(
      matchId: 'match_2',
      conversationId: 'conv_fresh_2',
      hasMessages: false,
      sharedHobbies: kExtreme20Hobbies,
      matchScore: 96,
      partner:
          buildExtremeUser(id: 'partner_2', name: kExtremeSingleTokenName60),
    ),
  ];
}

List<ConversationItem> buildExtremeConversations() {
  return [
    ConversationItem(
      id: 'conv_direct_1',
      type: 'direct',
      isPublic: false,
      hasMessages: true,
      unreadCount: 150, // 99+ unread badge
      title: kExtremeName60,
      hobby: 'Coding & Side Projects',
      sharedHobbies: const ['Coding & Side Projects', 'Badminton'],
      emoji: '💻',
      city: kExtremeCity,
      description: '',
      nextSessionText: '',
      maxMembers: 2,
      memberCount: 2,
      memberIds: const ['u_extreme_me', 'partner_active_1'],
      isMember: true,
      matchesMyHobby: true,
      partner: buildExtremeUser(id: 'partner_active_1', name: kExtremeName60),
      lastMessageText: kExtremeBio280NoSpaces,
      lastMessageAt: DateTime.now().toUtc().toIso8601String(),
    ),
    ...buildExtremeGroups(),
  ];
}

List<Map<String, dynamic>> build50ChatMessagesJson(String conversationId) {
  final now = DateTime.now().toUtc();
  return List.generate(50, (i) {
    if (i == 47) {
      return {
        'id': 'msg_$i',
        'conversation_id': conversationId,
        'sender_id': 'system',
        'sender_name': 'AfterPhive',
        'sender_emoji': '⚡',
        'message_type': 'system',
        'text':
            '$kExtremeName60 joined Thiruvananthapuram · Kazhakkoottam Squad',
        'created_at':
            now.subtract(Duration(minutes: 50 - i)).toIso8601String(),
      };
    }
    if (i == 48) {
      return {
        'id': 'msg_$i',
        'conversation_id': conversationId,
        'sender_id': 'partner_active_1',
        'sender_name': kExtremeName60,
        'sender_emoji': '🏸',
        'message_type': 'plan',
        'text': 'Meetup Plan',
        'plan': {
          'short_code': 'TVM50',
          'share_url': 'https://afterphive-backend.onrender.com/plan/TVM50',
          'hobby': 'Coding & Side Projects',
          'emoji': '🏸',
          'title':
              'Kazhakkoottam Evening Badminton Doubles & Post-Game Chai Session',
          'when_text': 'Tonight · 6:30 PM',
          'starts_at':
              now.subtract(const Duration(hours: 1)).toIso8601String(),
          'location_text':
              'Kazhakkoottam Smash Arena International Indoor Stadium Court #12, Thiruvananthapuram',
          'max_spots': 4,
          'rsvp_user_ids': [
            'u_extreme_me',
            'partner_active_1',
            'm2',
            'm3',
          ],
          'waitlist_user_ids': ['m4', 'm5'],
          'vouched_user_ids': ['partner_active_1'],
          'vouched_by_user_ids': <String>[],
          'is_vouch_ready': true,
        },
        'created_at':
            now.subtract(Duration(minutes: 50 - i)).toIso8601String(),
      };
    }
    final isMine = i.isEven;
    final text = (i % 7 == 0)
        ? kExtremeBio280NoSpaces
        : 'Message #${i + 1} in $kExtremeCity — court rally after 6 PM!';
    return {
      'id': 'msg_$i',
      'conversation_id': conversationId,
      'sender_id': isMine ? 'u_extreme_me' : 'partner_active_1',
      'sender_name': isMine
          ? kExtremeName60
          : (i % 3 == 0 ? kExtremeSingleTokenName60 : kExtremeName60),
      'sender_emoji': '⚡',
      'message_type': 'text',
      'text': text,
      'created_at': now.subtract(Duration(minutes: 50 - i)).toIso8601String(),
    };
  });
}

// ============================================================================
// HERMETIC MOCK HTTP & WS TRANSPORT (NO PRODUCTION FILES MODIFIED)
// ============================================================================

class _AdversarialHttpOverrides extends HttpOverrides {
  final UserProfile user;
  final List<UserProfile> feed;
  final List<UserProfile> likesYou;
  final List<MatchItem> matches;
  final List<ConversationItem> conversations;
  final List<ConversationItem> publicGroups;
  final List<GroupInviteItem> pendingInvites;
  final List<TonightBeacon> beacons;
  final List<Map<String, dynamic>> Function(String convId) messagesBuilder;
  final int dailyLikesRemaining;
  final Duration wsDelay;

  _AdversarialHttpOverrides({
    required this.user,
    required this.feed,
    required this.likesYou,
    required this.matches,
    required this.conversations,
    required this.publicGroups,
    required this.pendingInvites,
    required this.beacons,
    required this.messagesBuilder,
    this.dailyLikesRemaining = 10,
    this.wsDelay = Duration.zero,
  });

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient(this);
  }
}

class _FakeHttpClient implements HttpClient {
  final _AdversarialHttpOverrides config;
  _FakeHttpClient(this.config);

  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  void close({bool force = false}) {}

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);
  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);
  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(method, url, config);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  @override
  final String method;
  @override
  final Uri uri;
  final _AdversarialHttpOverrides config;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  final List<int> _bodyBytes = [];

  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;
  @override
  bool bufferOutput = true;

  _FakeHttpClientRequest(this.method, this.uri, this.config);

  @override
  HttpHeaders get headers => _headers;

  @override
  Encoding encoding = utf8;

  @override
  Future<HttpClientResponse> get done => close();

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  void add(List<int> data) => _bodyBytes.addAll(data);

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.addAll(chunk);
    }
  }

  @override
  void write(Object? object) {
    if (object != null) {
      _bodyBytes.addAll(utf8.encode(object.toString()));
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final path = uri.path;

    if (path.contains('/ws/')) {
      if (config.wsDelay > Duration.zero) {
        await Future<void>.delayed(config.wsDelay);
      }
      return _FakeHttpClientResponse(404, utf8.encode('{}'));
    }

    Map<String, dynamic> payload = {};
    int status = 200;

    if (path.endsWith('/health')) {
      payload = {'ok': true};
    } else if (path.endsWith('/auth/me') ||
        path.endsWith('/profile/me') ||
        path.endsWith('/profile/free-tonight')) {
      payload = config.user.toJson();
    } else if (path.endsWith('/hobbies')) {
      payload = {};
    } else if (path.endsWith('/cities')) {
      payload = {
        'items': [
          const CityOption(
            city: 'Thiruvananthapuram',
            country: 'India',
            areas: ['Kazhakkoottam', 'Kowdiar', 'Technopark Phase 3'],
          ),
          ...CityOption.fallbackList,
        ]
            .map((c) => {
                  'city': c.city,
                  'country': c.country,
                  'areas': c.areas,
                })
            .toList(),
      };
    } else if (path.endsWith('/discover/feed')) {
      payload = {
        'items': config.feed.map((u) => u.toJson()).toList(),
        'daily_likes_remaining': config.dailyLikesRemaining,
        'daily_likes_limit': 10,
      };
    } else if (path.endsWith('/discover/tonight')) {
      payload = {
        'beacons': config.beacons.map((b) => b.toJson()).toList(),
        'free_players': config.feed.map((u) => u.toJson()).toList(),
      };
    } else if (path.endsWith('/discover/likes-you')) {
      payload = {
        'items': config.likesYou.map((u) => u.toJson()).toList(),
      };
    } else if (path.endsWith('/discover/matches')) {
      payload = {
        'items': config.matches.map((m) => m.toJson()).toList(),
      };
    } else if (path.endsWith('/discover/swipe')) {
      payload = {
        'matched': false,
        'action': 'like',
        'daily_likes_remaining':
            (config.dailyLikesRemaining - 1).clamp(0, 10),
      };
    } else if (path.endsWith('/discover/rewind')) {
      payload = {'rewound': false};
    } else if (path.endsWith('/discover/reset-passes')) {
      payload = {'reset_count': 2};
    } else if (path.endsWith('/groups/invites/pending')) {
      payload = {
        'items': config.pendingInvites
            .map((i) => {
                  'id': i.id,
                  'group_id': i.groupId,
                  'group_title': i.groupTitle,
                  'hobby': i.hobby,
                  'emoji': i.emoji,
                  'city': i.city,
                  'inviter_id': i.inviterId,
                  'inviter_name': i.inviterName,
                  'member_count': i.memberCount,
                  'max_members': i.maxMembers,
                })
            .toList(),
      };
    } else if (path.endsWith('/groups')) {
      if (method == 'POST') {
        payload = config.publicGroups.first.toJson();
      } else {
        payload = {
          'items': config.publicGroups.map((g) => g.toJson()).toList(),
        };
      }
    } else if (path.endsWith('/chats')) {
      payload = {
        'items': config.conversations.map((c) => c.toJson()).toList(),
      };
    } else if (path.contains('/chats/') && path.endsWith('/messages')) {
      final segs = uri.pathSegments;
      final chatIdx = segs.indexOf('chats');
      final convId = (chatIdx >= 0 && chatIdx + 1 < segs.length)
          ? segs[chatIdx + 1]
          : 'grp_extreme_1';
      if (method == 'POST') {
        final msgs = config.messagesBuilder(convId);
        payload = msgs.isNotEmpty
            ? msgs.last
            : {
                'id': 'msg_new_1',
                'conversation_id': convId,
                'sender_id': config.user.id,
                'sender_name': config.user.name,
                'sender_emoji': '⚡',
                'message_type': 'text',
                'text': 'Hello!',
                'created_at': DateTime.now().toUtc().toIso8601String(),
              };
      } else {
        payload = {'items': config.messagesBuilder(convId)};
      }
    } else if (path.contains('/chats/') && path.endsWith('/read')) {
      payload = {'ok': true};
    } else if (path.contains('/chats/')) {
      final convId = uri.pathSegments.last;
      final match = config.conversations.where((c) => c.id == convId);
      payload = match.isNotEmpty
          ? match.first.toJson()
          : (config.conversations.isNotEmpty
              ? config.conversations.first.toJson()
              : buildExtremeConversations().first.toJson());
    }

    return _FakeHttpClientResponse(status, utf8.encode(jsonEncode(payload)));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _map = {};

  @override
  bool chunkedTransferEncoding = false;
  @override
  int contentLength = -1;
  @override
  ContentType? contentType;

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _map.putIfAbsent(name.toLowerCase(), () => []).add(value.toString());
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = [value.toString()];
  }

  @override
  void removeAll(String name) => _map.remove(name.toLowerCase());

  @override
  void clear() => _map.clear();

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _map.forEach(action);
  }

  @override
  List<String>? operator [](String name) => _map[name.toLowerCase()];

  @override
  String? value(String name) => _map[name.toLowerCase()]?.firstOrNull;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;
  final HttpHeaders _headers = _FakeHttpHeaders();

  _FakeHttpClientResponse(this.statusCode, this._bytes) {
    _headers.set('content-type', 'application/json; charset=utf-8');
  }

  @override
  int get contentLength => _bytes.length;
  @override
  HttpHeaders get headers => _headers;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  List<Cookie> get cookies => const [];
  @override
  X509Certificate? get certificate => null;
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  Future<Socket> detachSocket() =>
      Future<Socket>.error(const SocketException('Not upgraded'));
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ============================================================================
// VIEWPORT, FONT SCALE & THEME MATRIX HELPERS
// ============================================================================

class ViewportSpec {
  final String label;
  final Size logicalSize;
  final double dpr;

  const ViewportSpec(this.label, this.logicalSize, this.dpr);
}

const List<ViewportSpec> kViewports = [
  ViewportSpec('320x568_iPhoneSE', Size(320, 568), 2.0),
  ViewportSpec('360x800_Android480dpi', Size(360, 800), 3.0),
  ViewportSpec('800x360_Landscape', Size(800, 360), 3.0),
];

const List<double> kFontScales = [1.0, 1.55, 2.0];

class ThemeSpec {
  final String label;
  final ThemeData theme;
  final ThemeMode mode;

  ThemeSpec(this.label, this.theme, this.mode);
}

List<ThemeSpec> get kThemes => [
      ThemeSpec('Light', AppTheme.consumerLightTheme, ThemeMode.light),
      ThemeSpec('Dark', AppTheme.consumerDarkTheme, ThemeMode.dark),
    ];

void configureTestViewport(
  WidgetTester tester,
  ViewportSpec vp,
  double fontScale,
) {
  tester.view.devicePixelRatio = vp.dpr;
  tester.view.physicalSize =
      Size(vp.logicalSize.width * vp.dpr, vp.logicalSize.height * vp.dpr);
  tester.platformDispatcher.textScaleFactorTestValue = fontScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

Future<AppProvider> createHydratedProvider({
  UserProfile? user,
  List<UserProfile>? feed,
  List<UserProfile>? likesYou,
  List<MatchItem>? matches,
  List<ConversationItem>? conversations,
  List<ConversationItem>? publicGroups,
  List<GroupInviteItem>? pendingInvites,
  List<TonightBeacon>? beacons,
  List<Map<String, dynamic>> Function(String convId)? messagesBuilder,
  int dailyLikesRemaining = 10,
  ThemeMode themeMode = ThemeMode.light,
  Duration wsDelay = Duration.zero,
}) async {
  final effectiveUser = user;
  final effectiveFeed = feed ??
      [
        buildExtremeUser(id: 'card_1', name: kExtremeName60),
        buildExtremeUser(
          id: 'card_2',
          name: kExtremeSingleTokenName60,
          photos: const [],
        ),
      ];
  final effectiveLikesYou = likesYou ??
      List.generate(
        105,
        (i) => buildExtremeUser(
          id: 'liker_$i',
          name: i == 0 ? kExtremeName60 : 'Buddy Liker #$i',
        ),
      );
  final effectiveMatches = matches ?? buildExtremeMatches();
  final effectiveConvs = conversations ?? buildExtremeConversations();
  final effectiveGroups = publicGroups ?? buildExtremeGroups();
  final effectiveInvites = pendingInvites ??
      List.generate(
        120,
        (i) => GroupInviteItem(
          id: 'inv_$i',
          groupId: 'grp_extreme_1',
          groupTitle:
              'Thiruvananthapuram · Kazhakkoottam After-5 Badminton Doubles Squad',
          hobby: 'Coding & Side Projects',
          emoji: '🏸',
          city: kExtremeCity,
          inviterId: 'inviter_$i',
          inviterName: i == 0 ? kExtremeName60 : 'Player $i',
          memberCount: 18,
          maxMembers: 24,
        ),
      );
  final effectiveBeacons = beacons ?? buildExtremeBeacons();
  final effectiveMsgs = messagesBuilder ?? build50ChatMessagesJson;

  final prevOverrides = HttpOverrides.current;
  HttpOverrides.global = _AdversarialHttpOverrides(
    user: effectiveUser ?? buildExtremeUser(),
    feed: effectiveFeed,
    likesYou: effectiveLikesYou,
    matches: effectiveMatches,
    conversations: effectiveConvs,
    publicGroups: effectiveGroups,
    pendingInvites: effectiveInvites,
    beacons: effectiveBeacons,
    messagesBuilder: effectiveMsgs,
    dailyLikesRemaining: dailyLikesRemaining,
    wsDelay: wsDelay,
  );
  addTearDown(() {
    HttpOverrides.global = prevOverrides;
  });

  final prefsMap = <String, Object>{
    'afterphive_theme_mode_v2': themeMode == ThemeMode.dark ? 'dark' : 'light',
    'afterphive_notif_primer_done_v2': true,
  };
  if (effectiveUser != null) {
    prefsMap['afterphive_access_token'] = 'test_access_jwt';
    prefsMap['afterphive_cached_user'] = jsonEncode(effectiveUser.toJson());
    prefsMap['afterphive_cached_feed_v2'] =
        jsonEncode(effectiveFeed.map((u) => u.toJson()).toList());
    prefsMap['afterphive_cached_groups_v2'] =
        jsonEncode(effectiveGroups.map((g) => g.toJson()).toList());
    prefsMap['afterphive_cached_chats_v2'] =
        jsonEncode(effectiveConvs.map((c) => c.toJson()).toList());
    prefsMap['afterphive_cached_matches_v2'] =
        jsonEncode(effectiveMatches.map((m) => m.toJson()).toList());
    prefsMap['afterphive_cached_tonight_v2'] =
        jsonEncode(effectiveBeacons.map((b) => b.toJson()).toList());
  }
  SharedPreferences.setMockInitialValues(prefsMap);

  final provider = AppProvider();
  await provider.initialize();
  if (effectiveUser != null && !provider.needsOnboarding) {
    await provider.refreshAllData();
  }
  return provider;
}

Widget wrapWithProvider(
  AppProvider provider,
  ThemeData theme,
  Widget home,
) {
  return ChangeNotifierProvider<AppProvider>.value(
    value: provider,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: home,
    ),
  );
}

Future<void> cleanUnmount(WidgetTester tester, AppProvider provider) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  provider.dispose();
}

// ============================================================================
// MAIN ADVERSARIAL TEST SUITE
// ============================================================================

void main() {
  // --------------------------------------------------------------------------
  // 1. FULL VIEWPORT × FONT-SCALE × THEME MATRIX FOR EVERY SCREEN & SHEET
  // --------------------------------------------------------------------------
  group('1. Exhaustive Screen & Modal Matrix (Viewports x FontScales x Themes)',
      () {
    for (final vp in kViewports) {
      for (final scale in kFontScales) {
        for (final th in kThemes) {
          final tag = '[${vp.label} | ${scale}x | ${th.label}]';

          testWidgets('AuthScreen (Create Account + Sign In) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: null,
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(provider, th.theme, const AuthScreen()),
            );
            await tester.pumpAndSettle();

            expect(find.text('Continue with Google'), findsOneWidget);
            expect(find.text('Get Started'), findsOneWidget);

            // Switch to Sign In mode and verify Forgot password? renders cleanly
            final signInSeg = find.text('Sign In').first;
            await tester.ensureVisible(signInSeg);
            await tester.pumpAndSettle();
            await tester.tap(signInSeg);
            await tester.pumpAndSettle();
            expect(find.text('Forgot password?'), findsOneWidget);

            await cleanUnmount(tester, provider);
          });

          for (final mode in OnboardingEditSection.values) {
            testWidgets('OnboardingScreen (${mode.name}) $tag', (tester) async {
              configureTestViewport(tester, vp, scale);
              final provider = await createHydratedProvider(
                user: buildExtremeUser(
                  onboardingCompleted:
                      mode != OnboardingEditSection.fullOnboarding,
                ),
                themeMode: th.mode,
              );

              await tester.pumpWidget(
                wrapWithProvider(
                  provider,
                  th.theme,
                  OnboardingScreen(mode: mode),
                ),
              );
              await tester.pumpAndSettle();

              if (mode == OnboardingEditSection.fullOnboarding) {
                // Step 1 -> Tap Continue -> Step 2
                expect(find.text('Continue'), findsOneWidget);
                await tester.tap(find.text('Continue'));
                await tester.pumpAndSettle();
                expect(find.text('Start Exploring'), findsOneWidget);
              } else if (mode == OnboardingEditSection.interestsOnly) {
                expect(find.text('Save Interests'), findsOneWidget);
              } else {
                expect(find.text('Save Profile'), findsOneWidget);
              }

              await cleanUnmount(tester, provider);
            });
          }

          testWidgets('MainShell + DiscoverScreen (Extreme Feed + 99+ Badges) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              dailyLikesRemaining: 0, // Stress-tests 0/10 likes banner too!
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(provider, th.theme, const MainShell()),
            );
            await tester.pumpAndSettle();

            expect(find.byType(DiscoverScreen), findsOneWidget);
            expect(find.byType(HobbySwipeCard), findsWidgets);
            expect(find.text('99+'), findsWidgets);

            await cleanUnmount(tester, provider);
          });

          testWidgets(
              'HobbySwipeCard Standalone (2 Photos + 20 Hobbies + 280c No-Space Bio) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );
            final profile = buildExtremeUser(
              id: 'card_photo_extreme',
              photos: const [kValid1x1PngDataUri, kValid1x1PngDataUri],
            ).toJson()
              ..['liked_you'] = true;

            await tester.pumpWidget(
              wrapWithProvider(
                provider,
                th.theme,
                Scaffold(
                  body: Padding(
                    padding: const EdgeInsets.all(12),
                    child: HobbySwipeCard(
                      profile: UserProfile.fromJson(profile),
                      catalog: HobbyCatalog.fallback,
                      isFrontCard: true,
                      onLike: () {},
                      onPass: () {},
                      onSparkTap: () {},
                      onTapCard: () {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              find.text('Kazhakkoottam, Thiruvananthapuram'),
              findsOneWidget,
            );

            await cleanUnmount(tester, provider);
          });

          testWidgets('GroupsScreen (Extreme Squads + Tonight Beacons + Invites) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(provider, th.theme, const GroupsScreen()),
            );
            await tester.pumpAndSettle();

            expect(find.text('Squads'), findsOneWidget);

            await cleanUnmount(tester, provider);
          });

          testWidgets('ChatsScreen (Extreme Matches + 99+ Unread Badges) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(provider, th.theme, const ChatsScreen()),
            );
            await tester.pumpAndSettle();

            expect(find.text('Messages'), findsOneWidget);
            expect(find.text('99+'), findsWidgets);

            await cleanUnmount(tester, provider);
          });

          testWidgets('ChatRoomScreen (50-Message Group Chat + Plan Card) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );
            final groupConv = buildExtremeGroups().first;

            await tester.pumpWidget(
              wrapWithProvider(
                provider,
                th.theme,
                ChatRoomScreen(
                  conversationId: groupConv.id,
                  initialConversation: groupConv,
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Scroll through the 50-message reverse ListView
            await tester.drag(find.byType(ListView), const Offset(0, 600));
            await tester.pumpAndSettle();

            await cleanUnmount(tester, provider);
          });

          testWidgets('ProfileScreen (Extreme Name, City, 280c Bio, 20 Hobbies) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(
                provider,
                th.theme,
                const Scaffold(body: ProfileScreen()),
              ),
            );
            await tester.pumpAndSettle();

            // Scroll down through entire ProfileScreen to build all lazy Sliver children
            await tester.drag(find.byType(ListView), const Offset(0, -500));
            await tester.pumpAndSettle();

            await cleanUnmount(tester, provider);
          });

          testWidgets('CityPickerSheet (Open + Search Long City Name) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(
                provider,
                th.theme,
                Builder(
                  builder: (ctx) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed: () => showCityPickerSheet(
                          ctx,
                          currentCity: kExtremeCity,
                        ),
                        child: const Text('Open City Picker'),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Open City Picker'));
            await tester.pumpAndSettle();

            expect(find.text('Choose Match Location'), findsOneWidget);
            await tester.enterText(
              find.byType(TextField),
              'Thiruvananthapuram',
            );
            await tester.pumpAndSettle();
            expect(find.text('Use "Thiruvananthapuram"'), findsOneWidget);

            await cleanUnmount(tester, provider);
          });

          testWidgets('GuestUpgradeSheet (Initial + Expanded Email Form) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(isGuest: true),
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(
                provider,
                th.theme,
                Builder(
                  builder: (ctx) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed: () => showGuestUpgradeSheet(
                          ctx,
                          actionLabel: 'match and chat in Kazhakkoottam',
                        ),
                        child: const Text('Open Guest Upgrade'),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Open Guest Upgrade'));
            await tester.pumpAndSettle();

            expect(find.text('Continue with Google'), findsOneWidget);
            final emailBtn = find.text('Continue with Email');
            await tester.ensureVisible(emailBtn);
            await tester.pumpAndSettle();
            await tester.tap(emailBtn);
            await tester.pumpAndSettle();
            expect(find.text('Save Account & Continue'), findsOneWidget);

            await cleanUnmount(tester, provider);
          });

          testWidgets('MatchCelebrationDialog (60c Single-Token Name + 20 Hobbies) $tag',
              (tester) async {
            configureTestViewport(tester, vp, scale);
            final provider = await createHydratedProvider(
              user: buildExtremeUser(),
              themeMode: th.mode,
            );

            await tester.pumpWidget(
              wrapWithProvider(
                provider,
                th.theme,
                Builder(
                  builder: (ctx) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed: () => showDialog<void>(
                          context: ctx,
                          builder: (_) => MatchCelebrationDialog(
                            me: buildExtremeUser(),
                            partner: buildExtremeUser(
                              id: 'partner_single_tok',
                              name: kExtremeSingleTokenName60,
                            ),
                            sharedHobbies: kExtreme20Hobbies,
                            onOpenChat: (_) {},
                          ),
                        ),
                        child: const Text('Open Match Dialog'),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Open Match Dialog'));
            await tester.pumpAndSettle();

            expect(find.text("It's a Match"), findsOneWidget);

            await cleanUnmount(tester, provider);
          });
        }
      }
    }
  });

  // --------------------------------------------------------------------------
  // 2. ZERO-ITEM EMPTY STATES & SECONDARY MODAL SHEETS STRESS TESTS
  // --------------------------------------------------------------------------
  group('2. 0-Item Empty States & Secondary Modal Sheets Stress Tests', () {
    for (final vp in [kViewports.first, kViewports.last]) {
      testWidgets('0-Item Empty States across Discover, Groups, Chats, ChatRoom, Profile [${vp.label} | 2.0x]',
          (tester) async {
        configureTestViewport(tester, vp, 2.0);
        final provider = await createHydratedProvider(
          user: buildExtremeUser(hobbies: const ['Badminton']),
          feed: const [],
          likesYou: const [],
          matches: const [],
          conversations: const [],
          publicGroups: const [],
          pendingInvites: const [],
          beacons: const [],
          messagesBuilder: (_) => const [],
        );

        // Discover empty state
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerDarkTheme,
            const Scaffold(body: DiscoverScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text("You're all caught up"), findsOneWidget);

        // Groups empty state
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerDarkTheme,
            const GroupsScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('No squads match'), findsOneWidget);

        // Chats empty state
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerDarkTheme,
            const ChatsScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No conversations yet'), findsOneWidget);

        // ChatRoom 0-message empty icebreakers
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerDarkTheme,
            const ChatRoomScreen(
              conversationId: 'conv_empty',
              fallbackTitle: kExtremeName60,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Start the conversation'), findsOneWidget);

        await cleanUnmount(tester, provider);
      });

      testWidgets('ChatRoom Share Game Pass Sheet & Notification Primer Sheet [${vp.label} | 2.0x]',
          (tester) async {
        configureTestViewport(tester, vp, 2.0);
        final provider = await createHydratedProvider(
          user: buildExtremeUser(),
        );
        final groupConv = buildExtremeGroups().first;

        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerLightTheme,
            ChatRoomScreen(
              conversationId: groupConv.id,
              initialConversation: groupConv,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Share Game Pass icon on the MeetupPlan card
        final shareBtn = find.byTooltip('Share Game Pass');
        await tester.ensureVisible(shareBtn);
        await tester.pumpAndSettle();
        await tester.tap(shareBtn);
        await tester.pumpAndSettle();

        expect(find.text('AFTERPHIVE GAME PASS'), findsOneWidget);

        await cleanUnmount(tester, provider);
      });

      testWidgets('NotificationPrimerSheet & UgcReportReasonSheet [${vp.label} | 2.0x]',
          (tester) async {
        configureTestViewport(tester, vp, 2.0);
        final provider = await createHydratedProvider(
          user: buildExtremeUser(),
        );

        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerDarkTheme,
            Builder(
              builder: (ctx) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => showNotificationPrimerSheet(ctx),
                      child: const Text('Open Notif Primer'),
                    ),
                    ElevatedButton(
                      onPressed: () => showUgcReportReasonSheet(
                        ctx,
                        title: 'Report $kExtremeName60',
                      ),
                      child: const Text('Open UGC Report'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Notif Primer'));
        await tester.pumpAndSettle();
        expect(find.text('Never miss an evening game'), findsOneWidget);

        Navigator.of(tester.element(find.text('Never miss an evening game')))
            .pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open UGC Report'));
        await tester.pumpAndSettle();
        expect(
          find.text('Spam, scam, or commercial promotion'),
          findsOneWidget,
        );

        await cleanUnmount(tester, provider);
      });
    }
  });

  // --------------------------------------------------------------------------
  // 3. ANDROID BACK NAVIGATION ON MAINSHELL TABS 1, 2, 3
  // --------------------------------------------------------------------------
  group('3. MainShell Android Back Navigation (PopScope)', () {
    testWidgets(
        'handlePopRoute() on MainShell tabs 1 (Squads), 2 (Messages), and 3 (Profile) returns to tab 0 (Discover) without popping route',
        (tester) async {
      configureTestViewport(tester, kViewports[1], 1.0);
      final provider = await createHydratedProvider(user: buildExtremeUser());
      bool rootPopped = false;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.consumerLightTheme,
            home: PopScope(
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) rootPopped = true;
              },
              child: const MainShell(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      IndexedStack currentStack() =>
          tester.widget<IndexedStack>(find.byType(IndexedStack));

      expect(currentStack().index, 0);

      for (final tab in [
        (1, 'Squads'),
        (2, 'Messages'),
        (3, 'Profile'),
      ]) {
        // Navigate to tab
        final navBar = find.byType(SafeArea).last;
        await tester.tap(
          find.descendant(of: navBar, matching: find.text(tab.$2)),
        );
        await tester.pumpAndSettle();
        expect(currentStack().index, tab.$1);

        // Trigger Android system back navigation
        final handled = await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(handled, isTrue);
        expect(
          currentStack().index,
          0,
          reason:
              'Android back from tab ${tab.$1} (${tab.$2}) must return to tab 0 (Discover)',
        );
        expect(
          rootPopped,
          isFalse,
          reason: 'MainShell route must NOT pop when returning from tab ${tab.$1}',
        );
        expect(find.byType(MainShell), findsOneWidget);
      }

      await cleanUnmount(tester, provider);
    });
  });

  // --------------------------------------------------------------------------
  // 4. HOBBYSWIPECARD GESTURE DISAMBIGUATION & THRESHOLD PHYSICS
  // --------------------------------------------------------------------------
  group('4. HobbySwipeCard Gesture Disambiguation & Commit Thresholds', () {
    testWidgets(
        'Vertical drag Offset(20, -180) does NOT commit swipe; 25% horizontal drag springs back; 42% horizontal drag commits swipe',
        (tester) async {
      configureTestViewport(tester, kViewports[1], 1.0); // 360x800
      int likes = 0;
      int passes = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.consumerLightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox.expand(
                child: HobbySwipeCard(
                  profile: buildExtremeUser(photos: const []),
                  catalog: HobbyCatalog.fallback,
                  isFrontCard: true,
                  canLike: true,
                  onLike: () => likes++,
                  onPass: () => passes++,
                  onSparkTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cardFinder = find.byType(HobbySwipeCard);
      final cardBox = tester.renderObject<RenderBox>(cardFinder);
      final cardWidth = cardBox.size.width;
      expect(cardWidth, closeTo(328.0, 0.1));

      // 4A. Vertical drag Offset(20, -180) MUST NOT commit horizontal swipe
      await tester.timedDrag(
        cardFinder,
        const Offset(20, -180),
        const Duration(milliseconds: 350),
      );
      await tester.pumpAndSettle();
      expect(
        likes,
        0,
        reason: 'Vertical drag Offset(20, -180) must NOT trigger onLike',
      );
      expect(
        passes,
        0,
        reason: 'Vertical drag Offset(20, -180) must NOT trigger onPass',
      );

      // 4B. Small horizontal drag (25% of card width) MUST spring back without committing
      await tester.timedDrag(
        cardFinder,
        Offset(cardWidth * 0.25, 0),
        const Duration(milliseconds: 450),
      );
      await tester.pumpAndSettle();
      expect(
        likes,
        0,
        reason: '25% width horizontal drag (< 38% commit threshold) must spring back',
      );
      expect(passes, 0);

      // 4C. 42% card-width horizontal drag (non-fling velocity < 950 px/s) MUST commit swipe!
      await tester.timedDrag(
        cardFinder,
        Offset(cardWidth * 0.42, 0),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(
        likes,
        1,
        reason:
            '42% width horizontal drag (> 38% kCommitWidthFraction) MUST commit right swipe!',
      );
    });
  });

  // --------------------------------------------------------------------------
  // 5. SEMANTICS & >= 48x48dp RENDERED TOUCH TARGET AUDIT
  // --------------------------------------------------------------------------
  group('5. Accessibility: Semantics & >= 48x48dp Touch Target Audit', () {
    void expectMin48TouchTarget(
      WidgetTester tester,
      Finder finder,
      String controlDescription,
    ) {
      expect(
        finder,
        findsWidgets,
        reason: 'Expected to find control: $controlDescription',
      );
      final box = tester.renderObject<RenderBox>(finder.first);
      expect(
        box.size.width,
        greaterThanOrEqualTo(48.0),
        reason:
            '$controlDescription rendered width (${box.size.width}) violates >= 48dp minimum touch target!',
      );
      expect(
        box.size.height,
        greaterThanOrEqualTo(48.0),
        reason:
            '$controlDescription rendered height (${box.size.height}) violates >= 48dp minimum touch target!',
      );
    }

    testWidgets(
        'HobbySwipeCard info/safety button & DiscoverScreen primary controls meet >= 48x48dp and Semantics',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        configureTestViewport(tester, kViewports[1], 1.0);

        final provider =
            await createHydratedProvider(user: buildExtremeUser());
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerLightTheme,
            const MainShell(),
          ),
        );
        await tester.pumpAndSettle();

        // Primary Discover action buttons
        for (final label in [
          'Undo last pass',
          'Pass on $kExtremeName60',
          'Send opening note to $kExtremeName60',
          'Invite $kExtremeName60 to play',
        ]) {
          final f = find.bySemanticsLabel(label);
          expectMin48TouchTarget(tester, f, 'Discover action "$label"');
          final sem = tester.getSemantics(f.first);
          expect(sem.flagsCollection.isButton, isTrue);
        }

        // HobbySwipeCard full profile & safety options info icon button
        final infoBtn = find.bySemanticsLabel(
          'View $kExtremeName60 full profile and safety options',
        );
        expectMin48TouchTarget(
          tester,
          infoBtn,
          'HobbySwipeCard info_outline safety button',
        );

        await cleanUnmount(tester, provider);
      } finally {
        semHandle.dispose();
      }
    });

    testWidgets(
        'GroupsScreen TonightBeacon "Request Spot" CTA & custom 2-char hobby filter chip meet >= 48x48dp',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        configureTestViewport(tester, kViewports[1], 1.0);

        final provider = await createHydratedProvider(
          user: buildExtremeUser(hobbies: const ['F1', 'Badminton']),
        );
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerLightTheme,
            const GroupsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        // Check TonightBeacon Request Spot button height >= 48dp
        final requestSpotBtn = find.widgetWithText(
          FilledButton,
          'Request Spot (15/16)',
        );
        expectMin48TouchTarget(
          tester,
          requestSpotBtn,
          'GroupsScreen TonightBeacon "Request Spot" FilledButton',
        );

        // Check 2-char hobby filter chip width & height >= 48dp
        final shortChip = find.bySemanticsLabel('F1 Squads');
        expectMin48TouchTarget(
          tester,
          shortChip,
          'GroupsScreen "F1 Squads" filter chip',
        );

        await cleanUnmount(tester, provider);
      } finally {
        semHandle.dispose();
      }
    });

    testWidgets(
        'ChatRoomScreen in-group sender moderation button & composer controls meet >= 48x48dp and Semantics',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        configureTestViewport(tester, kViewports[1], 1.0);

        final provider =
            await createHydratedProvider(user: buildExtremeUser());
        final groupConv = buildExtremeGroups().first;

        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerLightTheme,
            ChatRoomScreen(
              conversationId: groupConv.id,
              initialConversation: groupConv,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expectMin48TouchTarget(
          tester,
          find.bySemanticsLabel('Propose a meetup plan'),
          'ChatRoom "Plan" button',
        );
        expectMin48TouchTarget(
          tester,
          find.bySemanticsLabel('Send message'),
          'ChatRoom "Send message" button',
        );

        // Check in-group sender safety options button rendered size >= 48x48
        final senderSafetyBtn =
            find.bySemanticsLabel('$kExtremeName60 safety options');
        expectMin48TouchTarget(
          tester,
          senderSafetyBtn,
          'ChatRoomScreen in-group sender safety options button',
        );

        await cleanUnmount(tester, provider);
      } finally {
        semHandle.dispose();
      }
    });

    testWidgets(
        'ProfileScreen Free Tonight Switch.adaptive has accessible Semantics label and >= 48x48dp touch target',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        configureTestViewport(tester, kViewports[1], 1.0);

        final provider =
            await createHydratedProvider(user: buildExtremeUser());
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerLightTheme,
            const Scaffold(body: ProfileScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final switchFinder = find.byType(Switch);
        expect(switchFinder, findsOneWidget);
        final sem = tester.getSemantics(switchFinder);
        expect(
          sem.label.trim(),
          isNotEmpty,
          reason:
              'ProfileScreen Free Tonight Switch.adaptive is missing a Semantics label for screen readers!',
        );
        expectMin48TouchTarget(
          tester,
          switchFinder,
          'ProfileScreen Free Tonight Switch.adaptive',
        );

        await cleanUnmount(tester, provider);
      } finally {
        semHandle.dispose();
      }
    });

    testWidgets(
        'AuthScreen & DiscoverScreen RichText brand headers honor MediaQuery textScaleFactor (2.0x) and interactive InkWells expose button SemanticsFlag',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        // Compare rendered height of AuthScreen 'AfterPhive.' RichText at 1.0x vs 2.0x
        configureTestViewport(tester, kViewports[1], 1.0);
        final p1 = await createHydratedProvider(user: null);
        await tester.pumpWidget(
          wrapWithProvider(
            p1,
            AppTheme.consumerLightTheme,
            const AuthScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final brandRich1 = find.byWidgetPredicate(
          (w) =>
              w is RichText && w.text.toPlainText().trim() == 'AfterPhive.',
        );
        final h1 =
            tester.renderObject<RenderBox>(brandRich1.first).size.height;
        await cleanUnmount(tester, p1);

        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        final p2 = await createHydratedProvider(user: null);
        await tester.pumpWidget(
          wrapWithProvider(
            p2,
            AppTheme.consumerLightTheme,
            const AuthScreen(),
          ),
        );
        await tester.pumpAndSettle();
        final h2 =
            tester.renderObject<RenderBox>(brandRich1.first).size.height;
        await cleanUnmount(tester, p2);

        expect(
          h2,
          greaterThan(h1 * 1.4),
          reason:
              'Raw RichText("AfterPhive.") ignores system MediaQuery accessibility font scaling (remained ${h2}px vs ${h1}px at 2.0x)!',
        );
      } finally {
        semHandle.dispose();
      }
    });

    testWidgets(
        'MatchCelebrationDialog icebreaker tiles & ChatsScreen conversation rows expose SemanticsFlag.isButton',
        (tester) async {
      final semHandle = tester.ensureSemantics();
      try {
        configureTestViewport(tester, kViewports[1], 1.0);

        final provider =
            await createHydratedProvider(user: buildExtremeUser());
        await tester.pumpWidget(
          wrapWithProvider(
            provider,
            AppTheme.consumerLightTheme,
            MatchCelebrationDialog(
              me: buildExtremeUser(),
              partner: buildExtremeUser(id: 'p2', name: 'Aarav Mehta'),
              sharedHobbies: const ['Badminton'],
              onOpenChat: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final icebreaker =
            find.text('Free tonight for a quick game or walk?');
        expect(icebreaker, findsOneWidget);
        final icebreakerInkWell = find.ancestor(
          of: icebreaker,
          matching: find.byType(InkWell),
        );
        final sem = tester.getSemantics(icebreakerInkWell.first);
        expect(
          sem.flagsCollection.isButton,
          isTrue,
          reason:
              'MatchCelebrationDialog 1-tap icebreaker InkWell lacks Semantics(button: true)!',
        );

        await cleanUnmount(tester, provider);
      } finally {
        semHandle.dispose();
      }
    });
  });

  // --------------------------------------------------------------------------
  // 6. LIFECYCLE & TIMER LEAK AUDIT (CHATROOMSCREEN DISPOSE DURING WS CONNECT)
  // --------------------------------------------------------------------------
  group('6. Lifecycle & Timer Leak Audit', () {
    testWidgets(
        'Popping ChatRoomScreen while RealtimeChatSocket.connect() is in-flight MUST NOT leak a periodic _pollTimer after dispose()',
        (tester) async {
      configureTestViewport(tester, kViewports[1], 1.0);
      final provider = await createHydratedProvider(
        user: buildExtremeUser(),
        wsDelay: const Duration(milliseconds: 120),
      );
      final groupConv = buildExtremeGroups().first;

      await tester.pumpWidget(
        wrapWithProvider(
          provider,
          AppTheme.consumerLightTheme,
          Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(
                    builder: (_) => ChatRoomScreen(
                      conversationId: groupConv.id,
                      initialConversation: groupConv,
                    ),
                  ),
                ),
                child: const Text('Open Room'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Push ChatRoomScreen (starts _initRoom -> awaits _socket.connect for 120ms)
      await tester.tap(find.text('Open Room'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.byType(ChatRoomScreen), findsOneWidget);

      // User presses Back BEFORE _socket.connect finishes (at 30ms < 120ms)!
      Navigator.of(tester.element(find.byType(ChatRoomScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ChatRoomScreen), findsNothing);

      // Advance past the 120ms wsDelay so _socket.connect completes after ChatRoomScreen.dispose()
      await tester.pump(const Duration(milliseconds: 150));

      await cleanUnmount(tester, provider);
      // If ChatRoomScreen._initRoom() lacked `if (!mounted) return;` after `await _socket.connect(...)`,
      // `_pollTimer = Timer.periodic(...)` is now leaked and Flutter's test harness will fail with `!timersPending`!
    });
  });
}
