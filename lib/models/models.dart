import 'package:intl/intl.dart';

class CityOption {
  final String city;
  final String country;
  final List<String> aliases;
  final List<String> areas;

  const CityOption({
    required this.city,
    required this.country,
    this.aliases = const [],
    this.areas = const [],
  });

  factory CityOption.fromJson(Map<String, dynamic> json) {
    final cityStr = (json['city'] ?? '').toString();
    final rawAliases = (json['aliases'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    // Merge built-in aliases if server payload omitted them
    final fallbackMatch = fallbackList
        .where((f) => f.city.toLowerCase() == cityStr.toLowerCase())
        .firstOrNull;
    final mergedAliases = <String>{
      ...rawAliases,
      ...?fallbackMatch?.aliases,
    }.toList();
    return CityOption(
      city: cityStr,
      country: (json['country'] ?? '').toString(),
      aliases: mergedAliases,
      areas: (json['areas'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  bool matchesQuery(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    return city.toLowerCase().contains(lowerQuery) ||
        country.toLowerCase().contains(lowerQuery) ||
        aliases.any((al) => al.toLowerCase().contains(lowerQuery)) ||
        areas.any((a) => a.toLowerCase().contains(lowerQuery));
  }

  /// Canonicalizes typed city / alias / neighborhood input (e.g. "blr" -> "Bengaluru", "indiranagar" -> "Bengaluru · Indiranagar").
  static String normalizeCityInput(
    String raw, [
    List<CityOption> catalog = fallbackList,
  ]) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return 'Bengaluru';
    final lower = cleaned.toLowerCase();
    for (final c in catalog) {
      if (c.city.toLowerCase() == lower ||
          c.aliases.any((al) => al.toLowerCase() == lower)) {
        return c.city;
      }
      for (final area in c.areas) {
        if (area.toLowerCase() == lower ||
            '${c.city} · $area'.toLowerCase() == lower ||
            '${c.city}, $area'.toLowerCase() == lower) {
          return '${c.city} · $area';
        }
      }
    }
    if (cleaned == cleaned.toLowerCase()) {
      return cleaned
          .split(' ')
          .map((w) => w.isEmpty
              ? w
              : '${String.fromCharCode(w.runes.first).toUpperCase()}${String.fromCharCodes(w.runes.skip(1)).toLowerCase()}')
          .join(' ');
    }
    return cleaned;
  }

  static const List<CityOption> fallbackList = [
    CityOption(city: 'Bengaluru', country: 'India', aliases: ['bangalore', 'blr', 'banglore'], areas: ['Indiranagar', 'Koramangala', 'HSR Layout', 'Whitefield', 'JP Nagar', 'Jayanagar', 'Malleswaram']),
    CityOption(city: 'Mumbai', country: 'India', aliases: ['bombay', 'navi mumbai', 'thane'], areas: ['Bandra', 'Andheri', 'Powai', 'Juhu', 'Colaba']),
    CityOption(city: 'Pune', country: 'India', aliases: ['poona'], areas: ['Koregaon Park', 'Baner', 'Viman Nagar', 'Kothrud']),
    CityOption(city: 'Delhi NCR', country: 'India', aliases: ['delhi', 'new delhi', 'gurgaon', 'gurugram', 'noida'], areas: ['Hauz Khas', 'Saket', 'Connaught Place', 'Gurugram', 'Noida']),
    CityOption(city: 'Hyderabad', country: 'India', aliases: ['hyd', 'secunderabad'], areas: ['Jubilee Hills', 'Gachibowli', 'HITEC City', 'Banjara Hills']),
    CityOption(city: 'Ahmedabad', country: 'India', aliases: ['amdavad', 'gandhinagar'], areas: ['Navrangpura', 'Prahlad Nagar', 'Bodakdev', 'SG Highway']),
    CityOption(city: 'Chennai', country: 'India', aliases: ['madras'], areas: ['Adyar', 'Anna Nagar', 'Besant Nagar', 'OMR']),
    CityOption(city: 'Kolkata', country: 'India', aliases: ['calcutta'], areas: ['Salt Lake', 'Ballygunge', 'New Town']),
    CityOption(city: 'Chandigarh', country: 'India', aliases: ['mohali', 'panchkula'], areas: ['Sector 17', 'Sector 35']),
    CityOption(city: 'Jaipur', country: 'India', areas: ['C-Scheme', 'Malviya Nagar']),
    CityOption(city: 'Kochi', country: 'India', aliases: ['cochin', 'ernakulam'], areas: ['Panampilly Nagar', 'Fort Kochi']),
    CityOption(city: 'Goa', country: 'India', aliases: ['panaji', 'panjim'], areas: ['Panjim', 'Assagao', 'Anjuna']),
    CityOption(city: 'Surat', country: 'India', areas: ['Vesu', 'Adajan']),
    CityOption(city: 'Vadodara', country: 'India', aliases: ['baroda'], areas: ['Alkapuri', 'Gotri']),
    CityOption(city: 'New York', country: 'USA', aliases: ['nyc', 'manhattan', 'brooklyn', 'jersey city'], areas: ['Manhattan', 'Brooklyn', 'Williamsburg', 'Jersey City']),
    CityOption(city: 'San Francisco', country: 'USA', aliases: ['sf', 'bay area', 'san jose', 'palo alto', 'oakland', 'berkeley'], areas: ['Marina', 'Mission', 'SoMa', 'Palo Alto', 'San Jose']),
    CityOption(city: 'Seattle', country: 'USA', aliases: ['bellevue', 'redmond'], areas: ['Capitol Hill', 'Ballard', 'Bellevue']),
    CityOption(city: 'Los Angeles', country: 'USA', aliases: ['la', 'santa monica', 'irvine'], areas: ['Santa Monica', 'Venice', 'Culver City']),
    CityOption(city: 'Austin', country: 'USA', aliases: ['atx'], areas: ['Zilker', 'East Austin', 'Downtown']),
    CityOption(city: 'Chicago', country: 'USA', areas: ['Lincoln Park', 'West Loop']),
    CityOption(city: 'Boston', country: 'USA', aliases: ['cambridge'], areas: ['Back Bay', 'Cambridge', 'Somerville']),
    CityOption(city: 'Toronto', country: 'Canada', aliases: ['gta', 'mississauga', 'brampton', 'markham'], areas: ['Downtown', 'High Park', 'Liberty Village', 'Mississauga']),
    CityOption(city: 'Vancouver', country: 'Canada', aliases: ['burnaby', 'surrey', 'richmond'], areas: ['Kitsilano', 'Mount Pleasant', 'Yaletown']),
    CityOption(city: 'Waterloo', country: 'Canada', aliases: ['kitchener', 'kw'], areas: ['Uptown Waterloo', 'Kitchener']),
    CityOption(city: 'Montreal', country: 'Canada', aliases: ['mtl'], areas: ['Plateau', 'Mile End']),
    CityOption(city: 'London', country: 'UK', areas: ['Shoreditch', 'Clapham', 'Islington', 'Camden']),
    CityOption(city: 'Dublin', country: 'Ireland', areas: ['Grand Canal', 'Ranelagh']),
    CityOption(city: 'Berlin', country: 'Germany', areas: ['Kreuzberg', 'Mitte']),
    CityOption(city: 'Amsterdam', country: 'Netherlands', areas: ['De Pijp', 'Jordaan']),
    CityOption(city: 'Dubai', country: 'UAE', areas: ['Dubai Marina', 'JLT', 'Downtown']),
    CityOption(city: 'Singapore', country: 'Singapore', aliases: ['sg'], areas: ['Tiong Bahru', 'East Coast', 'Marina Bay']),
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
  static const int maxCustomHobbyLength = 28;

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

  /// Canonical Title-Case + 28-char cap matching backend `normalize_hobby_tag`.
  String normalizeHobby(String raw) {
    final collapsed = raw
        .replaceAll('_', ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (collapsed.isEmpty) return '';
    final lower = collapsed.toLowerCase();
    for (final cat in categories) {
      for (final item in cat.items) {
        if (item.name.toLowerCase() == lower) return item.name;
      }
    }
    final runes = collapsed.runes.toList();
    final capped = runes.length > maxCustomHobbyLength
        ? String.fromCharCodes(runes.take(maxCustomHobbyLength)).trim()
        : collapsed;
    if (capped.isEmpty) return '';
    return capped.split(' ').map((w) {
      if (w.isEmpty) return w;
      final wRunes = w.runes.toList();
      if ((w == w.toUpperCase() && wRunes.length <= 4) ||
          w.contains(RegExp(r'\d'))) {
        return w;
      }
      final firstChar = String.fromCharCode(wRunes.first).toUpperCase();
      final restChars =
          String.fromCharCodes(wRunes.skip(1)).toLowerCase();
      return '$firstChar$restChars';
    }).join(' ');
  }
}

/// Structured timestamp & recurrence formatter so no schedule ever rots on literal "Today · 6:30 PM".
class StructuredScheduleHelper {
  static String formatRelative({
    String? startsAtIso,
    String fallbackText = '',
    String recurrenceRule = '',
    String venueName = '',
    bool includeVenue = true,
  }) {
    final nowLocal = DateTime.now();
    final rec = recurrenceRule.trim();
    final ven = venueName.trim();
    String base = '';

    if (startsAtIso != null && startsAtIso.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(startsAtIso.trim())?.toLocal();
      if (parsed != null) {
        final timeStr = DateFormat('h:mm a').format(parsed);
        final todayDate = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
        final targetDate = DateTime(parsed.year, parsed.month, parsed.day);
        final dayDelta = targetDate.difference(todayDate).inDays;

        if (parsed.isBefore(nowLocal.subtract(const Duration(hours: 2)))) {
          if (rec.isNotEmpty) {
            base = rec.contains(timeStr) ? rec : '$rec · $timeStr';
          } else {
            base = 'Ended · ${DateFormat('MMM d').format(parsed)}, $timeStr';
          }
        } else if (dayDelta == 0) {
          final prefix = parsed.hour >= 16 ? 'Tonight' : 'Today';
          base = '$prefix · $timeStr';
        } else if (dayDelta == 1) {
          base = 'Tomorrow · $timeStr';
        } else if (dayDelta > 1 && dayDelta <= 6) {
          base = '${DateFormat('EEE').format(parsed)} · $timeStr';
        } else {
          base = '${DateFormat('EEE, MMM d').format(parsed)} · $timeStr';
        }
      }
    }

    if (base.isEmpty) {
      if (rec.isNotEmpty) {
        base = rec;
      } else {
        base = fallbackText.trim();
      }
    }

    if (includeVenue &&
        ven.isNotEmpty &&
        !base.toLowerCase().contains(ven.toLowerCase())) {
      return base.isEmpty ? '@ $ven' : '$base @ $ven';
    }
    return base;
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

  // Anti-flake Show-Up reliability & Free Tonight spontaneous flare
  final int verifiedMeetupsCount;
  final int showUpCount;
  final String reliabilityLabel;
  final bool isFreeTonight;
  final String freeTonightText;
  final String freeTonightUntil;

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
    this.avatarColor = '#F2542D',
    this.onboardingCompleted = false,
    this.isDemo = false,
    this.isGuest = false,
    this.verifiedMeetupsCount = 0,
    this.showUpCount = 0,
    this.reliabilityLabel = 'New to AfterPhive',
    this.isFreeTonight = false,
    this.freeTonightText = '',
    this.freeTonightUntil = '',
    this.sharedHobbies = const [],
    this.matchScore = 75,
    this.matchReason = '',
    this.distanceLabel = '',
    this.likedYou = false,
    this.incomingSparkNote = '',
  });

  String? get primaryPhoto => photos.isNotEmpty ? photos.first : null;

  /// Formats `"Bengaluru · Malleswaram"` cleanly as `"Malleswaram, Bengaluru"` so neighborhoods never clip!
  String get cleanLocationLabel {
    final raw = city.trim();
    if (raw.contains('·')) {
      final parts = raw.split('·').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
      if (parts.length >= 2) {
        return '${parts[1]}, ${parts[0]}';
      }
    }
    return raw.isEmpty ? 'Nearby' : raw;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final meetups = (json['verified_meetups_count'] is num)
        ? (json['verified_meetups_count'] as num).toInt()
        : 0;
    final showUps = (json['show_up_count'] is num)
        ? (json['show_up_count'] as num).toInt()
        : 0;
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
      avatarColor: (json['avatar_color'] ?? '#F2542D').toString(),
      onboardingCompleted: json['onboarding_completed'] == true,
      isDemo: json['is_demo'] == true,
      isGuest: json['is_guest'] == true,
      verifiedMeetupsCount: meetups,
      showUpCount: showUps,
      reliabilityLabel: (json['reliability_label'] ??
              (meetups > 0 ? '$meetups Meetups · 100% Show-Up' : 'New to AfterPhive'))
          .toString(),
      isFreeTonight: json['is_free_tonight'] == true,
      freeTonightText: (json['free_tonight_text'] ?? '').toString(),
      freeTonightUntil: (json['free_tonight_until'] ?? '').toString(),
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
        'verified_meetups_count': verifiedMeetupsCount,
        'show_up_count': showUpCount,
        'reliability_label': reliabilityLabel,
        'is_free_tonight': isFreeTonight,
        'free_tonight_text': freeTonightText,
        'free_tonight_until': freeTonightUntil,
        'shared_hobbies': sharedHobbies,
        'match_score': matchScore,
        'match_reason': matchReason,
        'distance_label': distanceLabel,
        'liked_you': likedYou,
        'incoming_spark_note': incomingSparkNote,
      };
}

class TonightBeacon {
  final String shortCode;
  final String shareUrl;
  final String conversationId;
  final String messageId;
  final String groupTitle;
  final String hobby;
  final String emoji;
  final String title;
  final String whenText;
  final String startsAt;
  final int minutesUntilStart;
  final String venueName;
  final String skillTag;
  final String city;
  final String distanceLabel;
  final int rsvpCount;
  final int maxSpots;
  final int spotsLeft;
  final bool isRsvped;
  final String organizerName;

  const TonightBeacon({
    required this.shortCode,
    required this.shareUrl,
    required this.conversationId,
    required this.messageId,
    required this.groupTitle,
    required this.hobby,
    required this.emoji,
    required this.title,
    required this.whenText,
    this.startsAt = '',
    this.minutesUntilStart = 60,
    required this.venueName,
    this.skillTag = '',
    required this.city,
    this.distanceLabel = '',
    required this.rsvpCount,
    required this.maxSpots,
    required this.spotsLeft,
    this.isRsvped = false,
    this.organizerName = 'Organizer',
  });

  String get liveWhenText => StructuredScheduleHelper.formatRelative(
        startsAtIso: startsAt,
        fallbackText: whenText,
        includeVenue: false,
      );

  factory TonightBeacon.fromJson(Map<String, dynamic> json) {
    return TonightBeacon(
      shortCode: (json['short_code'] ?? '').toString(),
      shareUrl: (json['share_url'] ?? '').toString(),
      conversationId: (json['conversation_id'] ?? '').toString(),
      messageId: (json['message_id'] ?? '').toString(),
      groupTitle: (json['group_title'] ?? 'Squad').toString(),
      hobby: (json['hobby'] ?? 'Sport').toString(),
      emoji: (json['emoji'] ?? '⚡').toString(),
      title: (json['title'] ?? 'Evening Session').toString(),
      whenText: (json['when_text'] ?? 'Tonight').toString(),
      startsAt: (json['starts_at'] ?? '').toString(),
      minutesUntilStart: (json['minutes_until_start'] is num)
          ? (json['minutes_until_start'] as num).toInt()
          : 60,
      venueName: (json['venue_name'] ?? 'Local Court').toString(),
      skillTag: (json['skill_tag'] ?? '').toString(),
      city: (json['city'] ?? 'Nearby').toString(),
      distanceLabel: (json['distance_label'] ?? '').toString(),
      rsvpCount: (json['rsvp_count'] is num)
          ? (json['rsvp_count'] as num).toInt()
          : 1,
      maxSpots: (json['max_spots'] is num)
          ? (json['max_spots'] as num).toInt()
          : 4,
      spotsLeft: (json['spots_left'] is num)
          ? (json['spots_left'] as num).toInt()
          : 1,
      isRsvped: json['is_rsvped'] == true,
      organizerName: (json['organizer_name'] ?? 'Organizer').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'short_code': shortCode,
        'share_url': shareUrl,
        'conversation_id': conversationId,
        'message_id': messageId,
        'group_title': groupTitle,
        'hobby': hobby,
        'emoji': emoji,
        'title': title,
        'when_text': whenText,
        'starts_at': startsAt,
        'minutes_until_start': minutesUntilStart,
        'venue_name': venueName,
        'skill_tag': skillTag,
        'city': city,
        'distance_label': distanceLabel,
        'rsvp_count': rsvpCount,
        'max_spots': maxSpots,
        'spots_left': spotsLeft,
        'is_rsvped': isRsvped,
        'organizer_name': organizerName,
      };
}

class TonightFeedResult {
  final List<TonightBeacon> beacons;
  final List<UserProfile> freePlayers;

  const TonightFeedResult({
    this.beacons = const [],
    this.freePlayers = const [],
  });

  factory TonightFeedResult.fromJson(Map<String, dynamic> json) {
    return TonightFeedResult(
      beacons: (json['beacons'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(TonightBeacon.fromJson)
          .toList(),
      freePlayers: (json['free_players'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList(),
    );
  }
}

class GroupInviteItem {
  final String id;
  final String groupId;
  final String groupTitle;
  final String hobby;
  final String emoji;
  final String city;
  final String inviterId;
  final String inviterName;
  final int memberCount;
  final int maxMembers;

  const GroupInviteItem({
    required this.id,
    required this.groupId,
    required this.groupTitle,
    required this.hobby,
    required this.emoji,
    required this.city,
    required this.inviterId,
    required this.inviterName,
    this.memberCount = 1,
    this.maxMembers = 20,
  });

  factory GroupInviteItem.fromJson(Map<String, dynamic> json) {
    return GroupInviteItem(
      id: (json['id'] ?? '').toString(),
      groupId: (json['group_id'] ?? '').toString(),
      groupTitle: (json['group_title'] ?? 'Squad').toString(),
      hobby: (json['hobby'] ?? 'Sport').toString(),
      emoji: (json['emoji'] ?? '⚡').toString(),
      city: (json['city'] ?? 'Nearby').toString(),
      inviterId: (json['inviter_id'] ?? '').toString(),
      inviterName: (json['inviter_name'] ?? 'A buddy').toString(),
      memberCount: (json['member_count'] is num)
          ? (json['member_count'] as num).toInt()
          : 1,
      maxMembers: (json['max_members'] is num)
          ? (json['max_members'] as num).toInt()
          : 20,
    );
  }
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
  final bool queuedOffline;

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
    this.queuedOffline = false,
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

  Map<String, dynamic> toJson() => {
        'match_id': matchId,
        'conversation_id': conversationId,
        'has_messages': hasMessages,
        'shared_hobbies': sharedHobbies,
        'match_score': matchScore,
        'partner': partner.toJson(),
      };
}

class ConversationItem {
  final String id;
  final String type; // 'direct' or 'group'
  final bool isPublic;
  final bool hasMessages;
  final int unreadCount;
  final String title;
  final String hobby;
  final List<String> sharedHobbies;
  final String emoji;
  final String city;
  final String distanceLabel;
  final String notificationMode;
  final String description;
  final String nextSessionText;
  final String scheduleLabel;
  final String startsAt;
  final String recurrenceRule;
  final String venueName;
  final int maxMembers;
  final int memberCount;
  final List<String> memberIds;
  final List<String> pendingInvitedIds;
  final bool isMember;
  final bool matchesMyHobby;
  final String creatorId;
  final UserProfile? partner;
  final List<UserProfile> membersPreview;
  final String lastMessageText;
  final String lastMessageAt;

  const ConversationItem({
    required this.id,
    required this.type,
    required this.isPublic,
    this.hasMessages = true,
    this.unreadCount = 0,
    required this.title,
    required this.hobby,
    required this.sharedHobbies,
    required this.emoji,
    required this.city,
    this.distanceLabel = '',
    this.notificationMode = 'plans_only',
    required this.description,
    required this.nextSessionText,
    this.scheduleLabel = '',
    this.startsAt = '',
    this.recurrenceRule = '',
    this.venueName = '',
    required this.maxMembers,
    required this.memberCount,
    required this.memberIds,
    this.pendingInvitedIds = const [],
    required this.isMember,
    required this.matchesMyHobby,
    this.creatorId = '',
    this.partner,
    this.membersPreview = const [],
    required this.lastMessageText,
    required this.lastMessageAt,
  });

  bool get isGroup => type == 'group';

  String get liveScheduleLabel => StructuredScheduleHelper.formatRelative(
        startsAtIso: startsAt,
        fallbackText: scheduleLabel.isNotEmpty ? scheduleLabel : nextSessionText,
        recurrenceRule: recurrenceRule,
        venueName: '',
        includeVenue: false,
      );

  ConversationItem copyWith({int? unreadCount, bool? hasMessages}) {
    return ConversationItem(
      id: id,
      type: type,
      isPublic: isPublic,
      hasMessages: hasMessages ?? this.hasMessages,
      unreadCount: unreadCount ?? this.unreadCount,
      title: title,
      hobby: hobby,
      sharedHobbies: sharedHobbies,
      emoji: emoji,
      city: city,
      distanceLabel: distanceLabel,
      notificationMode: notificationMode,
      description: description,
      nextSessionText: nextSessionText,
      scheduleLabel: scheduleLabel,
      startsAt: startsAt,
      recurrenceRule: recurrenceRule,
      venueName: venueName,
      maxMembers: maxMembers,
      memberCount: memberCount,
      memberIds: memberIds,
      pendingInvitedIds: pendingInvitedIds,
      isMember: isMember,
      matchesMyHobby: matchesMyHobby,
      creatorId: creatorId,
      partner: partner,
      membersPreview: membersPreview,
      lastMessageText: lastMessageText,
      lastMessageAt: lastMessageAt,
    );
  }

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
      unreadCount: (json['unread_count'] is num)
          ? (json['unread_count'] as num).toInt()
          : 0,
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
      scheduleLabel: (json['schedule_label'] ?? '').toString(),
      startsAt: (json['starts_at'] ?? '').toString(),
      recurrenceRule: (json['recurrence_rule'] ?? '').toString(),
      venueName: (json['venue_name'] ?? '').toString(),
      maxMembers: (json['max_members'] is num)
          ? (json['max_members'] as num).toInt()
          : 20,
      memberCount: (json['member_count'] is num)
          ? (json['member_count'] as num).toInt()
          : 1,
      memberIds: (json['member_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      pendingInvitedIds: (json['pending_invited_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      isMember: json['is_member'] == true,
      matchesMyHobby: json['matches_my_hobby'] == true,
      creatorId: (json['creator_id'] ?? '').toString(),
      partner: json['partner'] is Map<String, dynamic>
          ? UserProfile.fromJson(json['partner'] as Map<String, dynamic>)
          : null,
      membersPreview: (json['members_preview'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList(),
      lastMessageText: lastMsg,
      lastMessageAt: (json['last_message_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'is_public': isPublic,
        'has_messages': hasMessages,
        'unread_count': unreadCount,
        'title': title,
        'hobby': hobby,
        'shared_hobbies': sharedHobbies,
        'emoji': emoji,
        'city': city,
        'distance_label': distanceLabel,
        'notification_mode': notificationMode,
        'description': description,
        'next_session_text': nextSessionText,
        'schedule_label': scheduleLabel,
        'starts_at': startsAt,
        'recurrence_rule': recurrenceRule,
        'venue_name': venueName,
        'max_members': maxMembers,
        'member_count': memberCount,
        'member_ids': memberIds,
        'pending_invited_ids': pendingInvitedIds,
        'is_member': isMember,
        'matches_my_hobby': matchesMyHobby,
        'creator_id': creatorId,
        if (partner != null) 'partner': partner!.toJson(),
        'members_preview': membersPreview.map((u) => u.toJson()).toList(),
        'last_message_text': lastMessageText,
        'last_message_at': lastMessageAt,
      };
}

class MeetupPlan {
  final String shortCode;
  final String shareUrl;
  final String hobby;
  final String emoji;
  final String title;
  final String whenText;
  final String startsAt;
  final String locationText;
  final String skillTag;
  final int? maxSpots;
  final List<String> rsvpUserIds;
  final List<String> waitlistUserIds;
  final List<String> vouchedUserIds;
  final List<String> vouchedByUserIds;
  final bool isVouchReady;

  const MeetupPlan({
    this.shortCode = '',
    this.shareUrl = '',
    required this.hobby,
    required this.emoji,
    required this.title,
    required this.whenText,
    this.startsAt = '',
    required this.locationText,
    this.skillTag = '',
    this.maxSpots,
    required this.rsvpUserIds,
    this.waitlistUserIds = const [],
    this.vouchedUserIds = const [],
    this.vouchedByUserIds = const [],
    this.isVouchReady = false,
  });

  bool get isFull =>
      maxSpots != null && maxSpots! >= 2 && rsvpUserIds.length >= maxSpots!;

  String get liveWhenText => StructuredScheduleHelper.formatRelative(
        startsAtIso: startsAt,
        fallbackText: whenText,
        includeVenue: false,
      );

  factory MeetupPlan.fromJson(Map<String, dynamic> json) {
    final startsIso = (json['starts_at'] ?? '').toString();
    bool vouchReady = json['is_vouch_ready'] == true;
    if (!vouchReady && startsIso.isNotEmpty) {
      final dt = DateTime.tryParse(startsIso);
      if (dt != null &&
          DateTime.now().isAfter(dt.toLocal().add(const Duration(minutes: 30)))) {
        vouchReady = true;
      }
    }
    return MeetupPlan(
      shortCode: (json['short_code'] ?? '').toString(),
      shareUrl: (json['share_url'] ?? '').toString(),
      hobby: (json['hobby'] ?? 'Hangout').toString(),
      emoji: (json['emoji'] ?? '📅').toString(),
      title: (json['title'] ?? 'After-5 Session').toString(),
      whenText: (json['when_text'] ?? 'Tonight · 6:30 PM').toString(),
      startsAt: startsIso,
      locationText: (json['location_text'] ?? 'TBD').toString(),
      skillTag: (json['skill_tag'] ?? '').toString(),
      maxSpots: (json['max_spots'] is num && (json['max_spots'] as num) >= 2)
          ? (json['max_spots'] as num).toInt()
          : null,
      rsvpUserIds: (json['rsvp_user_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      waitlistUserIds: (json['waitlist_user_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      vouchedUserIds: (json['vouched_user_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      vouchedByUserIds: (json['vouched_by_user_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      isVouchReady: vouchReady,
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
  final String? clientMessageId;
  final bool isPendingSync;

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
    this.clientMessageId,
    this.isPendingSync = false,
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
      clientMessageId: json['client_message_id']?.toString(),
    );
  }
}
