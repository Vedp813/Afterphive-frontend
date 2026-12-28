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
    final matches = provider.matches;
    final allConvs = provider.myConversations;

    // Active conversations = group squads OR 1-on-1 chats with at least 1 message
    final activeConvs =
        allConvs.where((c) => c.isGroup || c.hasMessages).toList();
    final directActive = activeConvs.where((c) => !c.isGroup).toList();
    final groupActive = activeConvs.where((c) => c.isGroup).toList();

    final messagedPartnerIds = directActive
        .where((c) => c.partner != null)
        .map((c) => c.partner!.id)
        .toSet();

    // 0-message matches live in Hinge's collapsible "Start the chat" vertical section!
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

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: Text(
                'Messages',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: SegmentedControlBar(
                labels: [
                  'All (${activeConvs.length + newMatches.length})',
                  'Direct (${directActive.length + newMatches.length})',
                  'Groups (${groupActive.length})',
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
                    ? _buildEmptyState(context, provider)
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 28),
                        children: [
                          // 1. Hinge-Style Collapsible "Start the chat" Vertical Section
                          if (showStartChatSection) ...[
                            InkWell(
                              onTap: () => setState(
                                () => _startChatExpanded = !_startChatExpanded,
                              ),
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 8, 16, 8),
                                child: Row(
                                  children: [
                                    const Text(
                                      'Start the chat',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.brandSoft,
                                        borderRadius:
                                            BorderRadius.circular(100),
                                      ),
                                      child: Text(
                                        '${newMatches.length}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.brand,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(
                                      _startChatExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      size: 20,
                                      color: AppColors.textSecondary,
                                    ),
                                  ],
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
                                    ),
                                    if (idx < newMatches.length - 1)
                                      const Divider(
                                        height: 1,
                                        indent: 86,
                                        endIndent: 20,
                                      ),
                                  ],
                                );
                              }),
                            if (filteredActive.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 6),
                                child: Divider(height: 1),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 6, 20, 4),
                                child: Row(
                                  children: [
                                    const Text(
                                      'Active chats',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textSecondary,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${filteredActive.length}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],

                          // 2. Active Conversations List
                          ...List.generate(filteredActive.length, (idx) {
                            return Column(
                              children: [
                                _buildCleanChatRow(
                                  context,
                                  filteredActive[idx],
                                  provider,
                                ),
                                if (idx < filteredActive.length - 1)
                                  const Divider(
                                    height: 1,
                                    indent: 86,
                                    endIndent: 20,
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
  ) {
    final p = match.partner;
    final topHobby = match.sharedHobbies.isNotEmpty
        ? match.sharedHobbies.first
        : (p.hobbies.isNotEmpty ? p.hobbies.first : '');

    return InkWell(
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (topHobby.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.matchGreenSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            topHobby,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.matchGreen,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                      ],
                      const Expanded(
                        child: Text(
                          'New match · Break the ice',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.2,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: AppColors.brandSoft,
                borderRadius: BorderRadius.circular(100),
              ),
              child: const Text(
                'Start chat',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brand,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCleanChatRow(
    BuildContext context,
    ConversationItem conv,
    AppProvider provider,
  ) {
    return InkWell(
      onTap: () async {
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
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatTime(conv.lastMessageAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (conv.hobby.isNotEmpty || conv.isGroup) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: conv.isGroup
                                ? AppColors.surfaceSubtle
                                : AppColors.matchGreenSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            conv.isGroup
                                ? 'Group · ${conv.memberCount}'
                                : conv.hobby,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: conv.isGroup
                                  ? AppColors.textSecondary
                                  : AppColors.matchGreen,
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
                          style: const TextStyle(
                            fontSize: 13.8,
                            color: AppColors.textSecondary,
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
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, AppProvider provider) {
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
          decoration: const BoxDecoration(
            color: AppColors.surfaceSubtle,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.chat_bubble_outline_rounded,
            color: AppColors.textSecondary,
            size: 24,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          provider.isGuest
              ? 'Sign in to unlock messaging'
              : 'No conversations yet',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          provider.isGuest
              ? 'Create a free account or continue with Google to match and chat — your selected hobbies stay saved!'
              : 'Match with people who share your interests or join a local group squad to start chatting.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            height: 1.4,
            color: AppColors.textSecondary,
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
