import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../component/city_picker_sheet.dart';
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
  bool _showAllInvites = false;
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    final provider = context.read<AppProvider>();
    provider.loadPublicGroups(
      hobby: _hobbyFilter,
      query: _searchCtrl.text,
    );
    provider.loadTonightBeacons();
    provider.loadPendingGroupInvites();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 320), () {
      if (mounted) {
        context.read<AppProvider>().loadPublicGroups(
              hobby: _hobbyFilter,
              query: _searchCtrl.text,
            );
      }
    });
  }

  Future<void> _handleBeaconTap(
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

  void _openCreateGroupSheet() {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      showGuestUpgradeSheet(
        context,
        actionLabel: 'create & join group squads',
      );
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
      builder: (_) => _CreateGroupSheet(
        onCreated: (created, invitedCount) {
          if (!mounted) return;
          if (invitedCount > 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Squad created! Sent opt-in invite(s) to $invitedCount match(es).',
                ),
              ),
            );
          }
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChatRoomScreen(
                conversationId: created.id,
                initialConversation: created,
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
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final filterBarHeight = (36.0 + 16.0 * textScale).clamp(48.0, 74.0);
    final beaconListHeight = (126.0 + 62.0 * textScale).clamp(182.0, 272.0);
    final searchQuery = _searchCtrl.text.trim().toLowerCase();

    final groups = provider.publicGroups.where((g) {
      if (_hobbyFilter != 'All' &&
          !g.hobby.toLowerCase().contains(_hobbyFilter.toLowerCase())) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final hay =
            '${g.title} ${g.hobby} ${g.city} ${g.venueName} ${g.description}'
                .toLowerCase();
        if (!hay.contains(searchQuery)) return false;
      }
      return true;
    }).toList();

    final pendingInvites = provider.pendingGroupInvites;
    final beacons = provider.tonightBeacons;
    final myHobbies = provider.currentUser?.hobbies ?? [];
    final filters = <String>{
      'All',
      ...myHobbies,
      'Badminton',
      'Evening Walk',
      'Pickleball',
      'Football',
      'Board Games',
    }.toList();

    final showBeacons =
        beacons.isNotEmpty && _hobbyFilter == 'All' && searchQuery.isEmpty;

    return Scaffold(
      backgroundColor: palette.canvas,
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Create a new squad',
        backgroundColor: AppColors.brand,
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
        child: RefreshIndicator(
          color: AppColors.brand,
          onRefresh: () async {
            await Future.wait([
              provider.loadPublicGroups(
                hobby: _hobbyFilter,
                query: _searchCtrl.text,
              ),
              provider.loadTonightBeacons(),
              provider.loadPendingGroupInvites(),
            ]);
          },
          child: ListView(
            cacheExtent: 800,
            // 120dp bottom padding guarantees + New Group FAB NEVER overlaps the bottom card!
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                child: Text(
                  'Squads',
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Open local hobby groups & evening court slots near you',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _refresh(),
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search badminton, walk, venue, neighborhood...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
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
              const SizedBox(height: 8),

              // >= 48x48dp accessible filter chips (including 2-char custom hobbies like "F1")
              SizedBox(
                height: filterBarHeight,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final f = filters[idx];
                    final active = _hobbyFilter == f;
                    return Semantics(
                      button: true,
                      selected: active,
                      excludeSemantics: true,
                      label: f == 'All' ? 'All Squads' : '$f Squads',
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(100),
                          onTap: () {
                            setState(() => _hobbyFilter = f);
                            _refresh();
                          },
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    active ? palette.textPrimary : palette.card,
                                borderRadius: BorderRadius.circular(100),
                                border: active
                                    ? null
                                    : Border.all(color: palette.hairline),
                              ),
                              child: Text(
                                f == 'All' ? 'All Squads' : f,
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
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // 1. "Happening Tonight (5–10 PM)" Live Beacons Top Rail (Section 3.1)
              if (showBeacons) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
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
                      Expanded(
                        child: Text(
                          'Happening Tonight · Open Court Spots',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: beaconListHeight,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: beacons.take(6).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, idx) => _buildTonightBeaconCard(
                      context,
                      beacons[idx],
                      palette,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // 2. Pending Opt-In Squad Invites Section (bounded preview so 100+ invites never bury Squads)
              if (pendingInvites.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Pending Squad Invites (${pendingInvites.length})',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      if (pendingInvites.length > 2)
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => setState(
                            () => _showAllInvites = !_showAllInvites,
                          ),
                          child: Text(
                            _showAllInvites
                                ? 'Show fewer'
                                : 'View all (${pendingInvites.length})',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.brandOnSurface,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                ...pendingInvites
                    .take(_showAllInvites ? 25 : 2)
                    .map(
                      (inv) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: _buildPendingInviteCard(
                          context,
                          inv,
                          provider,
                          palette,
                        ),
                      ),
                    ),
                const SizedBox(height: 6),
              ],

              // 3. Squad Cards (virtualized direct ListView items)
              if (groups.isEmpty)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
                  child: Center(
                    child: Text(
                      'No squads match this filter yet.\nTap "+ New Group" to start one!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.textSecondary),
                    ),
                  ),
                )
              else
                ...List.generate(groups.length, (idx) {
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      0,
                      20,
                      idx == groups.length - 1 ? 0 : 14,
                    ),
                    child: _buildResponsiveSquadCard(
                      context,
                      groups[idx],
                      provider,
                      palette,
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingInviteCard(
    BuildContext context,
    GroupInviteItem inv,
    AppProvider provider,
    AppPalette palette,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.brandSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${inv.inviterName} invited you to join',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.brandOnSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            inv.groupTitle,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${inv.hobby} · ${inv.city} · ${inv.memberCount}/${inv.maxMembers} spots',
            style: TextStyle(fontSize: 13, color: palette.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              Semantics(
                button: true,
                label: 'Decline invite to ${inv.groupTitle}',
                child: OutlinedButton(
                  onPressed: () async {
                    try {
                      await provider.respondToSquadInvite(
                        inv.id,
                        accept: false,
                      );
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString())),
                        );
                      }
                    }
                  },
                  child: const Text('Decline'),
                ),
              ),
              Semantics(
                button: true,
                label: 'Accept invite to ${inv.groupTitle}',
                child: FilledButton(
                  onPressed: () async {
                    try {
                      final joined = await provider.respondToSquadInvite(
                        inv.id,
                        accept: true,
                      );
                      if (joined != null && context.mounted) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatRoomScreen(
                              conversationId: joined.id,
                              initialConversation: joined,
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
                  child: const Text('Accept Squad Invite'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTonightBeaconCard(
    BuildContext context,
    TonightBeacon b,
    AppPalette palette,
  ) {
    return Container(
      width: 268,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.livePulse.withValues(alpha: 0.4),
        ),
        boxShadow: palette.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: palette.liveSoft,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    '${b.spotsLeft} spot${b.spotsLeft == 1 ? "" : "s"} left',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: palette.liveOnSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    b.liveWhenText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            b.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '📍 ${b.venueName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: palette.textSecondary,
            ),
          ),
          const Spacer(),
          Semantics(
            button: true,
            label: b.isRsvped
                ? 'Open chat for ${b.title}'
                : 'Request spot for ${b.title} at ${b.venueName}',
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(88, 48),
                  backgroundColor:
                      b.isRsvped ? AppColors.matchGreen : AppColors.brand,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => _handleBeaconTap(context, b),
                child: Text(
                  b.isRsvped
                      ? 'Going · Open Chat'
                      : 'Request Spot (${b.rsvpCount}/${b.maxSpots})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 1.55x–2.0x Font-Scale Proof Squad Card:
  /// - Schedule + Venue never truncates off PM or @ Venue.
  /// - Capacity lives in a dedicated pill ('6 / 18 spots').
  /// - Footer switches to vertical full-width button when `textScale > 1.25` — ZERO button spill outside card!
  /// - Exposes in-situ Google Play UGC `Report Squad` overflow menu.
  Widget _buildResponsiveSquadCard(
    BuildContext context,
    ConversationItem group,
    AppProvider provider,
    AppPalette palette,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final scheduleText = group.liveScheduleLabel;
    final venueText = group.venueName.trim();

    Future<void> handlePrimaryTap() async {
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
    }

    final previewMembers = group.membersPreview.take(4).toList();
    final avatarStack = SizedBox(
      height: 30,
      width: (previewMembers.length * 20.0) + 12,
      child: Stack(
        children: List.generate(previewMembers.length, (i) {
          final m = previewMembers[i];
          return Positioned(
            left: i * 19.0,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: palette.card, width: 2),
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
        }),
      ),
    );

    final capacityBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.subtle,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${group.memberCount} / ${group.maxMembers} spots',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: palette.textSecondary,
        ),
      ),
    );

    final ctaButton = Semantics(
      button: true,
      label: group.isMember
          ? 'Open ${group.title} squad chat'
          : 'Join ${group.title} (${group.memberCount} of ${group.maxMembers} spots filled)',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 118),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor:
                group.isMember ? palette.subtle : AppColors.brand,
            foregroundColor:
                group.isMember ? palette.textPrimary : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: handlePrimaryTap,
          child: Text(
            group.isMember ? 'Open Chat' : 'Join Group',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.hairline),
        boxShadow: palette.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Hobby + UGC Safety Menu Row
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    HobbyPill(
                      label: group.hobby,
                      isShared: group.matchesMyHobby,
                      compact: true,
                    ),
                    if (group.distanceLabel.isNotEmpty)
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
                          group.distanceLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'Report ${group.title}',
                child: IconButton(
                  tooltip: 'Report Squad',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: palette.textTertiary,
                    size: 20,
                  ),
                  onPressed: () async {
                    final reason = await showUgcReportReasonSheet(
                      context,
                      title: 'Report "${group.title}"',
                    );
                    if (reason != null && context.mounted) {
                      await provider.reportGroupSquad(group.id, reason: reason);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Squad reported and hidden from your feed.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Title + City Row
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
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      group.city,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Wrapping Live Schedule & Venue Row (NEVER truncates off PM or @ Venue!)
          if (scheduleText.isNotEmpty || venueText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: palette.brandSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (scheduleText.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14.5,
                          color: palette.brandOnSurface,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            scheduleText,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: palette.brandOnSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (venueText.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 14.5,
                          color: palette.brandOnSurface,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            venueText,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],

          if (group.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              group.description,
              style: TextStyle(
                fontSize: 13.8,
                height: 1.42,
                color: palette.textSecondary,
              ),
            ),
          ],

          const SizedBox(height: 14),
          Divider(height: 1, color: palette.hairline),
          const SizedBox(height: 12),

          // Font-Scale Proof Responsive Footer (Blueprint 6.3)
          LayoutBuilder(
            builder: (context, constraints) {
              if (textScale > 1.25 || constraints.maxWidth < 330) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (previewMembers.isNotEmpty) avatarStack,
                        capacityBadge,
                      ],
                    ),
                    const SizedBox(height: 12),
                    ctaButton,
                  ],
                );
              }

              return Row(
                children: [
                  if (previewMembers.isNotEmpty) ...[
                    avatarStack,
                    const SizedBox(width: 8),
                  ],
                  Flexible(child: capacityBadge),
                  const SizedBox(width: 12),
                  ctaButton,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CreateGroupSheet extends StatefulWidget {
  final void Function(ConversationItem created, int invitedCount) onCreated;

  const _CreateGroupSheet({required this.onCreated});

  @override
  State<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<_CreateGroupSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  late final TextEditingController _hobbyCtrl;
  final TextEditingController _venueCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  late String _selectedCity;
  DateTime _selectedDateTime = StructuredSchedulePicker.defaultEveningSlot();
  String _recurrenceRule = 'Weekdays';
  int _visibilityIdx = 0; // 0 = Public, 1 = Private
  int _maxSpots = 16;
  bool _submitting = false;
  String? _error;
  final Set<String> _selectedBuddyIds = <String>{};

  @override
  void initState() {
    super.initState();
    final me = context.read<AppProvider>().currentUser;
    final myHobbies = me?.hobbies ?? const <String>[];
    _hobbyCtrl = TextEditingController(
      text: myHobbies.isNotEmpty ? myHobbies.first : 'Badminton',
    );
    _selectedCity = (me?.city.isNotEmpty == true) ? me!.city : 'Bengaluru';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _hobbyCtrl.dispose();
    _venueCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_titleCtrl.text.trim().length < 2 || _hobbyCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter a squad name and activity.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final provider = context.read<AppProvider>();
    try {
      final startsAtIso = _selectedDateTime.toUtc().toIso8601String();
      final created = await provider.createNewGroup(
        title: _titleCtrl.text.trim(),
        hobby: provider.catalog.normalizeHobby(_hobbyCtrl.text.trim()),
        city: _selectedCity,
        description: _descCtrl.text.trim(),
        startsAt: startsAtIso,
        recurrenceRule: _recurrenceRule,
        venueName: _venueCtrl.text.trim(),
        isPublic: _visibilityIdx == 0,
        maxMembers: _maxSpots,
        memberIds: _selectedBuddyIds.toList(),
      );
      if (!mounted) return;
      final invitedCount = _selectedBuddyIds.length;
      Navigator.pop(context);
      widget.onCreated(created, invitedCount);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final provider = context.watch<AppProvider>();
    final myHobbies = provider.currentUser?.hobbies ?? const <String>[];
    final mutualMatches = provider.matches;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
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
              'Create a Squad',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedControlBar(
              labels: const ['Public Squad', 'Private Friends'],
              selectedIndex: _visibilityIdx,
              onChanged: (i) => setState(() => _visibilityIdx = i),
            ),
            const SizedBox(height: 8),
            Text(
              _visibilityIdx == 0
                  ? 'Local players interested in this activity can discover and join.'
                  : 'Invite-only squad for you and your accepted mutual matches.',
              style: TextStyle(
                fontSize: 12.5,
                color: palette.textSecondary,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.dangerSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.dangerOnSurface,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _titleCtrl,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Squad name (e.g. Indiranagar Badminton Doubles)',
                counterText: '',
                prefixIcon: Icon(Icons.groups_2_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _hobbyCtrl,
              maxLength: 50,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Sport or hobby',
                counterText: '',
                prefixIcon: Icon(Icons.sports_tennis_rounded),
              ),
            ),
            if (myHobbies.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: myHobbies.take(5).map((h) {
                  return HobbyPill(
                    label: h,
                    compact: true,
                    isSelected:
                        _hobbyCtrl.text.toLowerCase() == h.toLowerCase(),
                    onTap: () => setState(() => _hobbyCtrl.text = h),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 12),
            Semantics(
              button: true,
              excludeSemantics: true,
              label: 'Squad city $_selectedCity. Tap to change city',
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final picked = await showCityPickerSheet(
                    context,
                    currentCity: _selectedCity,
                  );
                  if (picked != null &&
                      picked.trim().isNotEmpty &&
                      mounted) {
                    setState(() => _selectedCity = picked.trim());
                  }
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: palette.subtle,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_city_rounded,
                          size: 20,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _selectedCity,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          'Change',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: palette.brandOnSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _venueCtrl,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Venue / Court / Park (e.g. Smash Arena Court 2)',
                counterText: '',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 16),
            StructuredSchedulePicker(
              selectedDateTime: _selectedDateTime,
              onDateTimeChanged: (dt) => setState(() => _selectedDateTime = dt),
              showRecurrence: true,
              recurrenceRule: _recurrenceRule,
              onRecurrenceChanged: (rec) =>
                  setState(() => _recurrenceRule = rec),
            ),
            const SizedBox(height: 14),
            Text(
              'Squad Capacity',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [4, 8, 12, 16, 24].map((cap) {
                final active = _maxSpots == cap;
                return ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: ChoiceChip(
                    label: Text('$cap spots'),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: AppColors.brand,
                    backgroundColor: palette.subtle,
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : palette.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _maxSpots = cap),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 2,
              maxLength: 300,
              decoration: const InputDecoration(
                hintText:
                    'Short note (e.g. Intermediate doubles, we split courts!)',
              ),
            ),
            if (mutualMatches.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Send opt-in squad invites to mutual matches',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: mutualMatches.map((m) {
                  final active = _selectedBuddyIds.contains(m.partner.id);
                  return ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: FilterChip(
                      label: Text(
                        m.partner.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: AppColors.brand,
                      backgroundColor: palette.subtle,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : palette.textPrimary,
                      ),
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _selectedBuddyIds.add(m.partner.id);
                          } else {
                            _selectedBuddyIds.remove(m.partner.id);
                          }
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Creating...' : 'Create Squad'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
