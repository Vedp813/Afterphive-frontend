import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../component/city_picker_sheet.dart';
import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../component/photo_picker_strip.dart';
import '../provider/app_provider.dart';
import '../theme/app_theme.dart';
import 'onboarding_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _openEditProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const OnboardingScreen(
          mode: OnboardingEditSection.profileOnly,
        ),
      ),
    );
  }

  void _openEditInterests(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const OnboardingScreen(
          mode: OnboardingEditSection.interestsOnly,
        ),
      ),
    );
  }

  Future<void> _changeMatchLocation(
    BuildContext context,
    AppProvider provider,
    String currentCity,
  ) async {
    final selected = await showCityPickerSheet(
      context,
      currentCity: currentCity,
    );
    if (selected == null ||
        selected.trim().isEmpty ||
        selected.trim() == currentCity.trim()) {
      return;
    }
    try {
      await provider.updateMyProfile({'city': selected.trim()});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Match location updated to ${selected.trim()} — showing nearby players first!',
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
  }

  void _openQuickPhotoSheet(BuildContext context, AppProvider provider) {
    final palette = AppPalette.of(context);
    final initial = [...(provider.currentUser?.photos ?? <String>[])];
    List<String> working = initial;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
                const SizedBox(height: 16),
                PhotoPickerStrip(
                  photos: working,
                  onChanged: (next) => setSheetState(() => working = next),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      try {
                        await provider.updateMyProfile({'photos': working});
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
                        }
                      }
                    },
                    child: const Text('Save Photos'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AppProvider provider,
  ) async {
    final palette = AppPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Account?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        content: Text(
          'This permanently deletes your AfterPhive profile, hobbies, swipes, and 1-on-1 chats. This action cannot be undone.',
          style: TextStyle(fontSize: 14, color: palette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: palette.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        await provider.deleteAccount();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);
    final me = provider.currentUser;
    if (me == null) return const SizedBox.shrink();

    final groupCount =
        provider.myConversations.where((c) => c.isGroup).length;
    final themeIdx = provider.themeMode == ThemeMode.light
        ? 0
        : (provider.themeMode == ThemeMode.dark ? 1 : 2);

    return SafeArea(
      bottom: false,
      child: ListView(
        cacheExtent: 900,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          // Top Header Row: "Profile" + Inline "Edit" button for Profile info
          Row(
            children: [
              Expanded(
                child: Text(
                  'Profile',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Edit profile details',
                child: InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onTap: () => _openEditProfile(context),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minHeight: 48, minWidth: 76),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(color: palette.hairline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: palette.textPrimary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Edit',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 1. Spontaneous "Free Tonight?" 1-Tap Live Flare Card (top of Profile for instant 5 PM access; auto-expires 11 PM local!)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: me.isFreeTonight ? palette.brandSoft : palette.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: me.isFreeTonight
                    ? AppColors.brand.withValues(alpha: 0.45)
                    : palette.hairline,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: me.isFreeTonight ? AppColors.brand : palette.subtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.bolt_rounded,
                    color:
                        me.isFreeTonight ? Colors.white : palette.textSecondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Free Tonight Flare',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        me.isFreeTonight
                            ? '${me.freeTonightText} · Auto-clears at 11 PM'
                            : 'Boost your card to local players looking for a game tonight.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: me.isFreeTonight
                              ? palette.brandOnSurface
                              : palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                MergeSemantics(
                  child: Semantics(
                    label: 'Free Tonight Flare',
                    toggled: me.isFreeTonight,
                    child: Switch(
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      activeTrackColor: AppColors.brand,
                      value: me.isFreeTonight,
                      onChanged: (val) async {
                        if (me.isGuest) {
                          showGuestUpgradeSheet(
                            context,
                            actionLabel: 'post a Free Tonight flare',
                          );
                          return;
                        }
                        try {
                          await provider.toggleFreeTonightFlare(
                            active: val,
                            activity:
                                me.hobbies.isNotEmpty ? me.hobbies.first : null,
                          );
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                          }
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          if (me.isGuest) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.brandSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.brand.withValues(alpha: 0.35),
                ),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.brand,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Browsing as Guest',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sign in with Google or Email to unlock matching & squads while keeping your hobbies.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => showGuestUpgradeSheet(
                        context,
                        actionLabel: 'save your profile & match',
                      ),
                      child: const Text('Save Account / Sign In'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 1. Profile Identity, Show-Up Reliability & Bio Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.hairline),
              boxShadow: palette.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Update profile photo',
                      child: GestureDetector(
                        onTap: () => _openQuickPhotoSheet(context, provider),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            UserAvatar(
                              name: me.name,
                              seed: me.id + me.name,
                              preferredHex: me.avatarColor,
                              photoUrl: me.primaryPhoto,
                              size: 68,
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.brand,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.card,
                                    width: 2,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 15,
                                color: palette.textSecondary,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  me.cleanLocationLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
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
                                  color: me.verifiedMeetupsCount > 0
                                      ? palette.emeraldSoft
                                      : palette.subtle,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      me.verifiedMeetupsCount > 0
                                          ? Icons.verified_rounded
                                          : Icons.spa_outlined,
                                      size: 13,
                                      color: me.verifiedMeetupsCount > 0
                                          ? palette.emeraldOnSurface
                                          : palette.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        me.reliabilityLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: me.verifiedMeetupsCount > 0
                                              ? palette.emeraldOnSurface
                                              : palette.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.subtle,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  me.skillLevel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (me.bio.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Bio',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    me.bio.trim(),
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.42,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
                if (me.availability.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: me.availability
                        .map(
                          (s) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.subtle,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              s,
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. Dedicated Selected Interests Section with Its Own Edit Button
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Interests',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.emeraldSoft,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              '${me.hobbies.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: palette.emeraldOnSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'Edit selected interests',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(100),
                        onTap: () => _openEditInterests(context),
                        child: ConstrainedBox(
                          constraints:
                              const BoxConstraints(minHeight: 48, minWidth: 72),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: palette.subtle,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.edit_outlined,
                                  size: 14,
                                  color: palette.textPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Edit',
                                  style: TextStyle(
                                    fontSize: 12.8,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (me.hobbies.isEmpty)
                  Text(
                    'No interests selected yet — tap Edit to add your sports & hobbies.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: palette.textSecondary,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: me.hobbies
                        .map((h) => HobbyPill(label: h, isShared: true))
                        .toList(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 4. Dedicated 1-Tap Match Location Switcher Card
          Semantics(
            button: true,
            label: 'Match location ${me.city}. Tap to change city',
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _changeMatchLocation(context, provider, me.city),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.hairline),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.brandSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.brand,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Match Location · ${me.cleanLocationLabel}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Change your city or neighborhood anytime to match locally.',
                            style: TextStyle(
                              fontSize: 12.3,
                              height: 1.35,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: palette.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 5. Appearance (Light / True Dark / System) Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Appearance',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedControlBar(
                  labels: const ['Light', 'Dark', 'System'],
                  selectedIndex: themeIdx,
                  onChanged: (idx) {
                    final mode = idx == 0
                        ? ThemeMode.light
                        : (idx == 1 ? ThemeMode.dark : ThemeMode.system);
                    provider.setThemeMode(mode);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 6. Clean 3-Column Metrics Card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.hairline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _metric('${me.hobbies.length}', 'Interests', palette),
                ),
                Container(width: 1, height: 32, color: palette.hairline),
                Expanded(
                  child: _metric('${provider.matches.length}', 'Matches', palette),
                ),
                Container(width: 1, height: 32, color: palette.hairline),
                Expanded(
                  child: _metric('$groupCount', 'Squads', palette),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 7. Account & Membership Card (with Sign Out + Self-Serve Delete Account)
          Container(
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.hairline),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.verified_outlined,
                    color: AppColors.matchGreen,
                  ),
                  title: Text(
                    'AfterPhive Free Member',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '10 daily likes (${provider.dailyLikesRemaining} left · resets 5:00 PM) · Free invites & squads',
                    style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
                  ),
                ),
                Divider(height: 1, indent: 52, color: palette.hairline),
                ListTile(
                  minVerticalPadding: 14,
                  leading: Icon(
                    Icons.logout_rounded,
                    color: palette.textPrimary,
                  ),
                  title: Text(
                    'Sign Out',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: palette.textPrimary,
                    ),
                  ),
                  onTap: provider.logout,
                ),
                if (!me.isGuest) ...[
                  Divider(height: 1, indent: 52, color: palette.hairline),
                  ListTile(
                    minVerticalPadding: 14,
                    leading: Icon(
                      Icons.delete_forever_outlined,
                      color: palette.dangerOnSurface,
                    ),
                    title: Text(
                      'Delete Account',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: palette.dangerOnSurface,
                      ),
                    ),
                    onTap: () => _confirmDeleteAccount(context, provider),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String value, String label, AppPalette palette) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: palette.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
