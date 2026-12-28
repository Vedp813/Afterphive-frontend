class CityOption {
  final String city;
  final String country;
  final List<String> areas;

  const CityOption({
    required this.city,
    required this.country,
    this.areas = const [],
  });

  factory CityOption.fromJson(Map<String, dynamic> json) {
    return CityOption(
      city: (json['city'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      areas: (json['areas'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  static const List<CityOption> fallbackList = [
    CityOption(city: 'Bengaluru', country: 'India', areas: ['Indiranagar', 'Koramangala', 'HSR Layout', 'Whitefield', 'JP Nagar']),
    CityOption(city: 'Mumbai', country: 'India', areas: ['Bandra', 'Andheri', 'Powai', 'Juhu', 'Colaba']),
    CityOption(city: 'Pune', country: 'India', areas: ['Koregaon Park', 'Baner', 'Viman Nagar', 'Kothrud']),
    CityOption(city: 'Delhi NCR', country: 'India', areas: ['Hauz Khas', 'Saket', 'Connaught Place', 'Gurugram', 'Noida']),
    CityOption(city: 'Hyderabad', country: 'India', areas: ['Jubilee Hills', 'Gachibowli', 'HITEC City', 'Banjara Hills']),
    CityOption(city: 'Ahmedabad', country: 'India', areas: ['Navrangpura', 'Prahlad Nagar', 'Bodakdev', 'SG Highway']),
    CityOption(city: 'Chennai', country: 'India', areas: ['Adyar', 'Anna Nagar', 'Besant Nagar', 'OMR']),
    CityOption(city: 'Kolkata', country: 'India', areas: ['Salt Lake', 'Ballygunge', 'New Town']),
    CityOption(city: 'Chandigarh', country: 'India', areas: ['Sector 17', 'Sector 35']),
    CityOption(city: 'Jaipur', country: 'India', areas: ['C-Scheme', 'Malviya Nagar']),
    CityOption(city: 'Kochi', country: 'India', areas: ['Panampilly Nagar', 'Fort Kochi']),
    CityOption(city: 'Goa', country: 'India', areas: ['Panjim', 'Assagao', 'Anjuna']),
    CityOption(city: 'Surat', country: 'India', areas: ['Vesu', 'Adajan']),
    CityOption(city: 'Vadodara', country: 'India', areas: ['Alkapuri', 'Gotri']),
    CityOption(city: 'New York', country: 'USA', areas: ['Manhattan', 'Brooklyn', 'Williamsburg', 'Jersey City']),
    CityOption(city: 'San Francisco', country: 'USA', areas: ['Marina', 'Mission', 'SoMa', 'Palo Alto', 'San Jose']),
    CityOption(city: 'Seattle', country: 'USA', areas: ['Capitol Hill', 'Ballard', 'Bellevue']),
    CityOption(city: 'Los Angeles', country: 'USA', areas: ['Santa Monica', 'Venice', 'Culver City']),
    CityOption(city: 'Austin', country: 'USA', areas: ['Zilker', 'East Austin', 'Downtown']),
    CityOption(city: 'Chicago', country: 'USA', areas: ['Lincoln Park', 'West Loop']),
    CityOption(city: 'Boston', country: 'USA', areas: ['Back Bay', 'Cambridge', 'Somerville']),
    CityOption(city: 'Toronto', country: 'Canada', areas: ['Downtown', 'High Park', 'Liberty Village', 'Mississauga']),
    CityOption(city: 'Vancouver', country: 'Canada', areas: ['Kitsilano', 'Mount Pleasant', 'Yaletown']),
    CityOption(city: 'Waterloo', country: 'Canada', areas: ['Uptown Waterloo', 'Kitchener']),
    CityOption(city: 'Montreal', country: 'Canada', areas: ['Plateau', 'Mile End']),
    CityOption(city: 'London', country: 'UK', areas: ['Shoreditch', 'Clapham', 'Islington', 'Camden']),
    CityOption(city: 'Dublin', country: 'Ireland', areas: ['Grand Canal', 'Ranelagh']),
    CityOption(city: 'Berlin', country: 'Germany', areas: ['Kreuzberg', 'Mitte']),
    CityOption(city: 'Amsterdam', country: 'Netherlands', areas: ['De Pijp', 'Jordaan']),
    CityOption(city: 'Dubai', country: 'UAE', areas: ['Dubai Marina', 'JLT', 'Downtown']),
    CityOption(city: 'Singapore', country: 'Singapore', areas: ['Tiong Bahru', 'East Coast', 'Marina Bay']),
    CityOption(city: 'Sydney', country: 'Australia', areas: ['Surry Hills', 'Bondi', 'Newtown']),
    CityOption(city: 'Melbourne', country: 'Australia', areas: ['Fitzroy', 'St Kilda', 'Carlton']),
  ];
}

class HobbyItem {
  final String name;
  final String emoji;

  const HobbyItem({required this.name, required this.emoji});

  factory HobbyItem.fromJson(Map<String, dynamic> json) {
    return HobbyItem(
      name: (json['name'] ?? '').toString(),
      emoji: (json['emoji'] ?? '⚡').toString(),
    );
  }
}

class HobbyCategory {
  final String category;
  final String icon;
  final List<HobbyItem> items;

  const HobbyCategory({
    required this.category,
    required this.icon,
    required this.items,
  });

  factory HobbyCategory.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? []);
    return HobbyCategory(
      category: (json['category'] ?? '').toString(),
      icon: (json['icon'] ?? '⚡').toString(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(HobbyItem.fromJson)
          .toList(),
    );
  }
}

class HobbyCatalog {
  final List<HobbyCategory> categories;
  final List<String> skillLevels;
  final List<String> availabilitySlots;

  const HobbyCatalog({
    required this.categories,
    required this.skillLevels,
    required this.availabilitySlots,
  });

  static const HobbyCatalog fallback = HobbyCatalog(
    categories: [
      HobbyCategory(
        category: 'Sports & Court',
        icon: '🏸',
        items: [
          HobbyItem(name: 'Badminton', emoji: '🏸'),
          HobbyItem(name: 'Football', emoji: '⚽'),
          HobbyItem(name: 'Basketball', emoji: '🏀'),
          HobbyItem(name: 'Pickleball', emoji: '🏓'),
          HobbyItem(name: 'Tennis', emoji: '🎾'),
          HobbyItem(name: 'Cricket', emoji: '🏏'),
          HobbyItem(name: 'Table Tennis', emoji: '🏓'),
          HobbyItem(name: 'Volleyball', emoji: '🏐'),
        ],
      ),
      HobbyCategory(
        category: 'Walks, Runs & Fitness',
        icon: '🚶',
        items: [
          HobbyItem(name: 'Evening Walk', emoji: '🚶'),
          HobbyItem(name: 'Running', emoji: '🏃'),
          HobbyItem(name: 'Cycling', emoji: '🚴'),
          HobbyItem(name: 'Gym Buddy', emoji: '🏋️'),
          HobbyItem(name: 'Hiking', emoji: '🥾'),
          HobbyItem(name: 'Yoga', emoji: '🧘'),
          HobbyItem(name: 'Swimming', emoji: '🏊'),
          HobbyItem(name: 'Skating', emoji: '🛼'),
        ],
      ),
      HobbyCategory(
        category: 'Games, Chai & Social',
        icon: '♟️',
        items: [
          HobbyItem(name: 'Chess', emoji: '♟️'),
          HobbyItem(name: 'Board Games', emoji: '🎲'),
          HobbyItem(name: 'Coffee & Walk', emoji: '☕'),
          HobbyItem(name: 'Book Club', emoji: '📚'),
          HobbyItem(name: 'Trivia & Quizzes', emoji: '🧠'),
          HobbyItem(name: 'Foodie Walks', emoji: '🍜'),
        ],
      ),
      HobbyCategory(
        category: 'Creative & Jamming',
        icon: '🎸',
        items: [
          HobbyItem(name: 'Guitar & Jamming', emoji: '🎸'),
          HobbyItem(name: 'Photography', emoji: '📸'),
          HobbyItem(name: 'Sketching & Art', emoji: '🎨'),
          HobbyItem(name: 'Co-op Gaming', emoji: '🎮'),
          HobbyItem(name: 'Coding & Side Projects', emoji: '💻'),
        ],
      ),
    ],
    skillLevels: [
      'Casual / Just for Fun',
      'Beginner Friendly',
      'Intermediate',
      'Competitive',
    ],
    availabilitySlots: [
      'Weekday Evenings (5–9 PM)',
      'Tonight / Spontaneous',
      'Early Mornings (6–8 AM)',
      'Weekends',
    ],
  );

  factory HobbyCatalog.fromJson(Map<String, dynamic> json) {
    final cats = (json['categories'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(HobbyCategory.fromJson)
        .toList();
    final skills = (json['skill_levels'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final slots = (json['availability_slots'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    return HobbyCatalog(
      categories: cats.isEmpty ? fallback.categories : cats,
      skillLevels: skills.isEmpty ? fallback.skillLevels : skills,
      availabilitySlots: slots.isEmpty ? fallback.availabilitySlots : slots,
    );
  }

  String emojiFor(String hobby) {
    final lower = hobby.trim().toLowerCase();
    for (final cat in categories) {
      for (final item in cat.items) {
        if (item.name.toLowerCase() == lower) return item.emoji;
      }
    }
    return '⚡';
  }
}

class UserProfile {
  final String id;
  final String email;
  final String name;
  final String bio;
  final String city;
  final List<String> hobbies;
  final List<String> photos;
  final String skillLevel;
  final List<String> availability;
  final List<String> lookingFor;
  final String avatarEmoji;
  final String avatarColor;
  final bool onboardingCompleted;
  final bool isDemo;
  final bool isGuest;

  // Discovery compatibility metadata
  final List<String> sharedHobbies;
  final int matchScore;
  final String matchReason;
  final String distanceLabel;
  final bool likedYou;
  final String incomingSparkNote;

  const UserProfile({
    required this.id,
    this.email = '',
    required this.name,
    this.bio = '',
    this.city = 'Nearby',
    this.hobbies = const [],
    this.photos = const [],
    this.skillLevel = 'Casual / Just for Fun',
    this.availability = const [],
    this.lookingFor = const [],
    this.avatarEmoji = '⚡',
    this.avatarColor = '#2EE59D',
    this.onboardingCompleted = false,
    this.isDemo = false,
    this.isGuest = false,
    this.sharedHobbies = const [],
    this.matchScore = 75,
    this.matchReason = '',
    this.distanceLabel = '',
    this.likedYou = false,
    this.incomingSparkNote = '',
  });

  String? get primaryPhoto => photos.isNotEmpty ? photos.first : null;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? 'AfterPhiver').toString(),
      bio: (json['bio'] ?? '').toString(),
      city: (json['city'] ?? 'Nearby').toString(),
      hobbies: (json['hobbies'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      photos: (json['photos'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((s) => s.isNotEmpty)
          .take(2)
          .toList(),
      skillLevel: (json['skill_level'] ?? 'Casual / Just for Fun').toString(),
      availability: (json['availability'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      lookingFor: (json['looking_for'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      avatarEmoji: (json['avatar_emoji'] ?? '⚡').toString(),
      avatarColor: (json['avatar_color'] ?? '#2EE59D').toString(),
      onboardingCompleted: json['onboarding_completed'] == true,
      isDemo: json['is_demo'] == true,
      isGuest: json['is_guest'] == true,
      sharedHobbies: (json['shared_hobbies'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      matchScore: (json['match_score'] is num)
          ? (json['match_score'] as num).toInt()
          : 78,
      matchReason: (json['match_reason'] ?? '').toString(),
      distanceLabel: (json['distance_label'] ?? '').toString(),
      likedYou: json['liked_you'] == true,
      incomingSparkNote: (json['incoming_spark_note'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'bio': bio,
        'city': city,
        'hobbies': hobbies,
        'photos': photos,
        'skill_level': skillLevel,
        'availability': availability,
        'looking_for': lookingFor,
        'avatar_emoji': avatarEmoji,
        'avatar_color': avatarColor,
        'onboarding_completed': onboardingCompleted,
        'is_demo': isDemo,
        'is_guest': isGuest,
      };
}

class DiscoverFeedResult {
  final List<UserProfile> items;
  final int? dailyLikesRemaining;
  final int dailyLikesLimit;
  final String? nextResetAt;
  final int? secondsUntilReset;

  const DiscoverFeedResult({
    required this.items,
    this.dailyLikesRemaining,
    this.dailyLikesLimit = 10,
    this.nextResetAt,
    this.secondsUntilReset,
  });

  factory DiscoverFeedResult.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? []);
    return DiscoverFeedResult(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList(),
      dailyLikesRemaining: (json['daily_likes_remaining'] is num)
          ? (json['daily_likes_remaining'] as num).toInt()
          : null,
      dailyLikesLimit: (json['daily_likes_limit'] is num)
          ? (json['daily_likes_limit'] as num).toInt()
          : 10,
      nextResetAt: json['next_reset_at']?.toString(),
      secondsUntilReset: (json['seconds_until_reset'] is num)
          ? (json['seconds_until_reset'] as num).toInt()
          : null,
    );
  }
}

class SwipeResult {
  final bool matched;
  final String action;
  final String? conversationId;
  final List<String> sharedHobbies;
  final int matchScore;
  final UserProfile? partner;
  final int? dailyLikesRemaining;
  final int? dailyLikesLimit;
  final String? nextResetAt;
  final int? secondsUntilReset;

  const SwipeResult({
    required this.matched,
    required this.action,
    this.conversationId,
    this.sharedHobbies = const [],
    this.matchScore = 80,
    this.partner,
    this.dailyLikesRemaining,
    this.dailyLikesLimit,
    this.nextResetAt,
    this.secondsUntilReset,
  });

  factory SwipeResult.fromJson(Map<String, dynamic> json) {
    return SwipeResult(
      matched: json['matched'] == true,
      action: (json['action'] ?? 'like').toString(),
      conversationId: json['conversation_id']?.toString(),
      sharedHobbies: (json['shared_hobbies'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      matchScore: (json['match_score'] is num)
          ? (json['match_score'] as num).toInt()
          : 82,
      partner: json['partner'] is Map<String, dynamic>
          ? UserProfile.fromJson(json['partner'] as Map<String, dynamic>)
          : null,
      dailyLikesRemaining: (json['daily_likes_remaining'] is num)
          ? (json['daily_likes_remaining'] as num).toInt()
          : null,
      dailyLikesLimit: (json['daily_likes_limit'] is num)
          ? (json['daily_likes_limit'] as num).toInt()
          : null,
      nextResetAt: json['next_reset_at']?.toString(),
      secondsUntilReset: (json['seconds_until_reset'] is num)
          ? (json['seconds_until_reset'] as num).toInt()
          : null,
    );
  }
}

class MatchItem {
  final String matchId;
  final String conversationId;
  final bool hasMessages;
  final List<String> sharedHobbies;
  final int matchScore;
  final UserProfile partner;

  const MatchItem({
    required this.matchId,
    required this.conversationId,
    this.hasMessages = false,
    required this.sharedHobbies,
    required this.matchScore,
    required this.partner,
  });

  factory MatchItem.fromJson(Map<String, dynamic> json) {
    return MatchItem(
      matchId: (json['match_id'] ?? '').toString(),
      conversationId: (json['conversation_id'] ?? '').toString(),
      hasMessages: json['has_messages'] == true,
      sharedHobbies: (json['shared_hobbies'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      matchScore: (json['match_score'] is num)
          ? (json['match_score'] as num).toInt()
          : 80,
      partner: UserProfile.fromJson(
        (json['partner'] as Map<String, dynamic>? ?? {}),
      ),
    );
  }
}

class ConversationItem {
  final String id;
  final String type; // 'direct' or 'group'
  final bool isPublic;
  final bool hasMessages;
  final String title;
  final String hobby;
  final List<String> sharedHobbies;
  final String emoji;
  final String city;
  final String distanceLabel;
  final String notificationMode;
  final String description;
  final String nextSessionText;
  final int maxMembers;
  final int memberCount;
  final List<String> memberIds;
  final bool isMember;
  final bool matchesMyHobby;
  final UserProfile? partner;
  final List<UserProfile> membersPreview;
  final String lastMessageText;
  final String lastMessageAt;

  const ConversationItem({
    required this.id,
    required this.type,
    required this.isPublic,
    this.hasMessages = true,
    required this.title,
    required this.hobby,
    required this.sharedHobbies,
    required this.emoji,
    required this.city,
    this.distanceLabel = '',
    this.notificationMode = 'plans_only',
    required this.description,
    required this.nextSessionText,
    required this.maxMembers,
    required this.memberCount,
    required this.memberIds,
    required this.isMember,
    required this.matchesMyHobby,
    this.partner,
    this.membersPreview = const [],
    required this.lastMessageText,
    required this.lastMessageAt,
  });

  bool get isGroup => type == 'group';

  factory ConversationItem.fromJson(Map<String, dynamic> json) {
    final t = (json['type'] ?? 'direct').toString();
    final lastMsg = (json['last_message_text'] ?? '').toString();
    final bool inferredHasMessages = json.containsKey('has_messages')
        ? json['has_messages'] == true
        : (t == 'group' ||
            (lastMsg.trim().isNotEmpty &&
                lastMsg != 'Matched on AfterPhive! Say hi 👋' &&
                lastMsg != 'Chat started! Plan a session 👋'));
    return ConversationItem(
      id: (json['id'] ?? '').toString(),
      type: t,
      isPublic: json['is_public'] == true,
      hasMessages: inferredHasMessages,
      title: (json['title'] ?? 'Hobby Chat').toString(),
      hobby: (json['hobby'] ?? '').toString(),
      sharedHobbies: (json['shared_hobbies'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      emoji: (json['emoji'] ?? '⚡').toString(),
      city: (json['city'] ?? 'Nearby').toString(),
      distanceLabel: (json['distance_label'] ?? '').toString(),
      notificationMode: (json['notification_mode'] ??
              (t == 'direct' ? 'all' : 'plans_only'))
          .toString(),
      description: (json['description'] ?? '').toString(),
      nextSessionText: (json['next_session_text'] ?? '').toString(),
      maxMembers: (json['max_members'] is num)
          ? (json['max_members'] as num).toInt()
          : 20,
      memberCount: (json['member_count'] is num)
          ? (json['member_count'] as num).toInt()
          : 1,
      memberIds: (json['member_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      isMember: json['is_member'] == true,
      matchesMyHobby: json['matches_my_hobby'] == true,
      partner: json['partner'] is Map<String, dynamic>
          ? UserProfile.fromJson(json['partner'] as Map<String, dynamic>)
          : null,
      membersPreview: (json['members_preview'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList(),
      lastMessageText: (json['last_message_text'] ?? '').toString(),
      lastMessageAt: (json['last_message_at'] ?? '').toString(),
    );
  }
}

class MeetupPlan {
  final String hobby;
  final String emoji;
  final String title;
  final String whenText;
  final String locationText;
  final int? maxSpots;
  final List<String> rsvpUserIds;
  final List<String> waitlistUserIds;

  const MeetupPlan({
    required this.hobby,
    required this.emoji,
    required this.title,
    required this.whenText,
    required this.locationText,
    this.maxSpots,
    required this.rsvpUserIds,
    this.waitlistUserIds = const [],
  });

  bool get isFull =>
      maxSpots != null && maxSpots! >= 2 && rsvpUserIds.length >= maxSpots!;

  factory MeetupPlan.fromJson(Map<String, dynamic> json) {
    return MeetupPlan(
      hobby: (json['hobby'] ?? 'Hangout').toString(),
      emoji: (json['emoji'] ?? '📅').toString(),
      title: (json['title'] ?? 'After-5 Session').toString(),
      whenText: (json['when_text'] ?? 'Today · 6:30 PM').toString(),
      locationText: (json['location_text'] ?? 'TBD').toString(),
      maxSpots: (json['max_spots'] is num && (json['max_spots'] as num) >= 2)
          ? (json['max_spots'] as num).toInt()
          : null,
      rsvpUserIds: (json['rsvp_user_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      waitlistUserIds: (json['waitlist_user_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String senderEmoji;
  final String messageType; // 'text', 'plan', 'system'
  final String text;
  final MeetupPlan? plan;
  final String createdAt;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.senderEmoji,
    required this.messageType,
    required this.text,
    this.plan,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: (json['id'] ?? '').toString(),
      conversationId: (json['conversation_id'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      senderName: (json['sender_name'] ?? 'Buddy').toString(),
      senderEmoji: (json['sender_emoji'] ?? '⚡').toString(),
      messageType: (json['message_type'] ?? 'text').toString(),
      text: (json['text'] ?? '').toString(),
      plan: json['plan'] is Map<String, dynamic>
          ? MeetupPlan.fromJson(json['plan'] as Map<String, dynamic>)
          : null,
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}
