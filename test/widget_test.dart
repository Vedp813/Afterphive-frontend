import 'dart:convert';
import 'package:afterphive/component/hobby_swipe_card.dart';
import 'package:afterphive/main.dart';
import 'package:afterphive/models/models.dart';
import 'package:afterphive/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Cold start renders AuthScreen immediately without blocking & survives 1.55x font scale',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.55;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(const AfterPhiveApp());
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Continue as Guest'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Scroll to Sign In at 1.55x font scale and verify Forgot password? appears cleanly
    await tester.ensureVisible(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot password?'), findsOneWidget);
  });

  testWidgets(
      'Cached session renders MainShell & 1.55x Squads cards immediately with zero overflow',
      (WidgetTester tester) async {
    final cachedUser = const UserProfile(
      id: 'u_local_1',
      email: 'ved@afterphive.app',
      name: 'Ved Patel',
      bio: 'Evening badminton doubles & 5K walks!',
      city: 'Bengaluru · Indiranagar',
      hobbies: ['Badminton', 'Evening Walk'],
      onboardingCompleted: true,
      verifiedMeetupsCount: 8,
      showUpCount: 8,
      reliabilityLabel: '8 Meetups · 100% Show-Up',
    );
    final cachedGroup = const ConversationItem(
      id: 'grp_1',
      type: 'group',
      isPublic: true,
      title: 'After-5 Badminton Doubles Squad',
      hobby: 'Badminton',
      sharedHobbies: ['Badminton'],
      emoji: '🏸',
      city: 'Bengaluru · Indiranagar',
      description: 'Intermediate doubles every evening!',
      nextSessionText: 'Tonight · 6:30 PM @ Smash Arena',
      scheduleLabel: 'Tonight · 6:30 PM',
      venueName: 'Smash Arena Court 2',
      maxMembers: 16,
      memberCount: 6,
      memberIds: ['demo_1'],
      isMember: false,
      matchesMyHobby: true,
      lastMessageText: 'Court booked!',
      lastMessageAt: '',
    );

    SharedPreferences.setMockInitialValues({
      'afterphive_access_token': 'cached_jwt_token',
      'afterphive_cached_user': jsonEncode(cachedUser.toJson()),
      'afterphive_cached_groups_v2': jsonEncode([cachedGroup.toJson()]),
    });

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.55;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(const AfterPhiveApp());
    // Pump 1 frame (< 50ms local hydration — before any network timeout!)
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.text('Squads'), findsWidgets);
    await tester.tap(find.text('Squads').last);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('After-5 Badminton Doubles Squad'), findsOneWidget);
    expect(find.text('6 / 16 spots'), findsOneWidget);
    expect(find.text('Join Group'), findsOneWidget);
  });

  testWidgets(
      'HobbySwipeCard 2-pane 2400x1080 Landscape renders full Bio, Show-Up badge & Hobbies',
      (WidgetTester tester) async {
    const profile = UserProfile(
      id: 'demo_aarav',
      name: 'Aarav Mehta',
      city: 'Bengaluru · Malleswaram',
      distanceLabel: 'In your city',
      bio: 'Free after 6 PM most weekdays for fast badminton rallies!',
      hobbies: ['Badminton', 'Pickleball'],
      sharedHobbies: ['Badminton'],
      verifiedMeetupsCount: 12,
      showUpCount: 12,
      reliabilityLabel: '12 Meetups · 100% Show-Up',
      isFreeTonight: true,
      freeTonightText: 'Down for Badminton tonight in Malleswaram',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.consumerDarkTheme,
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 360,
            child: HobbySwipeCard(
              profile: profile,
              catalog: HobbyCatalog.fallback,
              isFrontCard: true,
              onLike: () {},
              onPass: () {},
              onSparkTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Malleswaram, Bengaluru'), findsOneWidget);
    expect(find.text('12 Meetups · 100% Show-Up'), findsOneWidget);
    expect(
      find.text('Free after 6 PM most weekdays for fast badminton rallies!'),
      findsOneWidget,
    );
    expect(
      find.text('Down for Badminton tonight in Malleswaram'),
      findsOneWidget,
    );
  });
}
