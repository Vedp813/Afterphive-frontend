import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../models/models.dart';
import '../provider/app_provider.dart';
import '../theme/app_theme.dart';
import 'chat_room_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  String _hobbyFilter = 'All';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    context.read<AppProvider>().loadPublicGroups(
          hobby: _hobbyFilter,
          query: _searchCtrl.text,
        );
  }

  void _openCreateGroupSheet() {
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      showGuestUpgradeSheet(
        context,
        actionLabel: 'create & join group squads',
      );
      return;
    }
    final me = provider.currentUser;
    final myHobbies = me?.hobbies ?? [];
    final titleCtrl = TextEditingController();
    final hobbyCtrl = TextEditingController(
      text: myHobbies.isNotEmpty ? myHobbies.first : 'Badminton',
    );
    final cityCtrl = TextEditingController(text: me?.city ?? 'Bengaluru');
    final descCtrl = TextEditingController();
    final sessionCtrl = TextEditingController(text: 'Today · 6:30 PM');
    int visibilityIdx = 0; // 0 = Public, 1 = Private
    final selectedBuddyIds = <String>{};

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
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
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
                const Text(
                  'Create a Group',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 14),

                SegmentedControlBar(
                  labels: const ['Public Squad', 'Private Friends'],
                  selectedIndex: visibilityIdx,
                  onChanged: (i) => setSheetState(() => visibilityIdx = i),
                ),
                const SizedBox(height: 8),
                Text(
                  visibilityIdx == 0
                      ? 'Anyone interested in this activity can discover and join.'
                      : 'Invite-only group chat for you and your matched buddies.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Group name (e.g. Indiranagar Badminton Doubles)',
                    prefixIcon: Icon(Icons.groups_2_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hobbyCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Sport or hobby',
                    prefixIcon: Icon(Icons.sports_tennis_rounded),
                  ),
                ),
                if (myHobbies.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: myHobbies.take(5).map((h) {
                      return HobbyPill(
                        label: h,
                        compact: true,
                        isSelected: hobbyCtrl.text.toLowerCase() ==
                            h.toLowerCase(),
                        onTap: () =>
                            setSheetState(() => hobbyCtrl.text = h),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cityCtrl,
                        decoration:
                            const InputDecoration(hintText: 'Neighborhood'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: sessionCtrl,
                        decoration:
                            const InputDecoration(hintText: 'Next meetup time'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Short description (optional)',
                  ),
                ),

                if (provider.matches.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Add matched buddies',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: provider.matches.map((m) {
                      final active = selectedBuddyIds.contains(m.partner.id);
                      return FilterChip(
                        label: Text(m.partner.name),
                        selected: active,
                        showCheckmark: false,
                        selectedColor: AppColors.textPrimary,
                        backgroundColor: AppColors.surfaceSubtle,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: active
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                        onSelected: (v) {
                          setSheetState(() {
                            if (v) {
                              selectedBuddyIds.add(m.partner.id);
                            } else {
                              selectedBuddyIds.remove(m.partner.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (titleCtrl.text.trim().length < 2 ||
                          hobbyCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Please enter a group name and activity.'),
                          ),
                        );
                        return;
                      }
                      try {
                        final created = await provider.createNewGroup(
                          title: titleCtrl.text.trim(),
                          hobby: hobbyCtrl.text.trim(),
                          city: cityCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          nextSessionText: sessionCtrl.text.trim(),
                          isPublic: visibilityIdx == 0,
                          memberIds: selectedBuddyIds.toList(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatRoomScreen(
                                conversationId: created.id,
                                initialConversation: created,
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
                        }
                      }
                    },
                    child: const Text('Create Group'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final groups = provider.publicGroups;
    final myHobbies = provider.currentUser?.hobbies ?? [];
    final filters = <String>{
      'All',
      ...myHobbies,
      'Badminton',
      'Evening Walk',
      'Football',
      'Board Games',
    }.toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.textPrimary,
        foregroundColor: Colors.white,
        elevation: 3,
        onPressed: _openCreateGroupSheet,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text(
          'New Group',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 2),
              child: Text(
                'Squads',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Open local hobby groups & evening games near you',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Clean Apple/Airbnb Search Input
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _searchCtrl,
                onSubmitted: (_) => _refresh(),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search badminton, walk, neighborhood...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                            _refresh();
                          },
                          icon: const Icon(Icons.cancel_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Clean Filter Chips
            SizedBox(
              height: 36,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final f = filters[idx];
                  final active = _hobbyFilter == f;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _hobbyFilter = f);
                      _refresh();
                    },
                    child: Container(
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
                      child: Text(
                        f == 'All' ? 'All Groups' : f,
                        style: TextStyle(
                          fontSize: 12.8,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color:
                              active ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            Expanded(
              child: RefreshIndicator(
                color: AppColors.brand,
                onRefresh: () => provider.loadPublicGroups(
                  hobby: _hobbyFilter,
                  query: _searchCtrl.text,
                ),
                child: groups.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 80),
                          Center(
                            child: Text(
                              'No groups match this filter yet.\nTap "+ New Group" to start one!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                        itemCount: groups.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 14),
                        itemBuilder: (_, idx) =>
                            _buildLumaGroupCard(context, groups[idx], provider),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLumaGroupCard(
    BuildContext context,
    ConversationItem group,
    AppProvider provider,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Metadata Row (Luma / Meetup style)
          Row(
            children: [
              HobbyPill(
                label: group.hobby,
                isShared: group.matchesMyHobby,
                compact: true,
              ),
              if (group.nextSessionText.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      group.nextSessionText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brand,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(
                name: group.title,
                seed: group.id,
                size: 46,
                isGroup: true,
                hobbyForGroup: group.hobby,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${group.city}${group.distanceLabel.isNotEmpty ? " · ${group.distanceLabel}" : ""} · ${group.memberCount}/${group.maxMembers} members',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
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

          if (group.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              group.description,
              style: const TextStyle(
                fontSize: 13.8,
                height: 1.42,
                color: AppColors.textSecondary,
              ),
            ),
          ],

          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Overlapping Member Stack + Action Pill
          Row(
            children: [
              SizedBox(
                height: 30,
                width: (group.membersPreview.take(4).length * 22.0) + 12,
                child: Stack(
                  children: List.generate(
                    group.membersPreview.take(4).length,
                    (i) {
                      final m = group.membersPreview[i];
                      return Positioned(
                        left: i * 20.0,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.surface,
                              width: 2,
                            ),
                          ),
                          child: UserAvatar(
                            name: m.name,
                            seed: m.id + m.name,
                            preferredHex: m.avatarColor,
                            photoUrl: m.primaryPhoto,
                            size: 26,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Text(
                '${group.memberCount} members',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: group.isMember
                      ? AppColors.surfaceSubtle
                      : AppColors.brand,
                  foregroundColor: group.isMember
                      ? AppColors.textPrimary
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
                onPressed: () async {
                  if (provider.isGuest) {
                    final upgraded = await showGuestUpgradeSheet(
                      context,
                      actionLabel: 'join & chat in group squads',
                    );
                    if (!upgraded || !context.mounted) return;
                  }
                  ConversationItem target = group;
                  if (!group.isMember) {
                    try {
                      target = await provider.joinPublicSquad(group.id);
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
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatRoomScreen(
                          conversationId: target.id,
                          initialConversation: target,
                        ),
                      ),
                    );
                  }
                },
                child: Text(
                  group.isMember ? 'Open Chat' : 'Join Group',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
