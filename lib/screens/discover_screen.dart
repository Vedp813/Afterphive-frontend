import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../component/hobby_swipe_card.dart';
import '../component/match_celebration_dialog.dart';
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
      final result = await provider.swipeOnProfile(
        target: target,
        action: action,
        note: note,
        hobbyFocus: hobbyFocus,
      );

      if (result.matched &&
          result.conversationId != null &&
          context.mounted) {
        final partner = result.partner ?? target;
        showDialog<void>(
          context: context,
          builder: (_) => MatchCelebrationDialog(
            me: me,
            partner: partner,
            sharedHobbies: result.sharedHobbies,
            onOpenChat: (icebreaker) async {
              if (icebreaker != null && icebreaker.trim().isNotEmpty) {
                try {
                  await provider.api.sendTextMessage(
                    result.conversationId!,
                    icebreaker,
                  );
                } catch (_) {}
              }
              if (context.mounted) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatRoomScreen(
                      conversationId: result.conversationId!,
                      fallbackTitle: partner.name,
                      fallbackEmoji: partner.avatarEmoji,
                    ),
                  ),
                );
              }
            },
          ),
        );
      }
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

  void _showDailyLikesSheet(
    BuildContext context, {
    bool triggeredByLimit = false,
  }) {
    final provider = context.read<AppProvider>();
    final remaining = provider.dailyLikesRemaining;
    final isOut = triggeredByLimit || remaining <= 0;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isOut ? AppColors.brandSoft : AppColors.matchGreenSoft,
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
                  ? "You've used all 10 likes for today"
                  : '$remaining of ${AppProvider.dailyLikesMax} Daily Likes Left',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isOut
                  ? 'Every member gets 10 free outgoing likes each day so hobby matches stay genuine. 10 fresh likes drop at ${provider.resetCountdownText}!'
                  : 'Swiping right or sending an Opening Note (💬) uses 1 of your 10 daily likes (resets at ${provider.resetCountdownText}). Accepting Play Invites and Passing (✕) are always free!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.hairline),
              ),
              child: const Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.textPrimary,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Accepting Play Invites & Passing (✕) are always free',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.groups_rounded,
                        size: 18,
                        color: AppColors.matchGreen,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Group Squads & active 1-on-1 chats stay open',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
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
    );
  }

  void _openProfileDetailSheet(BuildContext context, UserProfile p) {
    final sharedSet = p.sharedHobbies.map((e) => e.toLowerCase()).toSet();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  children: [
                    Row(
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
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.distanceLabel.isNotEmpty
                                    ? '${p.city} · ${p.distanceLabel}'
                                    : p.city,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.matchGreenSoft,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            '${p.matchScore}% Match',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.matchGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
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
                          color: AppColors.matchGreenSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 17,
                              color: AppColors.matchGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.matchReason,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.matchGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (p.bio.trim().isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Bio',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.bio.trim(),
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.45,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    const Text(
                      'Hobbies & Sports',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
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
                    const Text(
                      'Experience & Schedule',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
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
                        _cardController.swipeRight();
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
    );
  }

  void _openSparkModal(BuildContext context, UserProfile target) {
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

    final shared = target.sharedHobbies;
    String selectedHobby = shared.isNotEmpty
        ? shared.first
        : (target.hobbies.isNotEmpty ? target.hobbies.first : 'Evening Walk');
    final firstName = target.name.split(' ').first;
    final noteCtrl = TextEditingController(
      text: 'Hey $firstName! Down for $selectedHobby after 6 PM?',
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Send a note to ${target.name}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pick an activity to suggest — your message goes straight into chat when you match.',
                style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: target.hobbies.take(5).map((h) {
                  return HobbyPill(
                    label: h,
                    isSelected: selectedHobby == h,
                    compact: true,
                    onTap: () {
                      setSheetState(() {
                        selectedHobby = h;
                        noteCtrl.text =
                            'Hey $firstName! Down for $h after 6 PM?';
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Add a quick note...',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _handleSwipe(
                      context,
                      target,
                      'spark',
                      note: noteCtrl.text,
                      hobbyFocus: selectedHobby,
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: const Text('Send Note & Connect'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openLikesYouSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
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
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text(
                        'Play Invites',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.matchGreenSoft,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: const Text(
                          'Free to Accept',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.matchGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'People who already invited you to play — accept to match or dismiss.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(
                            child: Text(
                              'No pending requests right now.\nKeep exploring profiles!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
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
                                  Row(
                                    children: [
                                      UserAvatar(
                                        name: u.name,
                                        seed: u.id + u.name,
                                        preferredHex: u.avatarColor,
                                        photoUrl: u.primaryPhoto,
                                        size: 48,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              u.name,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              '${u.city} · ${u.matchScore}% match',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Dismiss invite',
                                        onPressed: () {
                                          _handleSwipe(context, u, 'pass');
                                        },
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          color: AppColors.textSecondary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(100),
                                          ),
                                        ),
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          _handleSwipe(context, u, 'like');
                                        },
                                        child: const Text(
                                          'Match',
                                          style: TextStyle(fontSize: 13.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (u.incomingSparkNote.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '“${u.incomingSparkNote}”',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: AppColors.textPrimary,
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
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final me = provider.currentUser;
    final feed = provider.discoverFeed;
    final filterOptions = <String>['All', ...(me?.hobbies ?? [])];

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                      children: [
                        TextSpan(
                          text: 'AfterPhive',
                          style: TextStyle(color: AppColors.textPrimary),
                        ),
                        TextSpan(
                          text: '.',
                          style: TextStyle(color: AppColors.brand),
                        ),
                      ],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _showDailyLikesSheet(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: provider.hasLikesRemaining
                          ? AppColors.surface
                          : AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: provider.hasLikesRemaining
                            ? AppColors.hairline
                            : AppColors.brand.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          size: 14,
                          color: provider.hasLikesRemaining
                              ? AppColors.brand
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${provider.dailyLikesRemaining}/${AppProvider.dailyLikesMax}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: provider.hasLikesRemaining
                                ? AppColors.textPrimary
                                : AppColors.brand,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => _openLikesYouSheet(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: provider.likesYou.isNotEmpty
                          ? AppColors.brandSoft
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: provider.likesYou.isNotEmpty
                            ? AppColors.brand.withValues(alpha: 0.3)
                            : AppColors.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.mark_email_unread_outlined,
                          size: 15,
                          color: provider.likesYou.isNotEmpty
                              ? AppColors.brand
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${provider.likesYou.length}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: provider.likesYou.isNotEmpty
                                ? AppColors.brand
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Edit My Interests',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OnboardingScreen(
                          mode: OnboardingEditSection.interestsOnly,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.tune_rounded,
                    color: AppColors.textPrimary,
                    size: 21,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(
            height: 38,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: filterOptions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final hobby = filterOptions[idx];
                final active = provider.selectedHobbyFilter == hobby;
                return GestureDetector(
                  onTap: () => provider.setHobbyFilter(hobby),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.textPrimary
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(100),
                      border: active
                          ? null
                          : Border.all(color: AppColors.hairline),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hobby != 'All') ...[
                          Icon(
                            HobbyIcons.forHobby(hobby),
                            size: 14,
                            color: active
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          hobby == 'All' ? 'For You' : hobby,
                          style: TextStyle(
                            fontSize: 12.8,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // ProMotion Card Stack: Back card interpolates scale (0.94 -> 1.0) & Y-offset (10 -> 0) smoothly!
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: provider.loadingFeed && feed.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.brand,
                      ),
                    )
                  : feed.isEmpty
                      ? _buildEmptyDeckState(context, provider)
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            if (feed.length > 1)
                              ValueListenableBuilder<double>(
                                valueListenable: _dragProgress,
                                builder: (_, progress, child) {
                                  final scale = 0.94 + (0.06 * progress);
                                  final dy = 10.0 * (1.0 - progress);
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
                            HobbySwipeCard(
                              key: ValueKey('front_${feed.first.id}'),
                              profile: feed.first,
                              catalog: provider.catalog,
                              isFrontCard: true,
                              canLike: !provider.isGuest &&
                                  provider.hasLikesRemaining,
                              controller: _cardController,
                              onDragProgress: (p) => _dragProgress.value = p,
                              onLike: () =>
                                  _handleSwipe(context, feed.first, 'like'),
                              onPass: () =>
                                  _handleSwipe(context, feed.first, 'pass'),
                              onSparkTap: () =>
                                  _openSparkModal(context, feed.first),
                              onTapCard: () => _openProfileDetailSheet(
                                context,
                                feed.first,
                              ),
                            ),
                          ],
                        ),
            ),
          ),

          // Ergonomic Action Dock (Triggers Smooth Animated Fly-Out!)
          if (feed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 14, 28, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _actionCircle(
                    icon: Icons.undo_rounded,
                    iconColor: AppColors.textSecondary,
                    bg: AppColors.surface,
                    size: 46,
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
                    icon: Icons.close_rounded,
                    iconColor: AppColors.textPrimary,
                    bg: AppColors.surface,
                    size: 58,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _cardController.swipeLeft();
                    },
                  ),
                  _actionCircle(
                    icon: Icons.chat_bubble_outline_rounded,
                    iconColor: AppColors.indigo,
                    bg: AppColors.indigoSoft,
                    size: 50,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _openSparkModal(context, feed.first);
                    },
                  ),
                  _actionCircle(
                    icon: Icons.favorite_rounded,
                    iconColor: provider.hasLikesRemaining
                        ? Colors.white
                        : AppColors.textSecondary,
                    bg: provider.hasLikesRemaining
                        ? AppColors.brand
                        : AppColors.surfaceSubtle,
                    size: 58,
                    glowColor:
                        provider.hasLikesRemaining ? AppColors.brand : null,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      if (provider.isGuest) {
                        showGuestUpgradeSheet(
                          context,
                          actionLabel: 'match with hobby buddies',
                        );
                        return;
                      }
                      if (!provider.hasLikesRemaining) {
                        _showDailyLikesSheet(context, triggeredByLimit: true);
                        return;
                      }
                      _cardController.swipeRight();
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionCircle({
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required double size,
    required VoidCallback onTap,
    Color? glowColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: glowColor == null
              ? Border.all(color: AppColors.hairline)
              : null,
          boxShadow: [
            if (glowColor != null)
              BoxShadow(
                color: glowColor.withValues(alpha: 0.30),
                blurRadius: 16,
                offset: const Offset(0, 6),
              )
            else ...AppColors.subtleShadow,
          ],
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: iconColor, size: size * 0.44),
      ),
    );
  }

  Widget _buildEmptyDeckState(BuildContext context, AppProvider provider) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.hairline),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.brandSoft,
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
            const Text(
              "You're all caught up",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Review skipped profiles again for free, switch activity filters, or join an active group squad.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            if (provider.likesYou.isNotEmpty) ...[
              ElevatedButton.icon(
                onPressed: () => _openLikesYouSheet(context),
                icon: const Icon(Icons.mark_email_unread_outlined, size: 18),
                label: Text('View Waiting Invites (${provider.likesYou.length})'),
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
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                try {
                  final count = await provider.reloadDemoProfilesForTesting();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          count > 0
                              ? 'Reloaded $count demo profiles for testing'
                              : 'Demo profiles refreshed',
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
              icon: const Icon(Icons.science_outlined, size: 17),
              label: const Text('Reload Demo Profiles'),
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
    );
  }
}
