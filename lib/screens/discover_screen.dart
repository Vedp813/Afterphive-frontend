import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../component/hobby_swipe_card.dart';
import '../models/models.dart';
import '../provider/app_provider.dart';
import '../service/api_service.dart';
import '../theme/app_theme.dart';
import 'chat_room_screen.dart';
import 'onboarding_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final SwipeCardController _cardController = SwipeCardController();
  final ValueNotifier<double> _dragProgress = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _dragProgress.dispose();
    super.dispose();
  }

  Future<void> _handleSwipe(
    BuildContext context,
    UserProfile target,
    String action, {
    String? note,
    String? hobbyFocus,
  }) async {
    final provider = context.read<AppProvider>();
    final me = provider.currentUser;
    if (me == null) return;

    _dragProgress.value = 0.0;

    if ((action == 'like' || action == 'spark') && provider.isGuest) {
      await showGuestUpgradeSheet(
        context,
        actionLabel: 'match with hobby buddies',
      );
      return;
    }

    final isAcceptingInvite =
        target.likedYou || provider.likesYou.any((u) => u.id == target.id);
    if ((action == 'like' || action == 'spark') &&
        !isAcceptingInvite &&
        !provider.hasLikesRemaining) {
      _showDailyLikesSheet(context, triggeredByLimit: true);
      return;
    }

    try {
      final res = await provider.swipeOnProfile(
        target: target,
        action: action,
        note: note,
        hobbyFocus: hobbyFocus,
      );
      if (res.queuedOffline && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved offline — will sync automatically when online.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      // Note: MainShell drains `provider.nextQueuedMatchCelebration` in strict FIFO order!
    } catch (e) {
      if (!context.mounted) return;
      if (e is ApiException && e.statusCode == 403 && provider.isGuest) {
        await showGuestUpgradeSheet(
          context,
          actionLabel: 'match with hobby buddies',
        );
        return;
      }
      if (e is ApiException && e.statusCode == 429) {
        _showDailyLikesSheet(context, triggeredByLimit: true);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _handleBeaconSpotTap(
    BuildContext context,
    TonightBeacon beacon,
  ) async {
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      final upgraded = await showGuestUpgradeSheet(
        context,
        actionLabel: 'claim a court spot tonight',
      );
      if (!upgraded || !context.mounted) return;
    }
    if (beacon.isRsvped) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: beacon.conversationId,
            fallbackTitle: beacon.groupTitle,
            fallbackEmoji: beacon.emoji,
          ),
        ),
      );
      return;
    }
    try {
      HapticFeedback.mediumImpact();
      final conv = await provider.rsvpTonightBeacon(beacon);
      if (!context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: conv?.id ?? beacon.conversationId,
            initialConversation: conv,
            fallbackTitle: beacon.groupTitle,
            fallbackEmoji: beacon.emoji,
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  void _showDailyLikesSheet(
    BuildContext context, {
    bool triggeredByLimit = false,
  }) {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    final remaining = provider.dailyLikesRemaining;
    final isOut = triggeredByLimit || remaining <= 0;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isOut ? palette.brandSoft : palette.emeraldSoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.favorite_rounded,
                  size: 26,
                  color: isOut ? AppColors.brand : AppColors.matchGreen,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isOut
                    ? 'All 10 free daily likes used'
                    : '$remaining of ${AppProvider.dailyLikesMax} Daily Likes Left',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isOut
                    ? '10 fresh free likes reset at ${provider.resetCountdownText} — or join open Squads & Happening Tonight games anytime!'
                    : 'Swiping right or sending an Opening Note uses 1 of your 10 daily likes (resets at ${provider.resetCountdownText}). Accepting Play Invites and Passing are always free!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openProfileDetailSheet(BuildContext context, UserProfile p) {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    final sharedSet = p.sharedHobbies.map((e) => e.toLowerCase()).toSet();

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.74,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UserAvatar(
                            name: p.name,
                            seed: p.id + p.name,
                            preferredHex: p.avatarColor,
                            photoUrl: p.primaryPhoto,
                            size: 62,
                            showOnlineDot: true,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  p.distanceLabel.isNotEmpty
                                      ? '${p.cleanLocationLabel} · ${p.distanceLabel}'
                                      : p.cleanLocationLabel,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.emeraldSoft,
                                        borderRadius:
                                            BorderRadius.circular(100),
                                      ),
                                      child: Text(
                                        '${p.matchScore}% Match',
                                        style: TextStyle(
                                          fontSize: 11.8,
                                          fontWeight: FontWeight.w800,
                                          color: palette.emeraldOnSurface,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.subtle,
                                        borderRadius:
                                            BorderRadius.circular(100),
                                      ),
                                      child: Text(
                                        p.reliabilityLabel,
                                        style: TextStyle(
                                          fontSize: 11.8,
                                          fontWeight: FontWeight.w700,
                                          color: palette.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Safety options',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: Icon(
                              Icons.more_vert_rounded,
                              color: palette.textSecondary,
                            ),
                            onSelected: (val) async {
                              if (val == 'report') {
                                final reason = await showUgcReportReasonSheet(
                                  ctx,
                                  title: 'Report ${p.name}',
                                );
                                if (reason != null) {
                                  await provider.reportUserProfile(
                                    p.id,
                                    reason: reason,
                                  );
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Report submitted. Thank you for keeping AfterPhive safe.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              } else if (val == 'block') {
                                await provider.blockBuddy(p.id);
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('${p.name} blocked.'),
                                    ),
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'report',
                                child: Text('Report Profile'),
                              ),
                              PopupMenuItem(
                                value: 'block',
                                child: Text(
                                  'Block User',
                                  style: TextStyle(
                                    color: palette.dangerOnSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (p.isFreeTonight) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.brandSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 18,
                                color: palette.brandOnSurface,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p.freeTonightText.isNotEmpty
                                      ? p.freeTonightText
                                      : 'Free tonight after 5 PM',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: palette.brandOnSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (p.photos.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 180,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: p.photos.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (_, i) => ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: ProfilePhotoImage(
                                photoData: p.photos[i],
                                width: p.photos.length == 1 ? 300 : 210,
                                height: 180,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (p.matchReason.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.emeraldSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 17,
                                color: palette.emeraldOnSurface,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p.matchReason,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: palette.emeraldOnSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (p.bio.trim().isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(
                          'Bio',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          p.bio.trim(),
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.45,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Text(
                        'Hobbies & Sports',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: p.hobbies
                            .map(
                              (h) => HobbyPill(
                                label: h,
                                isShared: sharedSet.contains(h.toLowerCase()),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Experience & Schedule',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          HobbyPill(label: p.skillLevel, compact: true),
                          ...p.availability.map(
                            (s) => HobbyPill(label: s, compact: true),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openSparkModal(context, p);
                        },
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 17,
                        ),
                        label: const Text('Send Note'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          final feed = provider.discoverFeed;
                          if (feed.isNotEmpty && feed.first.id == p.id) {
                            _cardController.swipeRight();
                          } else {
                            _handleSwipe(context, p, 'like');
                          }
                        },
                        icon: const Icon(Icons.favorite_rounded, size: 17),
                        label: const Text("Let's Play"),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSparkModal(BuildContext context, UserProfile target) {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      showGuestUpgradeSheet(
        context,
        actionLabel: 'send an opening note & match',
      );
      return;
    }
    final isAcceptingInvite =
        target.likedYou || provider.likesYou.any((u) => u.id == target.id);
    if (!isAcceptingInvite && !provider.hasLikesRemaining) {
      _showDailyLikesSheet(context, triggeredByLimit: true);
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SparkNoteSheet(
        target: target,
        onSend: (note, hobbyFocus) {
          _handleSwipe(
            context,
            target,
            'spark',
            note: note,
            hobbyFocus: hobbyFocus,
          );
        },
      ),
    );
  }

  void _openLikesYouSheet(BuildContext context) {
    final palette = AppPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<AppProvider>(
        builder: (ctx, provider, _) {
          final items = provider.likesYou;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.65,
            maxChildSize: 0.9,
            minChildSize: 0.4,
            builder: (_, scrollCtrl) => SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Play Invites',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: palette.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.emeraldSoft,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            'Free to Accept',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: palette.emeraldOnSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'People who already invited you to play — accept to match without using daily likes.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Text(
                                'No pending requests right now.\nKeep exploring profiles!',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: palette.textSecondary),
                              ),
                            )
                          : ListView.separated(
                              controller: scrollCtrl,
                              itemCount: items.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 24),
                              itemBuilder: (_, idx) {
                                final u = items[idx];
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            UserAvatar(
                                              name: u.name,
                                              seed: u.id + u.name,
                                              preferredHex: u.avatarColor,
                                              photoUrl: u.primaryPhoto,
                                              size: 48,
                                            ),
                                            const SizedBox(width: 12),
                                            Flexible(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    u.name,
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          palette.textPrimary,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${u.cleanLocationLabel} · ${u.matchScore}% match',
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      color:
                                                          palette.textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Dismiss invite',
                                              constraints: const BoxConstraints(
                                                minWidth: 48,
                                                minHeight: 48,
                                              ),
                                              onPressed: () {
                                                _handleSwipe(
                                                  context,
                                                  u,
                                                  'pass',
                                                );
                                              },
                                              icon: Icon(
                                                Icons.close_rounded,
                                                color: palette.textSecondary,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            ElevatedButton(
                                              onPressed: () {
                                                Navigator.pop(ctx);
                                                _handleSwipe(
                                                  context,
                                                  u,
                                                  'like',
                                                );
                                              },
                                              child: const Text('Match'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (u.incomingSparkNote.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: palette.subtle,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          '“${u.incomingSparkNote}”',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);
    final me = provider.currentUser;
    final feed = provider.discoverFeed;
    final beacons = provider.tonightBeacons;
    final filterOptions = <String>['All', ...(me?.hobbies ?? [])];
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height * 1.1;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final filterBarHeight = (36.0 + 16.0 * textScale).clamp(48.0, 74.0);
    final beaconRailHeight = (54.0 + 28.0 * textScale).clamp(72.0, 118.0);
    final compactHeader = size.width < 360 || textScale > 1.35;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Top Header Row (48x48dp accessible controls, scalable Text.rich, 320px@2.0x safe)
          Padding(
            padding: EdgeInsets.fromLTRB(
              compactHeader ? 14 : 20,
              4,
              compactHeader ? 4 : 8,
              2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    TextSpan(
                      style: TextStyle(
                        fontSize: compactHeader ? 20 : 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: palette.textPrimary,
                      ),
                      children: const [
                        TextSpan(text: 'AfterPhive'),
                        TextSpan(
                          text: '.',
                          style: TextStyle(color: AppColors.brand),
                        ),
                      ],
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label:
                      '${provider.dailyLikesRemaining} of ${AppProvider.dailyLikesMax} daily likes remaining',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(100),
                    onTap: () => _showDailyLikesSheet(context),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 48),
                      child: Center(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: compactHeader ? 7 : 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: provider.hasLikesRemaining
                                ? palette.card
                                : palette.brandSoft,
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(
                              color: provider.hasLikesRemaining
                                  ? palette.hairline
                                  : AppColors.brand.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.favorite_rounded,
                                size: 13,
                                color: provider.hasLikesRemaining
                                    ? AppColors.brand
                                    : palette.textSecondary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${provider.dailyLikesRemaining}/${AppProvider.dailyLikesMax}',
                                style: TextStyle(
                                  fontSize: compactHeader ? 11.5 : 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: provider.hasLikesRemaining
                                      ? palette.textPrimary
                                      : palette.brandOnSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Semantics(
                  button: true,
                  label: 'Play Invites (${provider.likesYou.length} waiting)',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(100),
                    onTap: () => _openLikesYouSheet(context),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 48),
                      child: Center(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: compactHeader ? 7 : 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: provider.likesYou.isNotEmpty
                                ? palette.brandSoft
                                : palette.card,
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(
                              color: provider.likesYou.isNotEmpty
                                  ? AppColors.brand.withValues(alpha: 0.35)
                                  : palette.hairline,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.mark_email_unread_outlined,
                                size: 14,
                                color: provider.likesYou.isNotEmpty
                                    ? palette.brandOnSurface
                                    : palette.textSecondary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                provider.likesYou.length > 99
                                    ? '99+'
                                    : '${provider.likesYou.length}',
                                style: TextStyle(
                                  fontSize: compactHeader ? 11.5 : 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: provider.likesYou.isNotEmpty
                                      ? palette.brandOnSurface
                                      : palette.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit My Interests',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OnboardingScreen(
                          mode: OnboardingEditSection.interestsOnly,
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.tune_rounded,
                    color: palette.textPrimary,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),

          // Filter Chips + 1-Tap "Free Tonight?" Flare Toggle (>= 48x48dp hit targets)
          if (!isLandscape || size.height >= 420)
            SizedBox(
              height: filterBarHeight,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: filterOptions.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  if (idx == 0) {
                    final flareOn = me?.isFreeTonight == true;
                    return Semantics(
                      button: true,
                      selected: flareOn,
                      label: flareOn
                          ? 'Free Tonight flare active. Tap to turn off'
                          : 'Turn on Free Tonight flare',
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(100),
                          onTap: () async {
                            if (provider.isGuest) {
                              showGuestUpgradeSheet(
                                context,
                                actionLabel: 'post a Free Tonight flare',
                              );
                              return;
                            }
                            HapticFeedback.lightImpact();
                            try {
                              await provider.toggleFreeTonightFlare(
                                active: !flareOn,
                                activity: me != null && me.hobbies.isNotEmpty
                                    ? me.hobbies.first
                                    : null,
                              );
                            } catch (_) {}
                          },
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    flareOn ? AppColors.brand : palette.brandSoft,
                                borderRadius: BorderRadius.circular(100),
                                border: Border.all(
                                  color: AppColors.brand.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    size: 15,
                                    color: flareOn
                                        ? Colors.white
                                        : palette.brandOnSurface,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    flareOn ? 'Free Tonight ✓' : 'Free Tonight?',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: flareOn
                                          ? Colors.white
                                          : palette.brandOnSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  final hobby = filterOptions[idx - 1];
                  final active = provider.selectedHobbyFilter == hobby;
                  return Semantics(
                    button: true,
                    selected: active,
                    label: hobby == 'All' ? 'Filter For You' : 'Filter $hobby',
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(100),
                        onTap: () => provider.setHobbyFilter(hobby),
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: active ? palette.textPrimary : palette.card,
                              borderRadius: BorderRadius.circular(100),
                              border: active
                                  ? null
                                  : Border.all(color: palette.hairline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hobby != 'All') ...[
                                  Icon(
                                    HobbyIcons.forHobby(hobby),
                                    size: 14,
                                    color: active
                                        ? palette.canvas
                                        : palette.textSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Text(
                                  hobby == 'All' ? 'For You' : hobby,
                                  style: TextStyle(
                                    fontSize: 12.8,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: active
                                        ? palette.canvas
                                        : palette.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // "Happening Tonight (5–10 PM)" Live Spontaneous Beacons Rail (portrait)
          if (!isLandscape && beacons.isNotEmpty) ...[
            const SizedBox(height: 4),
            SizedBox(
              height: beaconRailHeight,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: beacons.take(6).length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, idx) {
                  final b = beacons[idx];
                  return _buildCompactTonightBeacon(context, b, palette);
                },
              ),
            ),
          ],

          const SizedBox(height: 6),

          // Friendly 0/10 Likes Banner
          if (!provider.hasLikesRemaining && !provider.isGuest)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'All 10 free daily likes used — resets at ${provider.resetCountdownText} (or join open Squads anytime!)',
                  textAlign: TextAlign.center,
                  maxLines: isLandscape ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w700,
                    color: palette.brandOnSurface,
                  ),
                ),
              ),
            ),

          // Main Card Stack + Responsive Portrait/Landscape Action Dock
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, isLandscape ? 8 : 0),
              child: provider.loadingFeed && feed.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.brand),
                    )
                  : feed.isEmpty
                      ? _buildEmptyDeckState(context, provider, palette)
                      : isLandscape
                          ? Row(
                              children: [
                                Expanded(
                                  child: _buildCardDeckStack(
                                    context,
                                    feed,
                                    provider,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _buildLandscapeActionDock(
                                  context,
                                  feed.first,
                                  provider,
                                  palette,
                                ),
                              ],
                            )
                          : _buildCardDeckStack(context, feed, provider),
            ),
          ),

          if (!isLandscape && feed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _buildActionButtons(
                  context,
                  feed.first,
                  provider,
                  palette,
                  compact: size.height < 640,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLandscapeActionDock(
    BuildContext context,
    UserProfile topProfile,
    AppProvider provider,
    AppPalette palette,
  ) {
    final btns = _buildActionButtons(
      context,
      topProfile,
      provider,
      palette,
      compact: true,
    );
    // 2x2 grid (~108dp tall) fits comfortably inside 800x360 landscape even at 2.0x scale + banners!
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                btns[0],
                const SizedBox(width: 8),
                btns[1],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                btns[2],
                const SizedBox(width: 8),
                btns[3],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactTonightBeacon(
    BuildContext context,
    TonightBeacon b,
    AppPalette palette,
  ) {
    return Semantics(
      button: true,
      label:
          'Happening tonight: ${b.title} at ${b.venueName}, ${b.spotsLeft} spots left. Tap to claim spot',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _handleBeaconSpotTap(context, b),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 310),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.livePulse.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.livePulse,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${b.hobby} · ${b.venueName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${b.liveWhenText} · ${b.rsvpCount}/${b.maxSpots} spots',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.3,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: b.isRsvped ? palette.emeraldSoft : AppColors.brand,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  b.isRsvped ? 'Going ✓' : 'Join',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: b.isRsvped ? palette.emeraldOnSurface : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardDeckStack(
    BuildContext context,
    List<UserProfile> feed,
    AppProvider provider,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (feed.length > 1)
          RepaintBoundary(
            child: ValueListenableBuilder<double>(
              valueListenable: _dragProgress,
              builder: (_, progress, child) {
                final scale = 0.95 + (0.05 * progress);
                final dy = 8.0 * (1.0 - progress);
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: scale,
                    child: child,
                  ),
                );
              },
              child: HobbySwipeCard(
                key: ValueKey('back_${feed[1].id}'),
                profile: feed[1],
                catalog: provider.catalog,
                isFrontCard: false,
                onLike: () {},
                onPass: () {},
                onSparkTap: () {},
              ),
            ),
          ),
        HobbySwipeCard(
          key: ValueKey('front_${feed.first.id}'),
          profile: feed.first,
          catalog: provider.catalog,
          isFrontCard: true,
          canLike: !provider.isGuest &&
              (provider.hasLikesRemaining ||
                  feed.first.likedYou ||
                  provider.likesYou.any((u) => u.id == feed.first.id)),
          controller: _cardController,
          onDragProgress: (p) => _dragProgress.value = p,
          onLike: () => _handleSwipe(context, feed.first, 'like'),
          onPass: () => _handleSwipe(context, feed.first, 'pass'),
          onSparkTap: () => _openSparkModal(context, feed.first),
          onTapCard: () => _openProfileDetailSheet(context, feed.first),
        ),
      ],
    );
  }

  List<Widget> _buildActionButtons(
    BuildContext context,
    UserProfile topProfile,
    AppProvider provider,
    AppPalette palette, {
    required bool compact,
  }) {
    final double smallSize = 48;
    final double largeSize = compact ? 50 : 58;
    final bool canLikeFreeOrQuota = provider.hasLikesRemaining ||
        topProfile.likedYou ||
        provider.likesYou.any((u) => u.id == topProfile.id);

    return [
      _actionCircle(
        semanticsLabel: 'Undo last pass',
        icon: Icons.undo_rounded,
        iconColor: palette.textSecondary,
        bg: palette.card,
        size: smallSize,
        palette: palette,
        onTap: () async {
          HapticFeedback.lightImpact();
          final ok = await provider.rewindLastPass();
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No skipped profiles to undo yet.'),
              ),
            );
          }
        },
      ),
      _actionCircle(
        semanticsLabel: 'Pass on ${topProfile.name}',
        icon: Icons.close_rounded,
        iconColor: palette.textPrimary,
        bg: palette.card,
        size: largeSize,
        palette: palette,
        onTap: () {
          HapticFeedback.lightImpact();
          _cardController.swipeLeft();
        },
      ),
      _actionCircle(
        semanticsLabel: 'Send opening note to ${topProfile.name}',
        icon: Icons.chat_bubble_outline_rounded,
        iconColor: palette.indigoOnSurface,
        bg: palette.indigoSoft,
        size: compact ? 48 : 50,
        palette: palette,
        onTap: () {
          HapticFeedback.lightImpact();
          _openSparkModal(context, topProfile);
        },
      ),
      _actionCircle(
        semanticsLabel: 'Invite ${topProfile.name} to play',
        icon: Icons.favorite_rounded,
        iconColor: canLikeFreeOrQuota ? Colors.white : palette.textSecondary,
        bg: canLikeFreeOrQuota ? AppColors.brand : palette.subtle,
        size: largeSize,
        palette: palette,
        glowColor: canLikeFreeOrQuota ? AppColors.brand : null,
        onTap: () {
          HapticFeedback.mediumImpact();
          if (provider.isGuest) {
            showGuestUpgradeSheet(
              context,
              actionLabel: 'match with hobby buddies',
            );
            return;
          }
          if (!canLikeFreeOrQuota) {
            _showDailyLikesSheet(context, triggeredByLimit: true);
            return;
          }
          _cardController.swipeRight();
        },
      ),
    ];
  }

  Widget _actionCircle({
    required String semanticsLabel,
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required double size,
    required AppPalette palette,
    required VoidCallback onTap,
    Color? glowColor,
  }) {
    final hitSize = size < 48 ? 48.0 : size;
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: hitSize,
          height: hitSize,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: glowColor == null
                    ? Border.all(color: palette.hairline)
                    : null,
                boxShadow: [
                  if (glowColor != null)
                    BoxShadow(
                      color: glowColor.withValues(alpha: 0.30),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    )
                  else ...palette.subtleShadow,
                ],
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: size * 0.44),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyDeckState(
    BuildContext context,
    AppProvider provider,
    AppPalette palette,
  ) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.hairline),
            boxShadow: palette.cardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.check_rounded,
                  color: AppColors.brand,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "You're all caught up",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Review skipped profiles again for free, switch activity filters, or jump into an open Squad tonight.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              if (provider.likesYou.isNotEmpty) ...[
                ElevatedButton.icon(
                  onPressed: () => _openLikesYouSheet(context),
                  icon: const Icon(Icons.mark_email_unread_outlined, size: 18),
                  label:
                      Text('View Waiting Invites (${provider.likesYou.length})'),
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final count = await provider.recyclePassedProfiles();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            count > 0
                                ? 'Restored $count skipped profiles'
                                : 'Feed refreshed',
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(e.toString())),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Review Skipped Profiles'),
              ),
              if (provider.selectedHobbyFilter != 'All') ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => provider.setHobbyFilter('All'),
                  child: const Text('Show All Activities'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SparkNoteSheet extends StatefulWidget {
  final UserProfile target;
  final void Function(String note, String hobbyFocus) onSend;

  const _SparkNoteSheet({
    required this.target,
    required this.onSend,
  });

  @override
  State<_SparkNoteSheet> createState() => _SparkNoteSheetState();
}

class _SparkNoteSheetState extends State<_SparkNoteSheet> {
  late String _selectedHobby;
  late final TextEditingController _noteCtrl;

  String get _shortFirstName {
    final first = widget.target.name.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? 'there' : first;
  }

  @override
  void initState() {
    super.initState();
    final shared = widget.target.sharedHobbies;
    _selectedHobby = shared.isNotEmpty
        ? shared.first
        : (widget.target.hobbies.isNotEmpty
            ? widget.target.hobbies.first
            : 'Evening Walk');
    _noteCtrl = TextEditingController(
      text: 'Hey $_shortFirstName! Down for $_selectedHobby after 6 PM?',
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Send a note to ${widget.target.name}',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pick an activity to suggest — your message goes straight into chat when you match.',
              style: TextStyle(fontSize: 13.5, color: palette.textSecondary),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.target.hobbies.take(5).map((h) {
                return HobbyPill(
                  label: h,
                  isSelected: _selectedHobby == h,
                  compact: true,
                  onTap: () {
                    setState(() {
                      _selectedHobby = h;
                      _noteCtrl.text =
                          'Hey $_shortFirstName! Down for $h after 6 PM?';
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              maxLength: 240,
              decoration: const InputDecoration(
                hintText: 'Add a quick note...',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  final text = _noteCtrl.text.trim();
                  Navigator.pop(context);
                  widget.onSend(text, _selectedHobby);
                },
                icon: const Icon(Icons.send_rounded, size: 17),
                label: const Text('Send Note & Connect'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
