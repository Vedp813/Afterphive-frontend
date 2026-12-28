import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Decodes and caches compressed base64 data-URI photos so 120fps swiping never re-decodes bytes.
class ProfilePhotoImage extends StatelessWidget {
  static final Map<int, Uint8List> _byteCache = <int, Uint8List>{};

  final String photoData;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? fallback;

  const ProfilePhotoImage({
    super.key,
    required this.photoData,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.fallback,
  });

  static Uint8List? _decodeDataUri(String uri) {
    final key = uri.hashCode;
    final cached = _byteCache[key];
    if (cached != null) return cached;
    final commaIdx = uri.indexOf(',');
    if (commaIdx < 0 || commaIdx >= uri.length - 1) return null;
    try {
      final bytes = base64Decode(uri.substring(commaIdx + 1));
      if (_byteCache.length > 80) {
        _byteCache.remove(_byteCache.keys.first);
      }
      _byteCache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (photoData.startsWith('data:image/')) {
      final bytes = _decodeDataUri(photoData);
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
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
        errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
      );
    }
    return fallback ?? const SizedBox.shrink();
  }
}

/// Maps hobby names to crisp Material vector icons (zero loud emoji clutter).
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

/// Clean monogram / portrait avatar inspired by Bumble, Hinge, and Luma.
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

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'AP';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final grad = AppColors.gradientForSeed(seed, preferredHex: preferredHex);
    final radius = isGroup ? size * 0.30 : size / 2;

    final hasPhoto = !isGroup && photoUrl != null && photoUrl!.trim().isNotEmpty;
    Widget monogram = Text(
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
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [AppColors.brand, Color(0xFFFF9F43)],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            color: AppColors.surface,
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
              color: const Color(0xFF22C55E),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surface, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// Clean interest / hobby pill with vector icon (Hinge & Bumble BFF pattern).
class HobbyPill extends StatelessWidget {
  final String label;
  final bool isShared;
  final bool isSelected;
  final VoidCallback? onTap;
  final bool compact;

  const HobbyPill({
    super.key,
    required this.label,
    this.isShared = false,
    this.isSelected = false,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final Border? border;

    if (isSelected) {
      bg = AppColors.textPrimary;
      fg = Colors.white;
      border = null;
    } else if (isShared) {
      bg = AppColors.matchGreenSoft;
      fg = AppColors.matchGreen;
      border = Border.all(
        color: AppColors.matchGreen.withValues(alpha: 0.25),
      );
    } else {
      bg = AppColors.surfaceSubtle;
      fg = AppColors.textPrimary;
      border = null;
    }

    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 13,
        vertical: compact ? 6 : 8,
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
            size: compact ? 14 : 15.5,
            color: isSelected
                ? Colors.white
                : (isShared ? AppColors.matchGreen : AppColors.textSecondary),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 12.5 : 13.5,
              fontWeight:
                  (isShared || isSelected) ? FontWeight.w600 : FontWeight.w500,
              color: fg,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;
    return GestureDetector(onTap: onTap, child: pill);
  }
}

/// Clean Apple-style segmented pill bar (for All / Direct / Groups, Sign Up / Sign In).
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
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: List.generate(labels.length, (idx) {
          final active = idx == selectedIndex;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: active ? AppColors.subtleShadow : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[idx],
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
