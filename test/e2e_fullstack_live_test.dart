import 'dart:io';
import 'dart:math' as math;

import 'package:afterphive/main.dart';
import 'package:afterphive/models/models.dart';
import 'package:afterphive/provider/app_provider.dart';
import 'package:afterphive/screens/auth_screen.dart';
import 'package:afterphive/screens/chat_room_screen.dart';
import 'package:afterphive/screens/groups_screen.dart';
import 'package:afterphive/screens/main_shell.dart';
import 'package:afterphive/screens/profile_screen.dart';
import 'package:afterphive/service/api_service.dart';
import 'package:afterphive/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kLiveApiUrl = String.fromEnvironment('LIVE_E2E_API_URL');

double _srgbChannelLuminance(double c) {
  return c <= 0.03928
      ? c / 12.92
      : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final r = _srgbChannelLuminance(color.r);
  final g = _srgbChannelLuminance(color.g);
  final b = _srgbChannelLuminance(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double wcagContrastRatio(Color fg, Color bg) {
  // Composite semi-transparent backgrounds over canvas if needed
  final l1 = _relativeLuminance(fg);
  final l2 = _relativeLuminance(bg);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Color _compositeOver(Color fg, Color bg) {
  final a = fg.a;
  if (a >= 0.999) return fg;
  return Color.from(
    alpha: 1.0,
    red: fg.r * a + bg.r * (1.0 - a),
    green: fg.g * a + bg.g * (1.0 - a),
    blue: fg.b * a + bg.b * (1.0 - a),
  );
}

Future<void> pumpRealAsync(
  WidgetTester tester, [
  int rounds = 6,
  Duration step = const Duration(milliseconds: 90),
]) async {
  for (int i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(step));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  test(
      'WCAG 2.1 AA (>= 4.5:1) contrast audit across every Light & True Dark Mode palette pair',
      () {
    for (final entry in {
      'Light': AppPalette.light,
      'Dark': AppPalette.dark,
    }.entries) {
      final mode = entry.key;
      final p = entry.value;

      final pairs = <(String, Color, Color)>[
        ('$mode textPrimary on canvas', p.textPrimary, p.canvas),
        ('$mode textPrimary on card', p.textPrimary, p.card),
        ('$mode textPrimary on subtle', p.textPrimary, p.subtle),
        ('$mode textSecondary on canvas', p.textSecondary, p.canvas),
        ('$mode textSecondary on card', p.textSecondary, p.card),
        ('$mode textSecondary on subtle', p.textSecondary, p.subtle),
        ('$mode textTertiary on canvas', p.textTertiary, p.canvas),
        ('$mode textTertiary on card', p.textTertiary, p.card),
        (
          '$mode brandOnSurface on brandSoft/card',
          p.brandOnSurface,
          _compositeOver(p.brandSoft, p.card),
        ),
        (
          '$mode emeraldOnSurface on emeraldSoft/card',
          p.emeraldOnSurface,
          _compositeOver(p.emeraldSoft, p.card),
        ),
        (
          '$mode liveOnSurface on liveSoft/card',
          p.liveOnSurface,
          _compositeOver(p.liveSoft, p.card),
        ),
        (
          '$mode indigoOnSurface on indigoSoft/card',
          p.indigoOnSurface,
          _compositeOver(p.indigoSoft, p.card),
        ),
        (
          '$mode dangerOnSurface on dangerSoft/card',
          p.dangerOnSurface,
          _compositeOver(p.dangerSoft, p.card),
        ),
        ('$mode dangerOnSurface on card', p.dangerOnSurface, p.card),
      ];

      for (final (label, fg, bg) in pairs) {
        final ratio = wcagContrastRatio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$label failed WCAG AA 4.5:1 (got ${ratio.toStringAsFixed(2)}:1)',
        );
      }
    }

    // Solid white-on-brand buttons, badges, outgoing bubbles & all 7 monogram avatar gradients
    final solidWhitePairs = <(String, Color)>[
      ('White on AppColors.brand', AppColors.brand),
      ('White on AppColors.matchGreen', AppColors.matchGreen),
      ('White on AppColors.livePulse', AppColors.livePulse),
      ('White on AppColors.indigo', AppColors.indigo),
      ('White on AppColors.danger', AppColors.danger),
      for (int i = 0; i < AppColors.avatarGradients.length; i++) ...[
        ('White on avatarGradient[$i][0]', AppColors.avatarGradients[i][0]),
        ('White on avatarGradient[$i][1]', AppColors.avatarGradients[i][1]),
      ],
    ];
    for (final (label, bg) in solidWhitePairs) {
      final ratio = wcagContrastRatio(Colors.white, bg);
      expect(
        ratio,
        greaterThanOrEqualTo(4.5),
        reason: '$label failed WCAG AA 4.5:1 (got ${ratio.toStringAsFixed(2)}:1)',
      );
    }

    // ApiException universal URL sanitizer check
    final sanitized = ApiException(
      'Firebase Auth error: https://identitytoolkit.googleapis.com / https://afterphive-backend.onrender.com/api/v1',
    );
    expect(sanitized.toString(), isNot(contains('http')));
    expect(sanitized.toString(), isNot(contains('onrender.com')));
  });

  group(
    'Live Full-Stack End-to-End UI + FastAPI Verification',
    skip: kLiveApiUrl.isEmpty
        ? 'Set --dart-define=LIVE_E2E_API_URL=http://127.0.0.1:8015/api/v1 to run live full-stack E2E'
        : false,
    () {
      late HttpOverrides? savedOverrides;

      setUp(() {
        savedOverrides = HttpOverrides.current;
        HttpOverrides.global = null;
      });

      tearDown(() {
        HttpOverrides.global = savedOverrides;
      });

      testWidgets(
          'End-to-end Guest -> Onboarding -> City Alias -> Upgrade -> Flare -> Beacon RSVP -> Mutual Match -> Squad Invite -> Plan/GamePass/Waitlist/Vouch -> UGC Block/Report -> Dark Mode -> Delete Account',
          (tester) async {
        tester.view.devicePixelRatio = 3.0;
        tester.view.physicalSize = const Size(1080, 2400);
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({
          'afterphive_custom_api_url': kLiveApiUrl,
          'afterphive_notif_primer_done_v2': true,
        });

        await tester.pumpWidget(const AfterPhiveApp());
        await pumpRealAsync(tester, 4);

        // 1. Cold boot renders AuthScreen immediately; point ApiService directly at live local backend
        expect(find.byType(AuthScreen), findsOneWidget);
        Provider.of<AppProvider>(
          tester.element(find.byType(AuthScreen)),
          listen: false,
        ).api.setBaseUrl(kLiveApiUrl);
        expect(find.text('Continue as Guest'), findsOneWidget);

        // 2. Continue as Guest -> Onboarding Step 1
        final guestBtn = find.text('Continue as Guest');
        await tester.ensureVisible(guestBtn);
        await tester.pumpAndSettle();
        await tester.tap(guestBtn);
        await pumpRealAsync(tester, 8);

        expect(find.text('Step 1 of 2 · Interests'), findsOneWidget);

        // Pick Badminton & Pickleball + add a custom hobby
        await tester.tap(find.text('Badminton').first);
        await tester.pump();
        await tester.tap(find.text('Pickleball').first);
        await tester.pump();

        final customField = find.byType(TextField).first;
        await tester.enterText(customField, 'pickleball doubles');
        await tester.pump();
        await tester.tap(find.text('Add'));
        await tester.pump();
        // Verify Title-Case normalization on chip
        expect(find.text('Pickleball Doubles'), findsOneWidget);

        await tester.tap(find.text('Continue'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.textContaining('Step 2 of 2 · Matching in'),
          findsOneWidget,
        );

        // Test PopScope on Step 2 -> returns to Step 1 without exiting
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Step 1 of 2 · Interests'), findsOneWidget);

        await tester.tap(find.text('Continue'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Start Exploring'));
        await pumpRealAsync(tester, 8);

        // 3. Landed on MainShell as Guest
        expect(find.byType(MainShell), findsOneWidget);
        final shellCtx = tester.element(find.byType(MainShell));
        final provider = Provider.of<AppProvider>(shellCtx, listen: false);
        expect(provider.isGuest, isTrue);

        // 4. Attempting to Like as Guest opens GuestUpgradeSheet -> Upgrade via Email + City alias "blr"
        final likeButtons = find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '').startsWith('Invite '),
        );
        expect(likeButtons, findsOneWidget);
        await tester.tap(likeButtons);
        await tester.pumpAndSettle();

        expect(find.text('Continue with Email'), findsOneWidget);
        await tester.tap(find.text('Continue with Email'));
        await tester.pumpAndSettle();

        // Open CityPickerSheet from GuestUpgradeSheet or fill upgrade form
        final ts = DateTime.now().millisecondsSinceEpoch;
        final myEmail = 'ved.e2e.$ts@afterphive.app';
        final upgradeFields = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        );
        await tester.enterText(upgradeFields.at(0), 'Ved E2E Player');
        await tester.enterText(upgradeFields.at(1), myEmail);
        await tester.enterText(upgradeFields.at(2), 'PlayAfter5!');
        await tester.pump();

        final saveUpgradeBtn = find.text('Save Account & Continue');
        await tester.ensureVisible(saveUpgradeBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveUpgradeBtn);
        await pumpRealAsync(tester, 8);

        expect(provider.isGuest, isFalse);
        expect(provider.currentUser!.email, equals(myEmail));
        expect(
          provider.currentUser!.hobbies,
          containsAll(['Badminton', 'Pickleball', 'Pickleball Doubles']),
        );

        // 5. Switch to Profile tab -> test CityPickerSheet alias "blr" -> "Bengaluru" & toggle Free Tonight Flare + True Dark Mode
        await tester.tap(find.text('Profile').last);
        await tester.pump(const Duration(milliseconds: 250));

        final flareSwitch = find.byType(Switch);
        expect(flareSwitch, findsOneWidget);
        await tester.tap(flareSwitch);
        await pumpRealAsync(tester, 5);
        expect(provider.currentUser!.isFreeTonight, isTrue);

        // Open Match Location CityPickerSheet and search alias "blr"
        final profileScroll = find
            .descendant(
              of: find.byType(ProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        final locCard = find.textContaining('Match Location ·');
        await tester.scrollUntilVisible(
          locCard,
          220,
          scrollable: profileScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(locCard);
        await pumpRealAsync(tester, 4);
        await tester.pumpAndSettle();

        expect(find.text('Choose Match Location'), findsOneWidget);
        final citySearch = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        );
        await tester.enterText(citySearch, 'blr');
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Use "Bengaluru"'), findsOneWidget);
        expect(find.text('Indiranagar'), findsOneWidget);
        await tester.tap(find.text('Indiranagar'));
        await pumpRealAsync(tester, 6);
        expect(provider.currentUser!.city, equals('Bengaluru · Indiranagar'));

        // Switch to True Dark Mode on ProfileScreen
        final darkTab = find.text('Dark');
        await tester.scrollUntilVisible(
          darkTab,
          220,
          scrollable: profileScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(darkTab);
        await tester.pump(const Duration(milliseconds: 250));
        expect(provider.themeMode, equals(ThemeMode.dark));

        // 6. Create 2 live buddy accounts via ApiService so we verify mutual match, Squad opt-in invites, 2-spot waitlist promotion, GG Show-Up vouch, and UGC block/report!
        final buddy1Api = ApiService(customBaseUrl: kLiveApiUrl);
        final buddy2Api = ApiService(customBaseUrl: kLiveApiUrl);
        late String buddy1Id;
        late String buddy2Id;

        await tester.runAsync(() async {
          final r1 = await buddy1Api.register(
            name: 'Rohan Court Partner',
            email: 'rohan.$ts@afterphive.app',
            password: 'Password123!',
            city: 'Bengaluru · Indiranagar',
          );
          buddy1Api.setTokens(
            accessToken: r1['access_token']?.toString(),
            refreshToken: r1['refresh_token']?.toString(),
          );
          buddy1Id = (r1['user'] as Map<String, dynamic>)['id'].toString();
          await buddy1Api.updateProfile({
            'hobbies': ['Badminton', 'Pickleball Doubles'],
            'bio': 'Intermediate doubles player at Smash Arena after 6 PM!',
            'onboarding_completed': true,
          });
          // Buddy 1 likes our user so swiping/matching triggers instant mutual match!
          await buddy1Api.sendSwipe(
            targetUserId: provider.currentUser!.id,
            action: 'spark',
            note: 'Down for doubles tonight at 6:30?',
          );

          final r2 = await buddy2Api.register(
            name: 'Meera Waitlist Tester',
            email: 'meera.$ts@afterphive.app',
            password: 'Password123!',
            city: 'Bengaluru · Indiranagar',
          );
          buddy2Api.setTokens(
            accessToken: r2['access_token']?.toString(),
            refreshToken: r2['refresh_token']?.toString(),
          );
          buddy2Id = (r2['user'] as Map<String, dynamic>)['id'].toString();
          await buddy2Api.updateProfile({
            'hobbies': ['Badminton'],
            'bio': 'Ready for 6:30 PM rallies!',
            'onboarding_completed': true,
          });

          await provider.refreshAllData();
        });
        await tester.pump(const Duration(milliseconds: 300));

        // 7. Return to Discover via Android Back (PopScope on Profile -> tab 0 Discover!)
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 300));
        expect(provider.likesYou.any((u) => u.id == buddy1Id), isTrue);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label ?? '').startsWith('Play Invites ('),
          ),
          findsOneWidget,
        );

        // Even if daily likes were 0, accepting a Liked-You invite is free — match with Buddy 1!
        SwipeResult? matchRes;
        await tester.runAsync(() async {
          final buddy1Profile =
              provider.likesYou.firstWhere((u) => u.id == buddy1Id);
          matchRes = await provider.swipeOnProfile(
            target: buddy1Profile,
            action: 'like',
          );
        });
        await tester.pump();
        await tester.pumpAndSettle();
        expect(matchRes?.matched, isTrue);

        // MatchCelebrationDialog pops up automatically! Tap 1-tap icebreaker -> opens ChatRoomScreen!
        expect(find.text("It's a Match"), findsOneWidget);
        final iceTile = find.text('Free tonight for a quick game or walk?');
        await tester.ensureVisible(iceTile);
        await tester.pumpAndSettle();
        await tester.tap(iceTile);
        await pumpRealAsync(tester, 8);

        expect(find.byType(ChatRoomScreen), findsOneWidget);
        expect(
          find.text('Free tonight for a quick game or walk?'),
          findsOneWidget,
        );

        // Pop back to MainShell
        Navigator.of(tester.element(find.byType(ChatRoomScreen))).pop();
        await pumpRealAsync(tester, 4);
        await tester.pumpAndSettle();

        // 8. Go to Squads -> Create a Public Squad with structured schedule & mutual-match opt-in invite to Buddy 1
        await tester.tap(find.text('Squads').last);
        await pumpRealAsync(tester, 4);
        await tester.pumpAndSettle();

        await tester.tap(find.text('New Group'));
        await tester.pumpAndSettle();

        expect(find.text('Create a Squad'), findsOneWidget);
        // Verify ONLY mutual match (Rohan Court Partner) appears, NOT unmatched Buddy 2!
        expect(find.text('Rohan Court Partner'), findsOneWidget);
        expect(find.text('Meera Waitlist Tester'), findsNothing);

        final squadTitle = 'Indiranagar $ts Squad';
        final squadFields = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        );
        await tester.enterText(
          squadFields.at(0),
          squadTitle,
        );
        await tester.enterText(squadFields.at(1), 'Smash Arena Court 2');
        await tester.pump();

        // Select mutual match Rohan for opt-in invite
        final rohanChip = find.widgetWithText(FilterChip, 'Rohan Court Partner');
        await tester.ensureVisible(rohanChip);
        await tester.pumpAndSettle();
        await tester.tap(rohanChip);
        await tester.pump();

        final createSquadBtn = find.text('Create Squad');
        await tester.ensureVisible(createSquadBtn);
        await tester.pumpAndSettle();
        await tester.tap(createSquadBtn);
        await pumpRealAsync(tester, 8);

        // Lands inside new Squad ChatRoomScreen!
        expect(find.byType(ChatRoomScreen), findsOneWidget);
        final squadId = provider.publicGroups
            .firstWhere((g) => g.title == squadTitle)
            .id;

        // Verify Buddy 1 received an opt-in invite (NOT forcibly added!) and accepts it; Buddy 2 joins publicly!
        await tester.runAsync(() async {
          final pending = await buddy1Api.fetchPendingGroupInvites();
          expect(pending.any((i) => i.groupId == squadId), isTrue);
          final inv = pending.firstWhere((i) => i.groupId == squadId);
          final joined =
              await buddy1Api.respondToGroupInvite(inv.id, accept: true);
          expect(joined?.id, equals(squadId));

          await buddy2Api.joinGroup(squadId);
        });

        // 9. Propose a 2-spot Meetup Plan in Squad ChatRoom -> test Game Pass, Waitlist Promotion, and GG Show-Up Vouch!
        late ChatMessage planMsg;
        late ChatMessage buddy1Msg;
        await tester.runAsync(() async {
          planMsg = await provider.api.sendPlanMessage(
            conversationId: squadId,
            hobby: 'Badminton',
            title: 'Tonight Doubles Showdown',
            whenText: 'Tonight · 6:30 PM',
            startsAt: DateTime.now()
                .subtract(const Duration(minutes: 45))
                .toUtc()
                .toIso8601String(),
            locationText: 'Smash Arena Court 2',
            maxSpots: 2,
          );
          // Buddy 1 takes Spot 2/2; Buddy 2 taps RSVP and lands on Waitlist #1!
          final afterB1 = await buddy1Api.togglePlanRsvp(squadId, planMsg.id);
          expect(afterB1.plan!.rsvpUserIds.length, equals(2));
          final afterB2 = await buddy2Api.togglePlanRsvp(squadId, planMsg.id);
          expect(afterB2.plan!.rsvpUserIds.length, equals(2));
          expect(afterB2.plan!.waitlistUserIds, contains(buddy2Id));

          // Public Game Pass endpoint resolves without auth!
          final passData =
              await ApiService(customBaseUrl: kLiveApiUrl).fetchGamePass(
            planMsg.plan!.shortCode,
          );
          expect(passData['short_code'], equals(planMsg.plan!.shortCode));

          // Post-Game GG Show-Up Vouch awards +1 Show-Up Streak to Buddy 1!
          final vouched = await provider.api.vouchPlanAttendance(
            conversationId: squadId,
            messageId: planMsg.id,
            attendedUserIds: [buddy1Id],
          );
          expect(vouched.plan!.vouchedUserIds, contains(buddy1Id));
          final b1Fresh = await buddy1Api.getMe();
          expect(b1Fresh.verifiedMeetupsCount, equals(1));
          expect(b1Fresh.showUpCount, equals(1));

          // Organizer toggles out -> Buddy 2 automatically promotes from waitlist into Spot 2/2!
          final promoted =
              await provider.api.togglePlanRsvp(squadId, planMsg.id);
          expect(promoted.plan!.rsvpUserIds, contains(buddy2Id));
          expect(promoted.plan!.waitlistUserIds, isNot(contains(buddy2Id)));

          // Buddy 1 sends a message so we verify UI Share Game Pass + UI UGC Report/Block
          buddy1Msg = await buddy1Api.sendTextMessage(
            squadId,
            'GG great rallies tonight!',
          );
        });

        // Re-pop and re-open room or wait for poll to refresh UI messages
        Navigator.of(tester.element(find.byType(ChatRoomScreen))).pop();
        await pumpRealAsync(tester, 4);
        await tester.pumpAndSettle();

        // Open Squads search filter to verify live search
        final squadSearch = find
            .descendant(
              of: find.byType(GroupsScreen),
              matching: find.byType(TextField),
            )
            .first;
        await tester.enterText(squadSearch, '$ts Squad');
        await pumpRealAsync(tester, 5);
        expect(find.text(squadTitle), findsOneWidget);

        final openChatBtn = find
            .descendant(
              of: find.byType(GroupsScreen),
              matching: find.text('Open Chat'),
            )
            .first;
        await tester.ensureVisible(openChatBtn);
        await tester.pumpAndSettle();
        await tester.tap(openChatBtn);
        await pumpRealAsync(tester, 6);

        // Open Share Game Pass modal via pinned Share Game Pass icon button!
        final shareBtn = find.byTooltip('Share Game Pass');
        expect(shareBtn, findsOneWidget);
        await tester.tap(shareBtn);
        await tester.pumpAndSettle();
        expect(find.text('AFTERPHIVE GAME PASS'), findsOneWidget);
        Navigator.of(tester.element(find.text('AFTERPHIVE GAME PASS'))).pop();
        await tester.pumpAndSettle();

        // 10. Google Play UGC Moderation: Report Message + Block Buddy 1 -> immediately hides Buddy 1 from matches & direct chats
        await tester.runAsync(() async {
          await provider.api.reportContent(
            targetType: 'message',
            targetId: buddy1Msg.id,
            targetUserId: buddy1Id,
            conversationId: squadId,
            reason: 'spam_or_scam',
          );
          await provider.blockBuddy(buddy1Id);
        });
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          provider.matches.any((m) => m.partner.id == buddy1Id),
          isFalse,
        );

        // Pop ChatRoomScreen back to MainShell
        Navigator.of(tester.element(find.byType(ChatRoomScreen))).pop();
        await pumpRealAsync(tester, 4);
        await tester.pumpAndSettle();

        // 11. Go to Profile -> Delete Account -> confirms return to AuthScreen & 401 on old token!
        final savedTokenBeforeDelete = provider.api.accessToken!;
        await tester.tap(find.text('Profile').last);
        await tester.pumpAndSettle();

        final deleteTile = find.text('Delete Account');
        await tester.scrollUntilVisible(
          deleteTile,
          260,
          scrollable: find
              .descendant(
                of: find.byType(ProfileScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(deleteTile);
        await tester.pumpAndSettle();

        expect(find.text('Delete Permanently'), findsOneWidget);
        await tester.tap(find.text('Delete Permanently'));
        await pumpRealAsync(tester, 6);

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(provider.currentUser, isNull);

        // Verify deleted user's old JWT is immediately rejected with 401 by the live backend!
        await tester.runAsync(() async {
          final checkApi = ApiService(customBaseUrl: kLiveApiUrl)
            ..setTokens(accessToken: savedTokenBeforeDelete);
          int? code;
          try {
            await checkApi.getMe();
          } on ApiException catch (e) {
            code = e.statusCode;
          }
          expect(code, equals(401));
        });

        await tester.pumpWidget(const SizedBox.shrink());
        await pumpRealAsync(tester, 2);
        await tester.pump(const Duration(seconds: 6));
      });

      testWidgets(
          'Live Forgot Password UI flow revokes prior JWT sessions and logs in with new password',
          (tester) async {
        tester.view.devicePixelRatio = 3.0;
        tester.view.physicalSize = const Size(1080, 2400);
        addTearDown(tester.view.reset);

        final ts = DateTime.now().millisecondsSinceEpoch;
        final email = 'reset.$ts@afterphive.app';
        final checkApi = ApiService(customBaseUrl: kLiveApiUrl);
        late String oldAccessToken;

        await tester.runAsync(() async {
          final reg = await checkApi.register(
            name: 'Reset Flow Player',
            email: email,
            password: 'OldPassword123!',
            city: 'Bengaluru',
          );
          oldAccessToken = reg['access_token'].toString();
        });

        SharedPreferences.setMockInitialValues({
          'afterphive_custom_api_url': kLiveApiUrl,
        });

        await tester.pumpWidget(const AfterPhiveApp());
        await pumpRealAsync(tester, 3);
        Provider.of<AppProvider>(
          tester.element(find.byType(AuthScreen)),
          listen: false,
        ).api.setBaseUrl(kLiveApiUrl);

        // Switch AuthScreen to Sign In and tap Forgot password?
        final signInTab = find.text('Sign In').first;
        await tester.ensureVisible(signInTab);
        await tester.pumpAndSettle();
        await tester.tap(signInTab);
        await tester.pumpAndSettle();

        final forgotBtn = find.text('Forgot password?');
        await tester.ensureVisible(forgotBtn);
        await tester.pumpAndSettle();
        await tester.tap(forgotBtn);
        await tester.pumpAndSettle();

        expect(find.text('Reset Password'), findsOneWidget);
        final sheetEmailField = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        );
        await tester.enterText(sheetEmailField, email);
        await tester.pump();
        final sendCodeBtn = find.text('Send Reset Code');
        await tester.ensureVisible(sendCodeBtn);
        await tester.pumpAndSettle();
        await tester.tap(sendCodeBtn);
        await pumpRealAsync(tester, 6);

        // In dev environment, dev_reset_code is auto-populated into the 6-digit code controller!
        final step2Fields = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        );
        expect(step2Fields, findsNWidgets(3));
        await tester.enterText(step2Fields.at(2), 'NewPassword999!');
        await tester.pump();
        final updatePwBtn = find.text('Update Password & Sign In');
        await tester.ensureVisible(updatePwBtn);
        await tester.pumpAndSettle();
        await tester.tap(updatePwBtn);
        await pumpRealAsync(tester, 6);

        // Verify old JWT is immediately revoked (401) and new password logs in!
        await tester.runAsync(() async {
          checkApi.setTokens(accessToken: oldAccessToken);
          int? oldCode;
          try {
            await checkApi.getMe();
          } on ApiException catch (e) {
            oldCode = e.statusCode;
          }
          expect(oldCode, equals(401));

          final freshLogin = await checkApi.login(
            email: email,
            password: 'NewPassword999!',
          );
          expect(freshLogin['access_token'], isNotNull);
        });

        await tester.pumpWidget(const SizedBox.shrink());
        await pumpRealAsync(tester, 2);
        await tester.pump(const Duration(seconds: 6));
      });
    },
  );
}
