import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../provider/app_provider.dart';
import '../theme/app_theme.dart';
import 'onboarding_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _openServerDialog(BuildContext context, AppProvider provider) {
    final ctrl = TextEditingController(text: provider.apiBaseUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Server Endpoint',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'https://afterphive-backend.onrender.com/api/v1',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await provider.setCustomServerUrl('');
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Reset'),
          ),
          ElevatedButton(
            onPressed: () async {
              await provider.setCustomServerUrl(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final me = provider.currentUser;
    if (me == null) return const SizedBox.shrink();

    final groupCount =
        provider.myConversations.where((c) => c.isGroup).length;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          Row(
            children: [
              const Text(
                'Profile',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const OnboardingScreen(isEditing: true),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text(
                  'Edit',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Clean Profile Summary Card (Airbnb / Strava style)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.hairline),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatar(
                      name: me.name,
                      seed: me.id + me.name,
                      preferredHex: me.avatarColor,
                      size: 66,
                      showOnlineDot: true,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.name,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  me.city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              me.skillLevel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                Text(
                  me.bio.isNotEmpty
                      ? me.bio
                      : 'Tap Edit to share what sports, walks, or hobbies you enjoy after 5 PM.',
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.42,
                    color: AppColors.textPrimary,
                  ),
                ),

                const SizedBox(height: 16),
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

          // Clean 3-Column Metrics Card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _metric('${me.hobbies.length}', 'Interests'),
                ),
                Container(width: 1, height: 32, color: AppColors.hairline),
                Expanded(
                  child: _metric('${provider.matches.length}', 'Matches'),
                ),
                Container(width: 1, height: 32, color: AppColors.hairline),
                Expanded(
                  child: _metric('$groupCount', 'Groups'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Settings Group
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.tune_rounded,
                    color: AppColors.textPrimary,
                  ),
                  title: const Text(
                    'Edit Interests & Availability',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const OnboardingScreen(isEditing: true),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 52),
                ListTile(
                  leading: const Icon(
                    Icons.verified_outlined,
                    color: AppColors.matchGreen,
                  ),
                  title: const Text(
                    'AfterPhive Free Member',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  subtitle: const Text(
                    'Unlimited swipes, undo, likes inbox & group squads',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
                const Divider(height: 1, indent: 52),
                ListTile(
                  leading: const Icon(
                    Icons.settings_ethernet_rounded,
                    color: AppColors.textSecondary,
                  ),
                  title: const Text(
                    'Server Endpoint',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  subtitle: Text(
                    provider.apiBaseUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openServerDialog(context, provider),
                ),
                const Divider(height: 1, indent: 52),
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.danger,
                  ),
                  title: const Text(
                    'Sign Out',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: AppColors.danger,
                    ),
                  ),
                  onTap: provider.logout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
