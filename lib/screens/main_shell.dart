import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/match_celebration_dialog.dart';
import '../provider/app_provider.dart';
import '../theme/app_theme.dart';
import 'chat_room_screen.dart';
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
  bool _showingMatchDialog = false;
  bool _showingNotifPrimer = false;
  bool _handlingDeepLink = false;

  static const List<Widget> _pages = [
    DiscoverScreen(),
    GroupsScreen(),
    ChatsScreen(),
    ProfileScreen(),
  ];

  void _checkQueuedModals(AppProvider provider) {
    final me = provider.currentUser;
    if (me == null || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;

    // 0. Incoming Game Pass Deep Link (`afterphive://plan/<short_code>` or `/plan/<short_code>`)
    final pendingCode = provider.pendingGamePassShortCode;
    if (pendingCode != null && !_handlingDeepLink) {
      _handlingDeepLink = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _handlingDeepLink = false;
          return;
        }
        final code = provider.takePendingGamePassShortCode();
        if (code != null && code.isNotEmpty) {
          try {
            final passData = await provider.api.fetchGamePass(code);
            final convId = (passData['conversation_id'] ?? '').toString();
            if (mounted && convId.isNotEmpty) {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatRoomScreen(
                    conversationId: convId,
                    fallbackTitle:
                        (passData['group_title'] ?? 'Game Pass').toString(),
                    fallbackEmoji: (passData['emoji'] ?? '🏸').toString(),
                  ),
                ),
              );
              if (mounted) {
                provider.loadConversations();
                provider.loadPublicGroups();
              }
            }
          } catch (_) {}
        }
        _handlingDeepLink = false;
      });
      return;
    }

    // 1. FIFO Match Celebration Queue — never drops matches on rapid swipes!
    final nextMatch = provider.nextQueuedMatchCelebration;
    if (nextMatch != null && !_showingMatchDialog) {
      _showingMatchDialog = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
          _showingMatchDialog = false;
          return;
        }
        provider.popQueuedMatchCelebration();
        final partner = nextMatch.partner;
        final convId = nextMatch.conversationId;
        if (partner != null && convId != null && convId.isNotEmpty) {
          await showDialog<void>(
            context: context,
            builder: (_) => MatchCelebrationDialog(
              me: me,
              partner: partner,
              sharedHobbies: nextMatch.sharedHobbies,
              onOpenChat: (icebreaker) {
                if (!mounted) return;
                Navigator.of(context)
                    .push(
                  MaterialPageRoute(
                    builder: (_) => ChatRoomScreen(
                      conversationId: convId,
                      fallbackTitle: partner.name,
                      fallbackEmoji: partner.avatarEmoji,
                      initialIcebreaker: icebreaker,
                    ),
                  ),
                )
                    .then((_) {
                  if (mounted) {
                    provider.loadConversations();
                    provider.loadLikesYouAndMatches();
                  }
                });
              },
            ),
          );
        }
        _showingMatchDialog = false;
        if (mounted) {
          _checkQueuedModals(context.read<AppProvider>());
        }
      });
      return;
    }

    // 2. Deferred Notification Value Primer — shown only after first Like/Match/Squad Join!
    if (provider.shouldShowNotificationPrimer &&
        !_showingNotifPrimer &&
        !_showingMatchDialog) {
      _showingNotifPrimer = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
          _showingNotifPrimer = false;
          return;
        }
        final enable = await showNotificationPrimerSheet(context);
        if (mounted) {
          await context
              .read<AppProvider>()
              .completeNotificationPrimer(enableAlerts: enable);
        }
        _showingNotifPrimer = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);
    _checkQueuedModals(provider);

    final likesCount = provider.likesYou.length;
    final squadInvitesCount = provider.pendingGroupInvites.length;
    final unreadMessagesBadge = provider.totalMessagesBadgeCount;
    final showSyncStrip = provider.isReconnectingBannerVisible ||
        provider.pendingOfflineActionsCount > 0;

    // Clamp ONLY bottom-nav label scale at 1.35x so 4 tabs never clip at 1.55x–2.0x accessibility scale
    final clampedNavScaler =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) {
          HapticFeedback.selectionClick();
          ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
          setState(() => _index = 0);
        }
      },
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: Column(
          children: [
            if (showSyncStrip)
              SafeArea(
                bottom: false,
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  color: palette.brandSoft,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.brandOnSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          provider.pendingOfflineActionsCount > 0
                              ? 'Offline mode · ${provider.pendingOfflineActionsCount} action(s) queued to sync'
                              : 'Syncing live evening games...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.brandOnSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(index: _index, children: _pages),
            ),
          ],
        ),
        bottomNavigationBar: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: clampedNavScaler),
          child: Container(
            decoration: BoxDecoration(
              color: palette.card,
              border: Border(top: BorderSide(color: palette.hairline)),
            ),
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 62),
                child: Row(
                  children: [
                    _tabItem(
                      idx: 0,
                      icon: Icons.explore_outlined,
                      activeIcon: Icons.explore_rounded,
                      label: 'Discover',
                      badgeCount: likesCount,
                      palette: palette,
                    ),
                    _tabItem(
                      idx: 1,
                      icon: Icons.groups_2_outlined,
                      activeIcon: Icons.groups_2_rounded,
                      label: 'Squads',
                      badgeCount: squadInvitesCount,
                      palette: palette,
                    ),
                    _tabItem(
                      idx: 2,
                      icon: Icons.chat_bubble_outline_rounded,
                      activeIcon: Icons.chat_bubble_rounded,
                      label: 'Messages',
                      badgeCount: unreadMessagesBadge,
                      palette: palette,
                    ),
                    _tabItem(
                      idx: 3,
                      icon: Icons.person_outline_rounded,
                      activeIcon: Icons.person_rounded,
                      label: 'Profile',
                      palette: palette,
                    ),
                  ],
                ),
              ),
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
    required AppPalette palette,
    int badgeCount = 0,
  }) {
    final active = _index == idx;
    final color = active ? palette.brandOnSurface : palette.textTertiary;

    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: badgeCount > 0 ? '$label, $badgeCount notifications' : label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            if (_index != idx) {
              ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
            }
            setState(() => _index = idx);
            final provider = context.read<AppProvider>();
            if (idx == 1) {
              provider.loadPublicGroups();
              provider.loadPendingGroupInvites();
            }
            if (idx == 2) {
              provider.loadConversations();
              provider.loadLikesYouAndMatches();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge(
                  isLabelVisible: badgeCount > 0,
                  backgroundColor: AppColors.brand,
                  label: Text(
                    badgeCount > 99 ? '99+' : '$badgeCount',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
