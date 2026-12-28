import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../component/fun_widgets.dart';
import '../component/guest_upgrade_sheet.dart';
import '../config.dart';
import '../models/models.dart';
import '../provider/app_provider.dart';
import '../service/notification_service.dart';
import '../service/ws_client.dart';
import '../theme/app_theme.dart';

class ChatRoomScreen extends StatefulWidget {
  final String conversationId;
  final ConversationItem? initialConversation;
  final String? fallbackTitle;
  final String? fallbackEmoji;

  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    this.initialConversation,
    this.fallbackTitle,
    this.fallbackEmoji,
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
    _socket.close();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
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
      _scrollToBottom();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }

    final token = provider.api.accessToken;
    if (token != null && token.isNotEmpty) {
      final wsRoot = wsRootFromApiBase(provider.apiBaseUrl);
      final wsUrl =
          '$wsRoot/ws/chat/${widget.conversationId}?token=${Uri.encodeQueryComponent(token)}';
      await _socket.connect(wsUrl: wsUrl, onEvent: _onSocketEvent);
    }

    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted) return;
      try {
        final latest =
            await provider.api.fetchMessages(widget.conversationId);
        if (!mounted) return;
        if (latest.length != _messages.length ||
            (latest.isNotEmpty &&
                _messages.isNotEmpty &&
                latest.last.id != _messages.last.id)) {
          setState(() => _messages = latest);
          _scrollToBottom();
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
        _scrollToBottom();
      }
    } else if (type == 'message_updated') {
      final updated = ChatMessage.fromJson(data);
      setState(() {
        _messages = _messages
            .map((m) => m.id == updated.id ? updated : m)
            .toList();
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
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

    setState(() => _sending = true);
    try {
      final msg = await context
          .read<AppProvider>()
          .api
          .sendTextMessage(widget.conversationId, text);
      if (mounted && !_messages.any((m) => m.id == msg.id)) {
        setState(() => _messages = [..._messages, msg]);
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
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
      final updated = await context
          .read<AppProvider>()
          .api
          .togglePlanRsvp(widget.conversationId, msg.id);
      if (mounted) {
        setState(() {
          _messages = _messages
              .map((m) => m.id == updated.id ? updated : m)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _openProposePlanSheet() {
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
    final hobbyCtrl = TextEditingController(text: defaultHobby);
    final titleCtrl =
        TextEditingController(text: 'Evening $defaultHobby Session');
    final whenCtrl = TextEditingController(text: 'Today · 6:30 PM');
    final whereCtrl = TextEditingController(
      text: _conv?.city ?? 'Central Court',
    );
    final customSpotsCtrl = TextEditingController(text: '8');
    // For Group Squads: 4 (Doubles), 6, 10 (5v5), 14 (7v7), -1 (Custom), 0 (Open/No cap)
    // For 1-on-1 chats: auto-set to 2 spots!
    int selectedPreset = isGroup ? 4 : 2;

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
                  'Propose a Meetup',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isGroup
                      ? 'Set a player spot cap — extra players auto-join the waitlist!'
                      : 'Shares a 2-player session invite card in chat.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: hobbyCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Sport or activity',
                    prefixIcon: Icon(Icons.sports_tennis_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Session title',
                    prefixIcon: Icon(Icons.event_note_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: whenCtrl,
                        decoration: const InputDecoration(hintText: 'When'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: whereCtrl,
                        decoration: const InputDecoration(hintText: 'Where'),
                      ),
                    ),
                  ],
                ),
                if (isGroup) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Player Spots',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _spotChip('4 · Doubles', 4, selectedPreset, (v) {
                        setSheetState(() => selectedPreset = v);
                      }),
                      _spotChip('6 Spots', 6, selectedPreset, (v) {
                        setSheetState(() => selectedPreset = v);
                      }),
                      _spotChip('10 · 5v5', 10, selectedPreset, (v) {
                        setSheetState(() => selectedPreset = v);
                      }),
                      _spotChip('14 · 7v7', 14, selectedPreset, (v) {
                        setSheetState(() => selectedPreset = v);
                      }),
                      _spotChip('Custom', -1, selectedPreset, (v) {
                        setSheetState(() => selectedPreset = v);
                      }),
                      _spotChip('Open (No cap)', 0, selectedPreset, (v) {
                        setSheetState(() => selectedPreset = v);
                      }),
                    ],
                  ),
                  if (selectedPreset == -1) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customSpotsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: 'Max spots (e.g. 8)',
                        prefixIcon: Icon(Icons.people_outline_rounded),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty ||
                          whenCtrl.text.trim().isEmpty) {
                        return;
                      }
                      int? maxSpots;
                      if (!isGroup) {
                        maxSpots = 2;
                      } else if (selectedPreset > 0) {
                        maxSpots = selectedPreset;
                      } else if (selectedPreset == -1) {
                        final parsed = int.tryParse(customSpotsCtrl.text.trim());
                        if (parsed != null && parsed >= 2) {
                          maxSpots = parsed.clamp(2, 200);
                        }
                      }
                      Navigator.pop(ctx);
                      try {
                        final created = await provider.api.sendPlanMessage(
                          conversationId: widget.conversationId,
                          hobby: hobbyCtrl.text.trim().isEmpty
                              ? 'Hangout'
                              : hobbyCtrl.text.trim(),
                          title: titleCtrl.text.trim(),
                          whenText: whenCtrl.text.trim(),
                          locationText: whereCtrl.text.trim(),
                          maxSpots: maxSpots,
                        );
                        if (mounted &&
                            !_messages.any((m) => m.id == created.id)) {
                          setState(() => _messages = [..._messages, created]);
                          _scrollToBottom();
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 17),
                    label: const Text('Share Meetup Invite'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _spotChip(
    String label,
    int value,
    int current,
    ValueChanged<int> onTap,
  ) {
    final active = current == value;
    return GestureDetector(
      onTap: () => onTap(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.textPrimary : AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  void _openInviteBuddiesSheet() {
    final provider = context.read<AppProvider>();
    final existingIds = (_conv?.memberIds ?? []).toSet();
    final inviteCandidates = provider.matches
        .where((m) => !existingIds.contains(m.partner.id))
        .toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add Matched Buddies',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (inviteCandidates.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'All your current matches are already in this group.',
                  style: TextStyle(color: AppColors.textSecondary),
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
                    size: 42,
                  ),
                  title: Text(
                    m.partner.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(m.partner.city),
                  trailing: OutlinedButton(
                    onPressed: () async {
                      final updated = await provider.api.inviteToGroup(
                        widget.conversationId,
                        [m.partner.id],
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) setState(() => _conv = updated);
                    },
                    child: const Text('Add'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final myId = provider.currentUser?.id ?? '';
    final title = _conv?.title ?? widget.fallbackTitle ?? 'Chat';
    final isGroup = _conv?.isGroup == true;

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.hairline),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    isGroup
                        ? '${_conv!.memberCount} members · ${_conv!.hobby}'
                        : (_conv?.hobby.isNotEmpty == true
                            ? 'Matched on ${_conv!.hobby}'
                            : 'Active'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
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
              color: AppColors.surface,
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
                    ? AppColors.textTertiary
                    : AppColors.textPrimary,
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
                    messenger.showSnackBar(
                      SnackBar(content: Text(label)),
                    );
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
          PopupMenuButton<String>(
            color: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (val) async {
              if (val == 'invite') {
                _openInviteBuddiesSheet();
              } else if (val == 'leave' && isGroup) {
                await provider.leaveGroupSquad(widget.conversationId);
                if (context.mounted) Navigator.pop(context);
              } else if (val == 'block' && _conv?.partner != null) {
                await provider.blockBuddy(_conv!.partner!.id);
                if (context.mounted) Navigator.pop(context);
              } else if (val == 'report' && _conv?.partner != null) {
                await provider.api.reportUser(
                  _conv!.partner!.id,
                  reason: 'Reported from chat',
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Report submitted.')),
                  );
                }
              }
            },
            itemBuilder: (_) => [
              if (isGroup)
                const PopupMenuItem(
                  value: 'invite',
                  child: Text('Add Matched Buddies'),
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
                const PopupMenuItem(
                  value: 'block',
                  child: Text(
                    'Block & Unmatch',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.brand),
                  )
                : _messages.isEmpty
                    ? _buildEmptyIcebreakers()
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        itemCount: _messages.length,
                        itemBuilder: (_, idx) =>
                            _buildMessageItem(_messages[idx], myId, isGroup),
                      ),
          ),

          if (_typingName != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              color: AppColors.bgCanvas,
              child: Text(
                '$_typingName is typing...',
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: AppColors.textSecondary,
                ),
              ),
            ),

          // Clean Modern iOS Message Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              12,
              10,
              12,
              MediaQuery.of(context).padding.bottom + 10,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.hairline)),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _openProposePlanSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 15,
                          color: AppColors.brand,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Plan',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brand,
                          ),
                        ),
                      ],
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
                        vertical: 11,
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
                        borderSide: const BorderSide(
                          color: AppColors.border,
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: (!_hasInputText || _sending) ? null : () => _sendText(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _hasInputText
                          ? AppColors.brand
                          : AppColors.surfaceSubtle,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      color: _hasInputText
                          ? Colors.white
                          : AppColors.textTertiary,
                      size: 21,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyIcebreakers() {
    final hobby =
        (_conv?.hobby.isNotEmpty == true) ? _conv!.hobby : 'a session';
    final prompts = [
      'Hey! Down for $hobby after 6 PM this week?',
      'Free for an evening walk or coffee today?',
      'Where do you usually play?',
    ];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: AppColors.brandSoft,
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
            const Text(
              'Start the conversation',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap an opener below or propose a meetup time.',
              style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ...prompts.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(100),
                  onTap: () => _sendText(p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    child: Text(
                      p,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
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

  Widget _buildMessageItem(ChatMessage msg, String myId, bool isGroup) {
    if (msg.messageType == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Text(
            msg.text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textTertiary,
            ),
          ),
        ),
      );
    }

    final isMine = msg.senderId == myId;
    final dt = DateTime.tryParse(msg.createdAt)?.toLocal();
    final timeLabel = dt != null ? DateFormat.jm().format(dt) : '';

    // Luma / Apple Calendar-style Meetup Invite Card with Spot Caps & Auto-Waitlist
    if (msg.messageType == 'plan' && msg.plan != null) {
      final plan = msg.plan!;
      final iAmGoing = plan.rsvpUserIds.contains(myId);
      final waitlistPos = plan.waitlistUserIds.indexOf(myId) + 1;
      final onWaitlist = waitlistPos > 0;
      final isFull = plan.isFull;
      final spotsText = plan.maxSpots != null
          ? '${plan.rsvpUserIds.length}/${plan.maxSpots} spots filled${plan.waitlistUserIds.isNotEmpty ? " · ${plan.waitlistUserIds.length} waitlisted" : ""}'
          : '${plan.rsvpUserIds.length} going · Open spots';

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.hairline),
            boxShadow: AppColors.cardShadow,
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
                      color: AppColors.brandSoft,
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
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: AppColors.brand,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          plan.title,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      plan.whenText,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      plan.locationText,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      spotsText,
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                        color: isFull && !iAmGoing
                            ? AppColors.brand
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: iAmGoing
                          ? AppColors.matchGreenSoft
                          : onWaitlist
                              ? AppColors.indigoSoft
                              : isFull
                                  ? AppColors.surfaceSubtle
                                  : AppColors.brand,
                      foregroundColor: iAmGoing
                          ? AppColors.matchGreen
                          : onWaitlist
                              ? AppColors.indigo
                              : isFull
                                  ? AppColors.textPrimary
                                  : Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
                      size: 15,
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
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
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
            Padding(
              padding: const EdgeInsets.only(left: 10, bottom: 3),
              child: Text(
                msg.senderName,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isMine ? AppColors.brand : AppColors.surface,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(isMine ? 18 : 4),
                bottomRight: Radius.circular(isMine ? 4 : 18),
              ),
              border: isMine ? null : Border.all(color: AppColors.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  msg.text,
                  style: TextStyle(
                    fontSize: 14.8,
                    height: 1.35,
                    color: isMine ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                if (timeLabel.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    timeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      color: isMine
                          ? Colors.white.withValues(alpha: 0.75)
                          : AppColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
