import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// Crisp vector-painted 4-color official Google 'G' mark (used across AuthScreen & GuestUpgradeSheet).
class GoogleLogoMark extends StatelessWidget {
  final double size;
  const GoogleLogoMark({super.key, this.size = 19});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.21;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (size.width - stroke) / 2,
    );
    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      rect,
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      rect,
      math.pi * 0.78,
      math.pi * 0.44,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      math.pi * 0.22,
      math.pi * 0.56,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      rect,
      -math.pi * 0.04,
      math.pi * 0.28,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );
    final y = size.height / 2;
    canvas.drawLine(
      Offset(size.width * 0.50, y),
      Offset(size.width * 0.96, y),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke * 0.92,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Decodes and caches compressed base64 data-URI photos with bounded GPU decode width (`cacheWidth`)
/// so 120fps Impeller swiping never re-decodes or bloats texture memory.
class ProfilePhotoImage extends StatelessWidget {
  static final Map<String, Uint8List> _byteCache = <String, Uint8List>{};

  final String photoData;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? memCacheWidth;
  final Widget? fallback;

  const ProfilePhotoImage({
    super.key,
    required this.photoData,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.memCacheWidth,
    this.fallback,
  });

  static Uint8List? _decodeDataUri(String uri) {
    final cached = _byteCache[uri];
    if (cached != null) return cached;
    final commaIdx = uri.indexOf(',');
    if (commaIdx < 0 || commaIdx >= uri.length - 1) return null;
    try {
      final bytes = base64Decode(uri.substring(commaIdx + 1));
      if (_byteCache.length > 80) {
        _byteCache.remove(_byteCache.keys.first);
      }
      _byteCache[uri] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final targetCacheW = memCacheWidth ??
        (width != null && width!.isFinite
            ? (width! * dpr).round().clamp(96, 1080)
            : 720);

    if (photoData.startsWith('data:image/')) {
      final bytes = _decodeDataUri(photoData);
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
          cacheWidth: targetCacheW,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
        );
      }
    } else if (photoData.startsWith('http://') ||
        photoData.startsWith('https://')) {
      return Image.network(
        photoData,
        fit: fit,
        width: width,
        height: height,
        cacheWidth: targetCacheW,
        errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
      );
    }
    return fallback ?? const SizedBox.shrink();
  }
}

/// Maps hobby names to crisp Material vector icons.
class HobbyIcons {
  static IconData forHobby(String hobby) {
    final h = hobby.trim().toLowerCase();
    if (h.contains('badminton') ||
        h.contains('tennis') ||
        h.contains('pickleball') ||
        h.contains('table tennis')) {
      return Icons.sports_tennis_rounded;
    }
    if (h.contains('football') || h.contains('soccer')) {
      return Icons.sports_soccer_rounded;
    }
    if (h.contains('basketball')) return Icons.sports_basketball_rounded;
    if (h.contains('cricket')) return Icons.sports_cricket_rounded;
    if (h.contains('volleyball')) return Icons.sports_volleyball_rounded;
    if (h.contains('walk') || h.contains('hiking')) {
      return Icons.directions_walk_rounded;
    }
    if (h.contains('run')) return Icons.directions_run_rounded;
    if (h.contains('cycl') || h.contains('bike')) {
      return Icons.directions_bike_rounded;
    }
    if (h.contains('gym') || h.contains('fitness')) {
      return Icons.fitness_center_rounded;
    }
    if (h.contains('yoga')) return Icons.self_improvement_rounded;
    if (h.contains('swim')) return Icons.pool_rounded;
    if (h.contains('skat')) return Icons.roller_skating_rounded;
    if (h.contains('chess') || h.contains('board') || h.contains('trivia')) {
      return Icons.extension_rounded;
    }
    if (h.contains('coffee') || h.contains('chai') || h.contains('food')) {
      return Icons.local_cafe_rounded;
    }
    if (h.contains('book')) return Icons.menu_book_rounded;
    if (h.contains('guitar') || h.contains('music') || h.contains('jam')) {
      return Icons.music_note_rounded;
    }
    if (h.contains('photo')) return Icons.camera_alt_rounded;
    if (h.contains('sketch') || h.contains('art')) {
      return Icons.palette_rounded;
    }
    if (h.contains('gaming')) return Icons.sports_esports_rounded;
    if (h.contains('cod') || h.contains('project')) {
      return Icons.code_rounded;
    }
    return Icons.bolt_rounded;
  }
}

