import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../models/models.dart';
import '../provider/app_provider.dart';
import '../theme/app_theme.dart';
import 'chat_room_screen.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  int _tabIndex = 0; // 0 = All, 1 = Direct, 2 = Groups
  bool _startChatExpanded = true;

  String _formatTime(String iso) {
    if (iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return DateFormat.jm().format(dt);
    }
    return DateFormat.MMMd().format(dt);
  }

  Future<void> _openMatchChat(
    BuildContext context,
    AppProvider provider,
    MatchItem match,
  ) async {
    final p = match.partner;
    String convId = match.conversationId;
    if (convId.isEmpty) {
      try {
        final conv = await provider.api.startDirectChat(p.id);
        convId = conv.id;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
        return;
      }
    }
    await provider.markConversationAsRead(convId);
    if (context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            conversationId: convId,
            fallbackTitle: p.name,
            fallbackEmoji: p.avatarEmoji,
          ),
        ),
      );
      await Future.wait([
        provider.loadLikesYouAndMatches(),
        provider.loadConversations(),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);
    final matches = provider.matches;
    final allConvs = provider.myConversations;

    final activeConvs =
        allConvs.where((c) => c.isGroup || c.hasMessages).toList();
    final directActive = activeConvs.where((c) => !c.isGroup).toList();
    final groupActive = activeConvs.where((c) => c.isGroup).toList();

    final messagedPartnerIds = directActive
        .where((c) => c.partner != null)
        .map((c) => c.partner!.id)
        .toSet();

    final newMatches = matches
        .where(
          (m) => !m.hasMessages && !messagedPartnerIds.contains(m.partner.id),
        )
        .toList();

    final showStartChatSection = _tabIndex != 2 && newMatches.isNotEmpty;
    final filteredActive = _tabIndex == 0
        ? activeConvs
        : _tabIndex == 1
            ? directActive
            : groupActive;

    final nothingToShow = !showStartChatSection && filteredActive.isEmpty;
    final totalUnread =
        allConvs.fold<int>(0, (sum, c) => sum + c.unreadCount);
    final totalUnreadLabel =
        totalUnread > 99 ? '99+' : '$totalUnread';

    return Scaffold(
      backgroundColor: palette.card,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'Messages',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  if (totalUnread > 0) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brand,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        totalUnreadLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: SegmentedControlBar(
                labels: [
                  'All (${activeConvs.length + newMatches.length})',
                  'Direct (${directActive.length + newMatches.length})',
                  'Squads (${groupActive.length})',
                ],
                selectedIndex: _tabIndex,
                onChanged: (idx) => setState(() => _tabIndex = idx),
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                color: AppColors.brand,
                onRefresh: () async {
                  await Future.wait([
                    provider.loadLikesYouAndMatches(),
                    provider.loadConversations(),
                  ]);
                },
                child: nothingToShow
                    ? _buildEmptyState(context, provider, palette)
                    : ListView(
                        cacheExtent: 800,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 28),
                        children: [
                          if (showStartChatSection) ...[
                            Semantics(
                              button: true,
                              toggled: _startChatExpanded,
                              label:
                                  'Start the chat, ${newMatches.length} new matches',
                              child: InkWell(
                                onTap: () => setState(
                                  () =>
                                      _startChatExpanded = !_startChatExpanded,
                                ),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 48),
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(20, 8, 16, 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  'Start the chat',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: palette.textPrimary,
                                                    letterSpacing: -0.1,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: palette.brandSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    100,
                                                  ),
                                                ),
                                                child: Text(
                                                  '${newMatches.length}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        palette.brandOnSurface,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          _startChatExpanded
                                              ? Icons.keyboard_arrow_up_rounded
                                              : Icons
                                                  .keyboard_arrow_down_rounded,
                                          size: 20,
                                          color: palette.textSecondary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_startChatExpanded)
                              ...List.generate(newMatches.length, (idx) {
                                return Column(
                                  children: [
                                    _buildStartChatRow(
                                      context,
                                      newMatches[idx],
                                      provider,
                                      palette,
                                    ),
                                    if (idx < newMatches.length - 1)
                                      Divider(
                                        height: 1,
                                        indent: 86,
                                        endIndent: 20,
                                        color: palette.hairline,
                                      ),
                                  ],
                                );
                              }),
                            if (filteredActive.isNotEmpty) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child:
                                    Divider(height: 1, color: palette.hairline),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 6, 20, 4),
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Active chats',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: palette.textSecondary,
                                          letterSpacing: -0.1,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${filteredActive.length}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],

                          ...List.generate(filteredActive.length, (idx) {
                            return Column(
                              children: [
                                _buildCleanChatRow(
                                  context,
                                  filteredActive[idx],
                                  provider,
                                  palette,
                                ),
                                if (idx < filteredActive.length - 1)
                                  Divider(
                                    height: 1,
                                    indent: 86,
                                    endIndent: 20,
                                    color: palette.hairline,
                                  ),
                              ],
                            );
                          }),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartChatRow(
    BuildContext context,
    MatchItem match,
    AppProvider provider,
    AppPalette palette,
  ) {
    final p = match.partner;
    final topHobby = match.sharedHobbies.isNotEmpty
        ? match.sharedHobbies.first
        : (p.hobbies.isNotEmpty ? p.hobbies.first : '');

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final showCompactStartPill = screenWidth <= 380 || textScale > 1.25;

    return Semantics(
      button: true,
      label: 'Start chat with ${p.name}',
      child: InkWell(
        onTap: () => _openMatchChat(context, provider, match),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              UserAvatar(
                name: p.name,
                seed: p.id + p.name,
                preferredHex: p.avatarColor,
                photoUrl: p.primaryPhoto,
                size: 52,
                showOnlineDot: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (topHobby.isNotEmpty) ...[
                          Flexible(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 110),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.emeraldSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  topHobby,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: palette.emeraldOnSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                        ],
                        Expanded(
                          child: Text(
                            'New match · Break the ice',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.2,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: showCompactStartPill ? 9 : 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: palette.brandSoft,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: showCompactStartPill
                    ? Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: palette.brandOnSurface,
                      )
                    : Text(
                        'Start chat',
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
    );
  }

  Widget _buildCleanChatRow(
    BuildContext context,
    ConversationItem conv,
    AppProvider provider,
    AppPalette palette,
  ) {
    final hasUnread = conv.unreadCount > 0;
    final unreadText = conv.unreadCount > 99 ? '99+' : '${conv.unreadCount}';
    return Semantics(
      button: true,
      label: hasUnread
          ? 'Open chat with ${conv.title}, $unreadText unread messages'
          : 'Open chat with ${conv.title}',
      child: InkWell(
        onTap: () async {
          await provider.markConversationAsRead(conv.id);
          if (!context.mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChatRoomScreen(
                conversationId: conv.id,
                initialConversation: conv,
              ),
            ),
          );
          provider.loadConversations();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          child: Row(
            children: [
              UserAvatar(
                name: conv.title,
                seed: (conv.partner?.id ?? conv.id) + conv.title,
                preferredHex: conv.partner?.avatarColor,
                photoUrl: conv.partner?.primaryPhoto,
                size: 52,
                isGroup: conv.isGroup,
                hobbyForGroup: conv.hobby,
                showOnlineDot: !conv.isGroup,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conv.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight:
                                  hasUnread ? FontWeight.w800 : FontWeight.w700,
                              color: palette.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _formatTime(conv.lastMessageAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w400,
                              color: hasUnread
                                  ? palette.brandOnSurface
                                  : palette.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (conv.hobby.isNotEmpty || conv.isGroup) ...[
                          Flexible(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 104),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: conv.isGroup
                                      ? palette.subtle
                                      : palette.emeraldSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  conv.isGroup
                                      ? 'Squad · ${conv.memberCount}'
                                      : conv.hobby,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: conv.isGroup
                                        ? palette.textSecondary
                                        : palette.emeraldOnSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                        ],
                        Expanded(
                          child: Text(
                            conv.lastMessageText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.8,
                              fontWeight:
                                  hasUnread ? FontWeight.w600 : FontWeight.w400,
                              color: hasUnread
                                  ? palette.textPrimary
                                  : palette.textSecondary,
                            ),
                          ),
                        ),
                        if (hasUnread) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brand,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              unreadText,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    AppProvider provider,
    AppPalette palette,
  ) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: palette.subtle,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.chat_bubble_outline_rounded,
            color: palette.textSecondary,
            size: 24,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          provider.isGuest
              ? 'Sign in to unlock messaging'
              : 'No conversations yet',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          provider.isGuest
              ? 'Create a free account or continue with Google to match and chat — your selected hobbies stay saved!'
              : 'Match with people who share your interests or join a local squad to start planning evening games.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.4,
            color: palette.textSecondary,
          ),
        ),
        if (provider.isGuest) ...[
          const SizedBox(height: 16),
          Center(
            child: ElevatedButton.icon(
              onPressed: () => showGuestUpgradeSheet(
                context,
                actionLabel: 'message hobby buddies',
              ),
              icon: const Icon(
                Icons.verified_user_outlined,
                size: 18,
              ),
              label: const Text('Sign In / Save Account'),
            ),
          ),
        ],
      ],
    );
  }
}
