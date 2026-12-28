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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final matches = provider.matches;
    final allConvs = provider.myConversations;
    final filtered = _tabIndex == 0
        ? allConvs
        : _tabIndex == 1
            ? allConvs.where((c) => !c.isGroup).toList()
            : allConvs.where((c) => c.isGroup).toList();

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

            // Bumble / Instagram DM Story-Ring Matches Row
            if (matches.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Text(
                  'Matches',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              SizedBox(
                height: 88,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (_, idx) {
                    final m = matches[idx];
                    final p = m.partner;
                    return GestureDetector(
                      onTap: () async {
                        String convId = m.conversationId;
                        if (convId.isEmpty) {
                          final conv =
                              await provider.api.startDirectChat(p.id);
                          convId = conv.id;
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
                          provider.loadConversations();
                        }
                      },
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          children: [
                            UserAvatar(
                              name: p.name,
                              seed: p.id + p.name,
                              preferredHex: p.avatarColor,
                              photoUrl: p.primaryPhoto,
                              size: 52,
                              showStoryRing: true,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              p.name.split(' ').first,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 12),
            ],

            // Clean Apple Segmented Control
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: SegmentedControlBar(
                labels: [
                  'All (${allConvs.length})',
                  'Direct (${allConvs.where((c) => !c.isGroup).length})',
                  'Groups (${allConvs.where((c) => c.isGroup).length})',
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
                child: filtered.isEmpty
                    ? ListView(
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
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(
                          height: 1,
                          indent: 84,
                          endIndent: 20,
                        ),
                        itemBuilder: (_, idx) =>
                            _buildCleanChatRow(context, filtered[idx], provider),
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
}