/// Monogram / portrait avatar adapting cleanly to Light & True Dark Mode.
class UserAvatar extends StatelessWidget {
  final String name;
  final String seed;
  final String? preferredHex;
  final String? photoUrl;
  final double size;
  final bool showOnlineDot;
  final bool showStoryRing;
  final bool isGroup;
  final String? hobbyForGroup;

  const UserAvatar({
    super.key,
    required this.name,
    required this.seed,
    this.preferredHex,
    this.photoUrl,
    this.size = 48,
    this.showOnlineDot = false,
    this.showStoryRing = false,
    this.isGroup = false,
    this.hobbyForGroup,
  });

  static String _firstRuneUpper(String s) {
    if (s.isEmpty) return '';
    return String.fromCharCode(s.runes.first).toUpperCase();
  }

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'AP';
    if (parts.length == 1) {
      return _firstRuneUpper(parts.first);
    }
    return _firstRuneUpper(parts.first) + _firstRuneUpper(parts.last);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final grad = AppColors.gradientForSeed(seed, preferredHex: preferredHex);
    final radius = isGroup ? size * 0.30 : size / 2;

    final hasPhoto =
        !isGroup && photoUrl != null && photoUrl!.trim().isNotEmpty;
    final monogram = Text(
      _initials,
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
    );

    Widget core = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: grad,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: isGroup
          ? Icon(
              HobbyIcons.forHobby(hobbyForGroup ?? name),
              color: Colors.white,
              size: size * 0.48,
            )
          : hasPhoto
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: ProfilePhotoImage(
                    photoData: photoUrl!,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    fallback: Center(child: monogram),
                  ),
                )
              : monogram,
    );

    if (showStoryRing) {
      core = Container(
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [AppColors.brand, Color(0xFFFF9F43)],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: palette.card,
            shape: BoxShape.circle,
          ),
          child: core,
        ),
      );
    }

    if (!showOnlineDot) return core;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        core,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: size * 0.26,
            height: size * 0.26,
            decoration: BoxDecoration(
              color: AppColors.livePulse,
              shape: BoxShape.circle,
              border: Border.all(color: palette.card, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Accessible, ellipsis-safe interest pill with >= 48dp touch height when interactive.
class HobbyPill extends StatelessWidget {
  final String label;
  final bool isShared;
  final bool isSelected;
  final bool showRemoveIcon;
  final VoidCallback? onTap;
  final bool compact;

  const HobbyPill({
    super.key,
    required this.label,
    this.isShared = false,
    this.isSelected = false,
    this.showRemoveIcon = false,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final Color bg;
    final Color fg;
    final Border? border;

    if (isSelected) {
      bg = AppColors.brand;
      fg = Colors.white;
      border = null;
    } else if (isShared) {
      bg = palette.emeraldSoft;
      fg = palette.emeraldOnSurface;
      border = Border.all(
        color: AppColors.matchGreen.withValues(alpha: 0.30),
      );
    } else {
      bg = palette.subtle;
      fg = palette.textPrimary;
      border = null;
    }

    final pillVisual = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: BoxConstraints(
        maxWidth: 260,
        minHeight: onTap != null ? 44 : 0,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 6 : (onTap != null ? 10 : 8),
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(100),
        border: border,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            HobbyIcons.forHobby(label),
            size: compact ? 14 : 16,
            color: isSelected
                ? Colors.white
                : (isShared ? palette.emeraldOnSurface : palette.textSecondary),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 12.5 : 13.5,
                fontWeight: (isShared || isSelected)
                    ? FontWeight.w600
                    : FontWeight.w500,
                color: fg,
                letterSpacing: -0.1,
              ),
            ),
          ),
          if (showRemoveIcon) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.close_rounded,
              size: 15,
              color: isSelected ? Colors.white : palette.textSecondary,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return pillVisual;

    return Semantics(
      button: true,
      selected: isSelected,
      label: showRemoveIcon ? 'Remove $label' : label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: InkWell(
          borderRadius: BorderRadius.circular(100),
          onTap: onTap,
          child: Align(
            widthFactor: 1.0,
            alignment: Alignment.center,
            child: pillVisual,
          ),
        ),
      ),
    );
  }
}

