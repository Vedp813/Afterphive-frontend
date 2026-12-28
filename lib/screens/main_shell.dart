import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../provider/app_provider.dart';
import '../theme/app_theme.dart';
import 'chats_screen.dart';
import 'discover_screen.dart';
import 'groups_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const List<Widget> _pages = [
    DiscoverScreen(),
    GroupsScreen(),
    ChatsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final likesCount = provider.likesYou.length;
    final activeConvs = provider.myConversations
        .where((c) => c.isGroup || c.hasMessages)
        .toList();
    final messagedPartnerIds = activeConvs
        .where((c) => !c.isGroup && c.partner != null)
        .map((c) => c.partner!.id)
        .toSet();
    final unmessagedMatchesCount = provider.matches
        .where(
          (m) => !m.hasMessages && !messagedPartnerIds.contains(m.partner.id),
        )
        .length;
    final chatsCount = activeConvs.length + unmessagedMatchesCount;

    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                _tabItem(
                  idx: 0,
                  icon: Icons.explore_outlined,
                  activeIcon: Icons.explore_rounded,
                  label: 'Discover',
                  badgeCount: likesCount,
                ),
                _tabItem(
                  idx: 1,
                  icon: Icons.groups_2_outlined,
                  activeIcon: Icons.groups_2_rounded,
                  label: 'Squads',
                ),
                _tabItem(
                  idx: 2,
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: 'Messages',
                  badgeCount: chatsCount,
                ),
                _tabItem(
                  idx: 3,
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabItem({
    required int idx,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    int badgeCount = 0,
  }) {
    final active = _index == idx;
    final color = active ? AppColors.brand : AppColors.textTertiary;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _index = idx);
          final provider = context.read<AppProvider>();
          if (idx == 1) provider.loadPublicGroups();
          if (idx == 2) {
            provider.loadConversations();
            provider.loadLikesYouAndMatches();
          }
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: badgeCount > 0,
              backgroundColor: AppColors.brand,
              label: Text(
                '$badgeCount',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Icon(
                active ? activeIcon : icon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
