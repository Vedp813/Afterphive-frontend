import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../config.dart';
import '../models/models.dart';
import '../provider/app_provider.dart';
import '../service/api_service.dart';
import '../service/notification_service.dart';
import '../service/ws_client.dart';
import '../theme/app_theme.dart';

class ChatRoomScreen extends StatefulWidget {
  final String conversationId;
  final ConversationItem? initialConversation;
  final String? fallbackTitle;
  final String? fallbackEmoji;
  final String? initialIcebreaker;

  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    this.initialConversation,
    this.fallbackTitle,
    this.fallbackEmoji,
    this.initialIcebreaker,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  ConversationItem? _conv;
  List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _hasInputText = false;
  String? _typingName;
  Timer? _typingClearTimer;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final RealtimeChatSocket _socket = RealtimeChatSocket();
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    NotificationService.activeConversationId = widget.conversationId;
    _conv = widget.initialConversation;
    _msgCtrl.addListener(() {
      final has = _msgCtrl.text.trim().isNotEmpty;
      if (has != _hasInputText && mounted) {
        setState(() => _hasInputText = has);
      }
      if (has && _socket.isConnected) {
        final now = DateTime.now();
        if (now.difference(_lastTypingSent).inMilliseconds > 1800) {
          _lastTypingSent = now;
          _socket.sendJson(const {'action': 'typing'});
        }
      }
    });
    // Defer provider state mutations until after frame 1 build completes!
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          context
              .read<AppProvider>()
              .markConversationAsRead(widget.conversationId),
        );
      }
    });
    _initRoom();
  }

  @override
  void dispose() {
    if (NotificationService.activeConversationId == widget.conversationId) {
      NotificationService.activeConversationId = null;
    }
    _typingClearTimer?.cancel();
    _pollTimer?.cancel();
    _pollTimer = null;
    unawaited(_socket.close());
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  static bool _messagesDiffer(List<ChatMessage> a, List<ChatMessage> b) {
    if (a.length != b.length) return true;
    for (int i = 0; i < a.length; i++) {
      final ma = a[i];
      final mb = b[i];
      if (ma.id != mb.id ||
          ma.isPendingSync != mb.isPendingSync ||
          ma.text != mb.text) {
        return true;
      }
      final pa = ma.plan;
      final pb = mb.plan;
      if ((pa == null) != (pb == null)) return true;
      if (pa != null && pb != null) {
        if (pa.rsvpUserIds.length != pb.rsvpUserIds.length ||
            pa.waitlistUserIds.length != pb.waitlistUserIds.length ||
            pa.vouchedUserIds.length != pb.vouchedUserIds.length ||
            pa.vouchedByUserIds.length != pb.vouchedByUserIds.length) {
          return true;
        }
      }
    }
    return false;
  }

  List<ChatMessage> _mergeWithPendingOffline(List<ChatMessage> serverMsgs) {
    final pending = _messages.where((m) => m.isPendingSync).toList();
    if (pending.isEmpty) return serverMsgs;
    final syncedClientIds = serverMsgs
        .map((m) => m.clientMessageId ?? m.id)
        .where((s) => s.isNotEmpty)
        .toSet();
    final stillPending =
        pending.where((p) => !syncedClientIds.contains(p.id)).toList();
    if (stillPending.isEmpty) return serverMsgs;
    return [...serverMsgs, ...stillPending];
  }

  Future<void> _initRoom() async {
    final provider = context.read<AppProvider>();

    try {
      final results = await Future.wait([
        provider.api.fetchConversationDetail(widget.conversationId),
        provider.api.fetchMessages(widget.conversationId),
      ]);
      if (!mounted) return;
      setState(() {
        _conv = results[0] as ConversationItem;
        _messages = results[1] as List<ChatMessage>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }

    if (!mounted) return;
    final initialIce = widget.initialIcebreaker?.trim();
    if (initialIce != null && initialIce.isNotEmpty) {
      unawaited(_sendText(initialIce));
    }

    final token = provider.api.accessToken;
    if (token != null && token.isNotEmpty) {
      final wsRoot = wsRootFromApiBase(provider.api.baseUrl);
      final wsUrl =
          '$wsRoot/ws/chat/${widget.conversationId}?token=${Uri.encodeQueryComponent(token)}';
      await _socket.connect(wsUrl: wsUrl, onEvent: _onSocketEvent);
    }

    if (!mounted) {
      unawaited(_socket.close());
      return;
    }

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      try {
        final latest =
            await provider.api.fetchMessages(widget.conversationId);
        if (!mounted) {
          timer.cancel();
          return;
        }
        final merged = _mergeWithPendingOffline(latest);
        if (_messagesDiffer(_messages, merged)) {
          setState(() => _messages = merged);
        }
      } catch (_) {}
    });
  }

  void _onSocketEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['event'];
    final data = event['data'];
    if (data is! Map<String, dynamic>) return;

    if (type == 'typing') {
      final uid = data['user_id']?.toString() ?? '';
      final myId = context.read<AppProvider>().currentUser?.id ?? '';
      if (uid.isNotEmpty && uid != myId) {
        _typingClearTimer?.cancel();
        setState(() => _typingName = (data['user_name'] ?? 'Buddy').toString());
        _typingClearTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _typingName = null);
        });
      }
      return;
    }

    if (type == 'message_created') {
      final msg = ChatMessage.fromJson(data);
      if (!_messages.any((m) => m.id == msg.id)) {
        setState(() {
          _typingName = null;
          _messages = [..._messages, msg];
        });
        _scrollToNewest();
        unawaited(
          context
              .read<AppProvider>()
              .markConversationAsRead(widget.conversationId),
        );
      }
    } else if (type == 'message_updated') {
      final updated = ChatMessage.fromJson(data);
      setState(() {
        _messages =
            _messages.map((m) => m.id == updated.id ? updated : m).toList();
      });
    }
  }

  /// With `reverse: true` ListView, offset `0.0` IS the bottom/newest message!
  /// When the IME keyboard opens, Flutter keeps `0.0` anchored automatically above the keyboard.
  void _scrollToNewest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendText([String? preset]) async {
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      await showGuestUpgradeSheet(
        context,
        actionLabel: 'send chat messages',
      );
      return;
    }
    final text = (preset ?? _msgCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    if (preset == null) _msgCtrl.clear();

    final clientMsgId =
        'cmsg_${DateTime.now().microsecondsSinceEpoch}_${text.hashCode.abs()}';

    setState(() => _sending = true);
    try {
      final msg = await provider.api.sendTextMessage(
        widget.conversationId,
        text,
        clientMessageId: clientMsgId,
      );
      if (mounted && !_messages.any((m) => m.id == msg.id)) {
        setState(() => _messages = [..._messages, msg]);
        _scrollToNewest();
      }
    } on ApiException catch (e) {
      if (e.isOffline && provider.currentUser != null) {
        final me = provider.currentUser!;
        final queued = ChatMessage(
          id: clientMsgId,
          conversationId: widget.conversationId,
          senderId: me.id,
          senderName: me.name,
          senderEmoji: me.avatarEmoji,
          messageType: 'text',
          text: text,
          createdAt: DateTime.now().toUtc().toIso8601String(),
          isPendingSync: true,
        );
        await provider.enqueueOfflineMessage(
          conversationId: widget.conversationId,
          text: text,
          clientMessageId: clientMsgId,
        );
        if (mounted) {
          setState(() => _messages = [..._messages, queued]);
          _scrollToNewest();
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleRsvp(ChatMessage msg) async {
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      await showGuestUpgradeSheet(
        context,
        actionLabel: 'RSVP to meetup plans',
      );
      return;
    }
    try {
      HapticFeedback.lightImpact();
      final updated = await provider.api
          .togglePlanRsvp(widget.conversationId, msg.id);
      if (mounted) {
        setState(() {
          _messages =
              _messages.map((m) => m.id == updated.id ? updated : m).toList();
        });
      }
    } on ApiException catch (e) {
      if (e.isOffline) {
        await provider.enqueueOfflineRsvp(
          conversationId: widget.conversationId,
          messageId: msg.id,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('RSVP queued offline — will sync automatically.'),
            ),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  /// Viral "Fill the Court" Shareable Game Pass Card Sheet (`3.3`)
  void _openShareGamePassSheet(ChatMessage msg) {
    final plan = msg.plan;
    if (plan == null) return;
    final palette = AppPalette.of(context);
    final shareUrl = plan.shareUrl.isNotEmpty
        ? plan.shareUrl
        : '$publicShareBaseUrl/plan/${plan.shortCode}';
    final spotsLine = plan.maxSpots != null
        ? '${plan.rsvpUserIds.length}/${plan.maxSpots} Filled${plan.isFull ? " (Waitlist Open)" : " — ${plan.maxSpots! - plan.rsvpUserIds.length} Spot(s) Left!"}'
        : '${plan.rsvpUserIds.length} Going — Open Drop-In';
    final shareText =
        '${plan.emoji} ${plan.title}\n🗓️ ${plan.liveWhenText}\n📍 ${plan.locationText}\n🔥 $spotsLine\nJoin us on AfterPhive: $shareUrl';

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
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
              // Dark Game Pass Ticket Preview
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.darkSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.brand.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'AFTERPHIVE GAME PASS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Color(0xFFFF8566),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.livePulse.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            plan.hobby,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF4ADE80),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      plan.title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '🗓️ ${plan.liveWhenText}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFE5E7EB),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '📍 ${plan.locationText}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brand.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        spotsLine,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFF8A6B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: shareText));
                    HapticFeedback.mediumImpact();
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Game Pass invite & link copied — paste to WhatsApp or Instagram!',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const Text('Copy Game Pass for WhatsApp / IG'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Anti-Flake Post-Game 'GG' Show-Up Vouch Sheet (`3.2`)
  void _openVouchAttendanceSheet(ChatMessage msg) {
    final plan = msg.plan;
    if (plan == null) return;
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    final myId = provider.currentUser?.id ?? '';

    // Build attendee display map from conversation previews + messages
    final nameById = <String, String>{};
    if (provider.currentUser != null) {
      nameById[provider.currentUser!.id] = '${provider.currentUser!.name} (You)';
    }
    if (_conv?.partner != null) {
      nameById[_conv!.partner!.id] = _conv!.partner!.name;
    }
    for (final u in (_conv?.membersPreview ?? const <UserProfile>[])) {
      nameById.putIfAbsent(u.id, () => u.name);
    }
    for (final m in _messages) {
      if (m.senderId.isNotEmpty && m.senderName.isNotEmpty) {
        nameById.putIfAbsent(m.senderId, () => m.senderName);
      }
    }

    final candidates =
        plan.rsvpUserIds.where((id) => id != myId).toList();
    final selected = <String>{...candidates};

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
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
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
                  'Did this game happen? Award GG!',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap everyone who showed up to "${plan.title}" to award +1 Show-Up Streak.',
                  style: TextStyle(fontSize: 13.5, color: palette.textSecondary),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: candidates.map((uid) {
                    final active = selected.contains(uid);
                    final label = nameById[uid] ?? 'Squad Player';
                    return ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: FilterChip(
                        label: Text(label),
                        selected: active,
                        showCheckmark: true,
                        checkmarkColor: Colors.white,
                        selectedColor: AppColors.matchGreen,
                        backgroundColor: palette.subtle,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : palette.textPrimary,
                        ),
                        onSelected: (val) {
                          setSheetState(() {
                            if (val) {
                              selected.add(uid);
                            } else {
                              selected.remove(uid);
                            }
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.matchGreen,
                    ),
                    onPressed: selected.isEmpty
                        ? null
                        : () async {
                            try {
                              final updated =
                                  await provider.api.vouchPlanAttendance(
                                conversationId: widget.conversationId,
                                messageId: msg.id,
                                attendedUserIds: selected.toList(),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                setState(() {
                                  _messages = _messages
                                      .map(
                                        (m) =>
                                            m.id == updated.id ? updated : m,
                                      )
                                      .toList();
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'GG awarded! +1 Show-Up Streak recorded.',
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
                    icon: const Icon(Icons.verified_rounded, size: 18),
                    label: const Text('Award +1 Show-Up Streak'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Google Play UGC In-Situ Moderation Sheet for any message or sender in Public Squads & Direct Chats (`2.1 #1`)
  void _openMessageModerationSheet(ChatMessage msg, String myId) {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    final isMine = msg.senderId == myId;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.copy_rounded, color: palette.textPrimary),
                title: Text(
                  'Copy Message Text',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: msg.text));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied to clipboard.')),
                    );
                  }
                },
              ),
              if (!isMine) ...[
                ListTile(
                  leading: Icon(
                    Icons.flag_outlined,
                    color: palette.dangerOnSurface,
                  ),
                  title: Text(
                    'Report Message',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.dangerOnSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Confidentially report & immediately hide this message',
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final reason = await showUgcReportReasonSheet(
                      context,
                      title: 'Report Message from ${msg.senderName}',
                    );
                    if (reason != null && mounted) {
                      setState(() {
                        _messages =
                            _messages.where((m) => m.id != msg.id).toList();
                      });
                      try {
                        await provider.api.reportContent(
                          targetType: 'message',
                          targetId: msg.id,
                          targetUserId: msg.senderId,
                          conversationId: widget.conversationId,
                          reason: reason,
                        );
                      } catch (_) {}
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Message reported and hidden from chat.'),
                          ),
                        );
                      }
                    }
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.block_rounded,
                    color: palette.dangerOnSurface,
                  ),
                  title: Text(
                    'Block ${msg.senderName}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: palette.dangerOnSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Hide all messages from ${msg.senderName} across AfterPhive',
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    setState(() {
                      _messages = _messages
                          .where((m) => m.senderId != msg.senderId)
                          .toList();
                    });
                    await provider.blockBuddy(msg.senderId);
                    if (mounted) {
                      if (_conv?.isGroup != true) {
                        Navigator.pop(context);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${msg.senderName} blocked and hidden.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openProposePlanSheet() {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    if (provider.isGuest) {
      showGuestUpgradeSheet(
        context,
        actionLabel: 'propose meetup plans',
      );
      return;
    }
    final isGroup = _conv?.isGroup == true;
    final defaultHobby = (_conv?.hobby.isNotEmpty == true)
        ? _conv!.hobby
        : (provider.currentUser?.hobbies.firstOrNull ?? 'Badminton');
    final defaultVenue = (_conv?.venueName.isNotEmpty == true)
        ? _conv!.venueName
        : '${(_conv?.city ?? "Local").split("·").last.trim()} Court / Park';

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ProposePlanSheet(
        conversationId: widget.conversationId,
        isGroup: isGroup,
        defaultHobby: defaultHobby,
        defaultVenue: defaultVenue,
        onCreated: (created) {
          if (mounted && !_messages.any((m) => m.id == created.id)) {
            setState(() => _messages = [..._messages, created]);
            _scrollToNewest();
          }
        },
      ),
    );
  }

  void _openInviteBuddiesSheet() {
    final palette = AppPalette.of(context);
    final provider = context.read<AppProvider>();
    final existingIds = (_conv?.memberIds ?? []).toSet();
    final inviteCandidates = provider.matches
        .where((m) => !existingIds.contains(m.partner.id))
        .toList();

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Invite Mutual Matches',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sends an opt-in Squad Invite — buddies choose whether to join.',
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
              const SizedBox(height: 12),
              if (inviteCandidates.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No un-invited mutual matches yet. Match with hobby buddies on Discover first!',
                    style: TextStyle(color: palette.textSecondary),
                  ),
                )
              else
                ...inviteCandidates.map(
                  (m) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: UserAvatar(
                      name: m.partner.name,
                      seed: m.partner.id + m.partner.name,
                      preferredHex: m.partner.avatarColor,
                      photoUrl: m.partner.primaryPhoto,
                      size: 44,
                    ),
                    title: Text(
                      m.partner.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      m.partner.cleanLocationLabel,
                      style: TextStyle(color: palette.textSecondary),
                    ),
                    trailing: OutlinedButton(
                      onPressed: () async {
                        try {
                          final updated = await provider.api.inviteToGroup(
                            widget.conversationId,
                            [m.partner.id],
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            setState(() => _conv = updated);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Sent Squad Invite to ${m.partner.name}!',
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
                      child: const Text('Invite'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final palette = AppPalette.of(context);
    final myId = provider.currentUser?.id ?? '';
    final title = _conv?.title ?? widget.fallbackTitle ?? 'Chat';
    final isGroup = _conv?.isGroup == true;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final responsiveToolbarHeight =
        (42.0 + 22.0 * textScale).clamp(56.0, 92.0);

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        toolbarHeight: responsiveToolbarHeight,
        backgroundColor: palette.card,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: palette.hairline),
        ),
        title: Row(
          children: [
            UserAvatar(
              name: title,
              seed: (_conv?.partner?.id ?? widget.conversationId) + title,
              preferredHex: _conv?.partner?.avatarColor,
              photoUrl: _conv?.partner?.primaryPhoto,
              size: 38,
              isGroup: isGroup,
              hobbyForGroup: _conv?.hobby,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    isGroup
                        ? '${_conv!.memberCount} members · ${_conv!.hobby}'
                        : (_conv?.hobby.isNotEmpty == true
                            ? 'Matched on ${_conv!.hobby}'
                            : 'Active'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_conv != null && !provider.isGuest)
            PopupMenuButton<String>(
              tooltip: 'Notification Alerts',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              color: palette.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              icon: Icon(
                _conv!.notificationMode == 'muted'
                    ? Icons.notifications_off_outlined
                    : _conv!.notificationMode == 'all'
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_outlined,
                size: 21,
                color: _conv!.notificationMode == 'muted'
                    ? palette.textTertiary
                    : palette.textPrimary,
              ),
              onSelected: (mode) async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final updated =
                      await provider.api.setConversationNotificationMode(
                    widget.conversationId,
                    mode,
                  );
                  if (mounted) {
                    setState(() => _conv = updated);
                    final label = mode == 'muted'
                        ? 'Notifications muted'
                        : mode == 'all'
                            ? 'Notifying on all messages'
                            : 'Notifying on Meetup Plans & waitlist updates only';
                    messenger.showSnackBar(SnackBar(content: Text(label)));
                  }
                } catch (_) {}
              },
              itemBuilder: (_) => [
                if (isGroup)
                  CheckedPopupMenuItem(
                    value: 'plans_only',
                    checked: _conv!.notificationMode == 'plans_only',
                    child: const Text('Plans & Waitlist Only (Default)'),
                  ),
                CheckedPopupMenuItem(
                  value: 'all',
                  checked: _conv!.notificationMode == 'all',
                  child: const Text('All Messages'),
                ),
                CheckedPopupMenuItem(
                  value: 'muted',
                  checked: _conv!.notificationMode == 'muted',
                  child: const Text('Mute Alerts'),
                ),
              ],
            ),

          // Full Google Play UGC Moderation Overflow Menu (for BOTH Public Squads AND 1-on-1 Chats!)
          PopupMenuButton<String>(
            tooltip: 'Chat & Safety Options',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            color: palette.card,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (val) async {
              if (val == 'invite') {
                _openInviteBuddiesSheet();
              } else if (val == 'report_group' && isGroup) {
                final reason = await showUgcReportReasonSheet(
                  context,
                  title: 'Report "$title"',
                );
                if (reason != null && context.mounted) {
                  await provider.reportGroupSquad(
                    widget.conversationId,
                    reason: reason,
                  );
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Squad reported and hidden from your feed.'),
                      ),
                    );
                  }
                }
              } else if (val == 'leave' && isGroup) {
                await provider.leaveGroupSquad(widget.conversationId);
                if (context.mounted) Navigator.pop(context);
              } else if (val == 'block' && _conv?.partner != null) {
                await provider.blockBuddy(_conv!.partner!.id);
                if (context.mounted) Navigator.pop(context);
              } else if (val == 'report' && _conv?.partner != null) {
                final reason = await showUgcReportReasonSheet(
                  context,
                  title: 'Report ${_conv!.partner!.name}',
                );
                if (reason != null && context.mounted) {
                  await provider.reportUserProfile(
                    _conv!.partner!.id,
                    reason: reason,
                  );
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Report submitted.')),
                    );
                  }
                }
              }
            },
            itemBuilder: (_) => [
              if (isGroup)
                const PopupMenuItem(
                  value: 'invite',
                  child: Text('Invite Mutual Matches'),
                ),
              if (isGroup)
                PopupMenuItem(
                  value: 'report_group',
                  child: Text(
                    'Report Group',
                    style: TextStyle(color: palette.dangerOnSurface),
                  ),
                ),
              if (isGroup)
                const PopupMenuItem(
                  value: 'leave',
                  child: Text('Leave Group'),
                ),
              if (!isGroup && _conv?.partner != null)
                const PopupMenuItem(
                  value: 'report',
                  child: Text('Report User'),
                ),
              if (!isGroup && _conv?.partner != null)
                PopupMenuItem(
                  value: 'block',
                  child: Text(
                    'Block & Unmatch',
                    style: TextStyle(color: palette.dangerOnSurface),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          ChatMessage? latestPlanMsg;
          for (int i = _messages.length - 1; i >= 0; i--) {
            if (_messages[i].messageType == 'plan' &&
                _messages[i].plan != null) {
              latestPlanMsg = _messages[i];
              break;
            }
          }
          final hidePinnedForCompactIme =
              MediaQuery.viewInsetsOf(context).bottom > 0 &&
                  MediaQuery.sizeOf(context).height < 480;
          final showPinnedPlan =
              !_loading && latestPlanMsg != null && !hidePinnedForCompactIme;

          return Column(
            children: [
              if (showPinnedPlan)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                  decoration: BoxDecoration(
                    color: palette.brandSoft,
                    border: Border(
                      bottom: BorderSide(color: palette.hairline),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        size: 17,
                        color: palette.brandOnSurface,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${latestPlanMsg.plan!.liveWhenText} · ${latestPlanMsg.plan!.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      if (_conv?.isPublic != false)
                        Semantics(
                          container: true,
                          button: true,
                          label:
                              'Share Game Pass for ${latestPlanMsg.plan!.title}',
                          child: IconButton(
                            tooltip: 'Share Game Pass',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: () =>
                                _openShareGamePassSheet(latestPlanMsg!),
                            icon: Icon(
                              Icons.share_rounded,
                              size: 19,
                              color: palette.brandOnSurface,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: _loading
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.brand),
                      )
                    : _messages.isEmpty
                        ? _buildEmptyIcebreakers(palette)
                        : ListView.builder(
                            // `reverse: true` keeps newest messages pinned above the IME keyboard automatically!
                            reverse: true,
                            cacheExtent: 2200,
                            controller: _scrollCtrl,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                            itemCount: _messages.length,
                            itemBuilder: (_, idx) {
                              final msg = _messages[_messages.length - 1 - idx];
                              return _buildMessageItem(
                                msg,
                                myId,
                                isGroup,
                                palette,
                                hasPinnedPlanHeader: showPinnedPlan,
                              );
                            },
                          ),
              ),

          if (_typingName != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              color: palette.canvas,
              child: Text(
                '$_typingName is typing...',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: palette.textSecondary,
                ),
              ),
            ),

          // Accessible >= 48dp Message Composer Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              MediaQuery.paddingOf(context).bottom + 10,
            ),
            decoration: BoxDecoration(
              color: palette.card,
              border: Border(top: BorderSide(color: palette.hairline)),
            ),
            child: Row(
              children: [
                Semantics(
                  container: true,
                  button: true,
                  excludeSemantics: true,
                  label: 'Propose a meetup plan',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(100),
                    onTap: _openProposePlanSheet,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 64),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: palette.brandSoft,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 15,
                              color: palette.brandOnSurface,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Plan',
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
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendText(),
                    decoration: InputDecoration(
                      hintText: 'Message...',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(100),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(100),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(100),
                        borderSide: BorderSide(color: palette.border, width: 1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  enabled: _hasInputText && !_sending,
                  label: 'Send message',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: (!_hasInputText || _sending)
                        ? null
                        : () => _sendText(),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _hasInputText
                                ? AppColors.brand
                                : palette.subtle,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.arrow_upward_rounded,
                            color: _hasInputText
                                ? Colors.white
                                : palette.textTertiary,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
        },
      ),
    );
  }

  Widget _buildEmptyIcebreakers(AppPalette palette) {
    final hobby =
        (_conv?.hobby.isNotEmpty == true) ? _conv!.hobby : 'a session';
    final prompts = [
      'Hey! Down for $hobby after 6 PM this week?',
      'Free for an evening walk or game tonight?',
      'Where do you usually play?',
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: palette.brandSoft,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.waving_hand_rounded,
                color: AppColors.brand,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Start the conversation',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tap an opener below or drop a Meetup Plan card.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: palette.textSecondary),
            ),
            const SizedBox(height: 16),
            ...prompts.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  button: true,
                  label: p,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(100),
                    onTap: () => _sendText(p),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Container(
                        alignment: Alignment.center,
                        width: null,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: palette.hairline),
                        ),
                        child: Text(
                          p,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageItem(
    ChatMessage msg,
    String myId,
    bool isGroup,
    AppPalette palette, {
    bool hasPinnedPlanHeader = false,
  }) {
    if (msg.messageType == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Text(
            msg.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: palette.textTertiary,
            ),
          ),
        ),
      );
    }

    final isMine = msg.senderId == myId;
    final dt = DateTime.tryParse(msg.createdAt)?.toLocal();
    final timeLabel = msg.isPendingSync
        ? 'Sending offline...'
        : (dt != null ? DateFormat.jm().format(dt) : '');

    // Interactive Meetup Plan Card with Atomic Spot Caps, Viral Share Game Pass & Post-Game GG Vouch
    if (msg.messageType == 'plan' && msg.plan != null) {
      final plan = msg.plan!;
      final iAmGoing = plan.rsvpUserIds.contains(myId);
      final waitlistPos = plan.waitlistUserIds.indexOf(myId) + 1;
      final onWaitlist = waitlistPos > 0;
      final isFull = plan.isFull;
      final alreadyVouched = plan.vouchedByUserIds.contains(myId);
      final spotsText = plan.maxSpots != null
          ? '${plan.rsvpUserIds.length}/${plan.maxSpots} spots filled${plan.waitlistUserIds.isNotEmpty ? " · ${plan.waitlistUserIds.length} waitlisted" : ""}'
          : '${plan.rsvpUserIds.length} going · Open spots';

      return GestureDetector(
        onLongPress: () => _openMessageModerationSheet(msg, myId),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.hairline),
              boxShadow: palette.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.brandSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        HobbyIcons.forHobby(plan.hobby),
                        color: AppColors.brand,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.hobby.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: palette.brandOnSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            plan.title,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_conv?.isPublic != false)
                      Semantics(
                        button: true,
                        label: 'Share Game Pass for ${plan.title}',
                        child: IconButton(
                          tooltip: hasPinnedPlanHeader
                              ? 'Share Game Pass Card'
                              : 'Share Game Pass',
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: () => _openShareGamePassSheet(msg),
                          icon: Icon(
                            Icons.share_rounded,
                            size: 20,
                            color: palette.brandOnSurface,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        plan.liveWhenText,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        plan.locationText,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: palette.hairline),
                const SizedBox(height: 12),

                // 1.55x-proof Wrap Footer with >= 48dp touch targets!
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      spotsText,
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                        color: isFull && !iAmGoing
                            ? palette.brandOnSurface
                            : palette.textSecondary,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: iAmGoing
                                  ? palette.emeraldSoft
                                  : onWaitlist
                                      ? palette.indigoSoft
                                      : isFull
                                          ? palette.subtle
                                          : AppColors.brand,
                              foregroundColor: iAmGoing
                                  ? palette.emeraldOnSurface
                                  : onWaitlist
                                      ? palette.indigoOnSurface
                                      : isFull
                                          ? palette.textPrimary
                                          : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(100),
                              ),
                            ),
                            onPressed: () => _toggleRsvp(msg),
                            icon: Icon(
                              iAmGoing
                                  ? Icons.check_rounded
                                  : onWaitlist
                                      ? Icons.hourglass_top_rounded
                                      : isFull
                                          ? Icons.queue_rounded
                                          : Icons.add_rounded,
                              size: 16,
                            ),
                            label: Text(
                              iAmGoing
                                  ? 'Going'
                                  : onWaitlist
                                      ? 'Waitlist #$waitlistPos'
                                      : isFull
                                          ? 'Join Waitlist'
                                          : "I'm In",
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // Post-Game 'GG' Show-Up Vouch Prompt for Confirmed Participants (`3.2`)
                if (iAmGoing && plan.rsvpUserIds.length >= 2) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    button: true,
                    label: 'Award Show-Up GG for ${plan.title}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openVouchAttendanceSheet(msg),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: palette.emeraldSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: palette.emeraldOnSurface,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  alreadyVouched
                                      ? 'GG Show-Up Vouch recorded (${plan.vouchedUserIds.length} verified)'
                                      : (plan.isVouchReady
                                          ? 'Did this game happen? Tap to award +1 Show-Up GG!'
                                          : 'Played already? Award +1 Show-Up GG'),
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w700,
                                    color: palette.emeraldOnSurface,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: palette.emeraldOnSurface,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment:
            isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (isGroup && !isMine)
            Semantics(
              container: true,
              button: true,
              excludeSemantics: true,
              label: '${msg.senderName} safety options',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openMessageModerationSheet(msg, myId),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            msg.senderName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.more_horiz_rounded,
                          size: 14,
                          color: palette.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          GestureDetector(
            onLongPress: () => _openMessageModerationSheet(msg, myId),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.76,
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMine ? AppColors.brand : palette.card,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMine ? 18 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 18),
                ),
                border: isMine ? null : Border.all(color: palette.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    msg.text,
                    style: TextStyle(
                      fontSize: 14.8,
                      height: 1.35,
                      color: isMine ? Colors.white : palette.textPrimary,
                    ),
                  ),
                  if (timeLabel.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: 10,
                        color: isMine
                            ? Colors.white.withValues(alpha: 0.78)
                            : palette.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposePlanSheet extends StatefulWidget {
  final String conversationId;
  final bool isGroup;
  final String defaultHobby;
  final String defaultVenue;
  final ValueChanged<ChatMessage> onCreated;

  const _ProposePlanSheet({
    required this.conversationId,
    required this.isGroup,
    required this.defaultHobby,
    required this.defaultVenue,
    required this.onCreated,
  });

  @override
  State<_ProposePlanSheet> createState() => _ProposePlanSheetState();
}

class _ProposePlanSheetState extends State<_ProposePlanSheet> {
  late final TextEditingController _hobbyCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _whereCtrl;
  final TextEditingController _customSpotsCtrl =
      TextEditingController(text: '8');
  DateTime _selectedDateTime = StructuredSchedulePicker.defaultEveningSlot();
  late int _selectedPreset;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _hobbyCtrl = TextEditingController(text: widget.defaultHobby);
    _titleCtrl =
        TextEditingController(text: 'Evening ${widget.defaultHobby} Session');
    _whereCtrl = TextEditingController(text: widget.defaultVenue);
    _selectedPreset = widget.isGroup ? 4 : 2;
  }

  @override
  void dispose() {
    _hobbyCtrl.dispose();
    _titleCtrl.dispose();
    _whereCtrl.dispose();
    _customSpotsCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_titleCtrl.text.trim().length < 2) {
      setState(() => _error = 'Please enter a session title.');
      return;
    }
    int? maxSpots;
    if (!widget.isGroup) {
      maxSpots = 2;
    } else if (_selectedPreset > 0) {
      maxSpots = _selectedPreset;
    } else if (_selectedPreset == -1) {
      final parsed = int.tryParse(_customSpotsCtrl.text.trim());
      if (parsed == null || parsed < 2) {
        setState(() => _error = 'Enter at least 2 player spots.');
        return;
      }
      maxSpots = parsed.clamp(2, 200);
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    final provider = context.read<AppProvider>();
    try {
      final startsAtIso = _selectedDateTime.toUtc().toIso8601String();
      final whenLabel = StructuredScheduleHelper.formatRelative(
        startsAtIso: startsAtIso,
        includeVenue: false,
      );
      final created = await provider.api.sendPlanMessage(
        conversationId: widget.conversationId,
        hobby: provider.catalog.normalizeHobby(
          _hobbyCtrl.text.trim().isEmpty ? 'Hangout' : _hobbyCtrl.text.trim(),
        ),
        title: _titleCtrl.text.trim(),
        whenText: whenLabel,
        startsAt: startsAtIso,
        locationText:
            _whereCtrl.text.trim().isEmpty ? 'TBD' : _whereCtrl.text.trim(),
        maxSpots: maxSpots,
      );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onCreated(created);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  Widget _spotChip(String label, int value, AppPalette palette) {
    final active = _selectedPreset == value;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        showCheckmark: false,
        selectedColor: AppColors.brand,
        backgroundColor: palette.subtle,
        side: BorderSide.none,
        labelStyle: TextStyle(
          fontSize: 12.8,
          fontWeight: FontWeight.w700,
          color: active ? Colors.white : palette.textPrimary,
        ),
        onSelected: (_) => setState(() => _selectedPreset = value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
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
              'Propose a Meetup',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.isGroup
                  ? 'Creates an atomic court-capped Game Pass you can share anywhere!'
                  : 'Shares a 2-player session invite card in chat.',
              style: TextStyle(
                fontSize: 13.5,
                color: palette.textSecondary,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.dangerOnSurface,
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _hobbyCtrl,
              maxLength: 50,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Sport or activity',
                counterText: '',
                prefixIcon: Icon(Icons.sports_tennis_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Session title',
                counterText: '',
                prefixIcon: Icon(Icons.event_note_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _whereCtrl,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Venue / Court / Park',
                counterText: '',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 16),
            StructuredSchedulePicker(
              selectedDateTime: _selectedDateTime,
              onDateTimeChanged: (dt) => setState(() => _selectedDateTime = dt),
            ),
            if (widget.isGroup) ...[
              const SizedBox(height: 16),
              Text(
                'Player Spots',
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
                children: [
                  _spotChip('4 · Doubles', 4, palette),
                  _spotChip('6 Spots', 6, palette),
                  _spotChip('10 · 5v5', 10, palette),
                  _spotChip('14 · 7v7', 14, palette),
                  _spotChip('Custom', -1, palette),
                  _spotChip('Open', 0, palette),
                ],
              ),
              if (_selectedPreset == -1) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _customSpotsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'Max spots (e.g. 8)',
                    prefixIcon: Icon(Icons.people_outline_rounded),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.calendar_today_rounded, size: 17),
                label: Text(
                  _submitting ? 'Sharing...' : 'Drop Meetup Game Pass',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