/// 1.55x–2.0x Font-Scale Proof Segmented Tab Bar (centered multi-line text, >= 48dp touch height, symmetric 12x10 padding).
class SegmentedControlBar extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const SegmentedControlBar({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.subtle,
        borderRadius: BorderRadius.circular(14),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: List.generate(labels.length, (idx) {
            final active = idx == selectedIndex;
            return Expanded(
              child: Semantics(
                button: true,
                selected: active,
                label: labels[idx],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(idx),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: active ? palette.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: active ? palette.subtleShadow : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      labels[idx],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.2,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? palette.textPrimary
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Structured Date, Time & Recurrence selector replacing raw "Today · 6:30 PM" free-text inputs
/// in both Create a Group and Propose a Meetup!
class StructuredSchedulePicker extends StatelessWidget {
  final DateTime selectedDateTime;
  final ValueChanged<DateTime> onDateTimeChanged;
  final bool showRecurrence;
  final String recurrenceRule;
  final ValueChanged<String>? onRecurrenceChanged;

  const StructuredSchedulePicker({
    super.key,
    required this.selectedDateTime,
    required this.onDateTimeChanged,
    this.showRecurrence = false,
    this.recurrenceRule = '',
    this.onRecurrenceChanged,
  });

  static DateTime defaultEveningSlot() {
    final now = DateTime.now();
    final tonight630 = DateTime(now.year, now.month, now.day, 18, 30);
    if (now.isBefore(tonight630.subtract(const Duration(minutes: 15)))) {
      return tonight630;
    }
    final tonight800 = DateTime(now.year, now.month, now.day, 20, 0);
    if (now.isBefore(tonight800.subtract(const Duration(minutes: 15)))) {
      return tonight800;
    }
    return tonight630.add(const Duration(days: 1));
  }

  DateTime _withDate(DateTime d) => DateTime(
        d.year,
        d.month,
        d.day,
        selectedDateTime.hour,
        selectedDateTime.minute,
      );

  DateTime _withTime(int hour, int minute) => DateTime(
        selectedDateTime.year,
        selectedDateTime.month,
        selectedDateTime.day,
        hour,
        minute,
      );

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    int daysUntilSat = (DateTime.saturday - today.weekday) % 7;
    if (daysUntilSat == 0) daysUntilSat = 7;
    final nextSat = today.add(Duration(days: daysUntilSat));

    final isToday = _isSameDay(selectedDateTime, today);
    final isTomorrow = _isSameDay(selectedDateTime, tomorrow);
    final isNextSat = _isSameDay(selectedDateTime, nextSat);
    final isCustomDate = !isToday && !isTomorrow && !isNextSat;

    const presetTimes = <(String, int, int)>[
      ('5:30 PM', 17, 30),
      ('6:00 PM', 18, 0),
      ('6:30 PM', 18, 30),
      ('7:00 PM', 19, 0),
      ('7:30 PM', 19, 30),
    ];

    final isPresetTime = presetTimes.any(
      (t) =>
          t.$2 == selectedDateTime.hour && t.$3 == selectedDateTime.minute,
    );

    const recurrenceOptions = <String>[
      '',
      'Weekdays',
      'Tue & Thu',
      'Wed & Fri',
      'Weekends',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Day',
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
            _scheduleChip(
              context: context,
              label: 'Tonight',
              selected: isToday,
              onTap: () => onDateTimeChanged(_withDate(today)),
            ),
            _scheduleChip(
              context: context,
              label: 'Tomorrow',
              selected: isTomorrow,
              onTap: () => onDateTimeChanged(_withDate(tomorrow)),
            ),
            _scheduleChip(
              context: context,
              label: 'Sat, ${DateFormat('MMM d').format(nextSat)}',
              selected: isNextSat,
              onTap: () => onDateTimeChanged(_withDate(nextSat)),
            ),
            _scheduleChip(
              context: context,
              label: isCustomDate
                  ? DateFormat('EEE, MMM d').format(selectedDateTime)
                  : 'Pick Date',
              icon: Icons.calendar_today_rounded,
              selected: isCustomDate,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDateTime.isBefore(today)
                      ? today
                      : selectedDateTime,
                  firstDate: today,
                  lastDate: today.add(const Duration(days: 90)),
                );
                if (picked != null) {
                  onDateTimeChanged(_withDate(picked));
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Start Time',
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
            ...presetTimes.map(
              (t) => _scheduleChip(
                context: context,
                label: t.$1,
                selected: selectedDateTime.hour == t.$2 &&
                    selectedDateTime.minute == t.$3,
                onTap: () => onDateTimeChanged(_withTime(t.$2, t.$3)),
              ),
            ),
            _scheduleChip(
              context: context,
              label: !isPresetTime
                  ? DateFormat('h:mm a').format(selectedDateTime)
                  : 'Custom',
              icon: Icons.schedule_rounded,
              selected: !isPresetTime,
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                );
                if (picked != null) {
                  onDateTimeChanged(_withTime(picked.hour, picked.minute));
                }
              },
            ),
          ],
        ),
        if (showRecurrence && onRecurrenceChanged != null) ...[
          const SizedBox(height: 14),
          Text(
            'Squad Cadence',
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
            children: recurrenceOptions.map((opt) {
              final label = opt.isEmpty ? 'One-Off Game' : opt;
              return _scheduleChip(
                context: context,
                label: label,
                selected: recurrenceRule == opt,
                onTap: () => onRecurrenceChanged!(opt),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _scheduleChip({
    required BuildContext context,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: ChoiceChip(
          avatar: icon != null
              ? Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : palette.textSecondary,
                )
              : null,
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: AppColors.brand,
          backgroundColor: palette.subtle,
          side: BorderSide.none,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : palette.textPrimary,
          ),
          onSelected: (_) => onTap(),
        ),
      ),
    );
  }
}

/// Warm 1-sheet Notification Value Primer shown ONLY after the user's first Like, Match, or Squad Join.
Future<bool> showNotificationPrimerSheet(BuildContext context) async {
  final palette = AppPalette.of(context);
  final res = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: palette.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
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
            const SizedBox(height: 20),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: palette.brandSoft,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.notifications_active_outlined,
                color: palette.brandOnSurface,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Never miss an evening game',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Get notified when a hobby buddy matches back, replies to your invite, or a court spot opens up tonight. Zero marketing spam.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Turn On Game Alerts'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(88, 48),
                ),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(
                  'Not Now',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return res == true;
}

/// Reusable Google Play UGC Report Reason Sheet for Profiles, Public Squads, and Individual Messages.
Future<String?> showUgcReportReasonSheet(
  BuildContext context, {
  required String title,
}) {
  final palette = AppPalette.of(context);
  const reasons = <String>[
    'Spam, scam, or commercial promotion',
    'Harassment or disrespectful behavior',
    'Inappropriate content or photo',
    'No-show / unsafe meetup conduct',
  ];
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: palette.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Reports are confidential and immediately hide reported content from your view.',
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
            const SizedBox(height: 12),
            ...reasons.map(
              (r) => ListTile(
                minVerticalPadding: 12,
                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                leading: Icon(
                  Icons.flag_outlined,
                  color: palette.dangerOnSurface,
                  size: 20,
                ),
                title: Text(
                  r,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(r),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
