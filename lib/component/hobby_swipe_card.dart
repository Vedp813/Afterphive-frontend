import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'fun_widgets.dart';

/// Controller allowing parent buttons (Pass / Like) to trigger smooth animated fly-outs!
class SwipeCardController {
  Future<void> Function(String direction)? _animateOut;

  Future<void> swipeRight() async {
    await _animateOut?.call('right');
  }

  Future<void> swipeLeft() async {
    await _animateOut?.call('left');
  }
}

class HobbySwipeCard extends StatefulWidget {
  final UserProfile profile;
  final HobbyCatalog catalog;
  final bool isFrontCard;
  final bool canLike;
  final SwipeCardController? controller;
  final ValueChanged<double>? onDragProgress;
  final VoidCallback onLike;
  final VoidCallback onPass;
  final VoidCallback onSparkTap;
  final VoidCallback? onTapCard;

  const HobbySwipeCard({
    super.key,
    required this.profile,
    required this.catalog,
    required this.isFrontCard,
    this.canLike = true,
    this.controller,
    this.onDragProgress,
    required this.onLike,
    required this.onPass,
    required this.onSparkTap,
    this.onTapCard,
  });

  @override
  State<HobbySwipeCard> createState() => _HobbySwipeCardState();
}

class _HobbySwipeCardState extends State<HobbySwipeCard>
    with SingleTickerProviderStateMixin {
  Offset _dragOffset = Offset.zero;
  int _photoIndex = 0;
  late final AnimationController _flyCtrl;
  Animation<Offset>? _flyAnim;

  @override
  void initState() {
    super.initState();
    _flyCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_flyAnim != null) {
          setState(() => _dragOffset = _flyAnim!.value);
          _reportProgress();
        }
      });
    _bindController();
  }

  @override
  void didUpdateWidget(covariant HobbySwipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id) {
      _photoIndex = 0;
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.isFrontCard != widget.isFrontCard) {
      _bindController();
    }
  }

  void _bindController() {
    if (widget.isFrontCard && widget.controller != null) {
      widget.controller!._animateOut = _triggerProgrammaticSwipe;
    }
  }

  @override
  void dispose() {
    _flyCtrl.dispose();
    super.dispose();
  }

  void _reportProgress() {
    final progress = (_dragOffset.dx.abs() / 140.0).clamp(0.0, 1.0);
    widget.onDragProgress?.call(progress);
  }

  Future<void> _triggerProgrammaticSwipe(String dir) async {
    if (_flyCtrl.isAnimating || !mounted) return;
    if (dir == 'right' && !widget.canLike) {
      if (_dragOffset != Offset.zero) {
        _flyAnim = Tween<Offset>(
          begin: _dragOffset,
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: _flyCtrl, curve: Curves.easeOutBack),
        );
        await _flyCtrl.forward(from: 0);
      }
      if (!mounted) return;
      widget.onDragProgress?.call(0.0);
      widget.onLike();
      return;
    }

    final targetX = dir == 'right' ? 440.0 : -440.0;
    _flyAnim = Tween<Offset>(
      begin: _dragOffset,
      end: Offset(targetX, -24),
    ).animate(CurvedAnimation(parent: _flyCtrl, curve: Curves.easeInCubic));

    await _flyCtrl.forward(from: 0);
    if (!mounted) return;
    widget.onDragProgress?.call(0.0);
    if (dir == 'right') {
      widget.onLike();
    } else {
      widget.onPass();
    }
  }

  void _onPanStart(DragStartDetails details) {
    if (!widget.isFrontCard || _flyCtrl.isAnimating) return;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!widget.isFrontCard || _flyCtrl.isAnimating) return;
    setState(() => _dragOffset += details.delta);
    _reportProgress();
  }

  Future<void> _onPanEnd(DragEndDetails details) async {
    if (!widget.isFrontCard || _flyCtrl.isAnimating) return;

    const threshold = 105.0;
    final velocityX = details.velocity.pixelsPerSecond.dx;

    if (_dragOffset.dx > threshold || velocityX > 700) {
      HapticFeedback.mediumImpact();
      await _triggerProgrammaticSwipe('right');
      return;
    }

    if (_dragOffset.dx < -threshold || velocityX < -700) {
      HapticFeedback.lightImpact();
      await _triggerProgrammaticSwipe('left');
      return;
    }

    if (_dragOffset.dy < -125) {
      HapticFeedback.mediumImpact();
      setState(() => _dragOffset = Offset.zero);
      widget.onDragProgress?.call(0.0);
      widget.onSparkTap();
      return;
    }

    // Smooth spring back to center
    _flyAnim = Tween<Offset>(
      begin: _dragOffset,
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _flyCtrl, curve: Curves.easeOutBack));
    await _flyCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final headerGrad = AppColors.gradientForSeed(
      p.id + p.name,
      preferredHex: p.avatarColor,
    );
    final angle = (_dragOffset.dx / 340).clamp(-0.35, 0.35) * 0.36;
    final likeOpacity = (_dragOffset.dx / 90).clamp(0.0, 1.0);
    final passOpacity = (-_dragOffset.dx / 90).clamp(0.0, 1.0);
    final sharedSet = p.sharedHobbies.map((e) => e.toLowerCase()).toSet();

    final sortedHobbies = [...p.hobbies]..sort((a, b) {
        final aS = sharedSet.contains(a.toLowerCase()) ? 0 : 1;
        final bS = sharedSet.contains(b.toLowerCase()) ? 0 : 1;
        return aS.compareTo(bS);
      });

    // 100% OPAQUE solid #FFFFFF card so the back card never bleeds through!
    final Widget solidCard = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: likeOpacity > 0.15
              ? AppColors.matchGreen.withValues(alpha: 0.65)
              : passOpacity > 0.15
                  ? AppColors.danger.withValues(alpha: 0.55)
                  : AppColors.hairline,
          width: (likeOpacity > 0.15 || passOpacity > 0.15) ? 2.0 : 1.0,
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: ColoredBox(
          color: AppColors.surface,
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Editorial Hero Header: Photo Banner when 1-2 photos exist, Gradient Monogram Fallback when 0 photos!
                  _buildCardHeroHeader(p, headerGrad),

                  // 2. Clean Vitals Strip
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        bottom: BorderSide(color: AppColors.hairline),
                      ),
                    ),
                    child: Row(
                      children: [
                        _vitalChip(
                          Icons.workspace_premium_outlined,
                          p.skillLevel.split('/').first.trim(),
                        ),
                        if (p.availability.isNotEmpty) ...[
                          Container(
                            margin:
                                const EdgeInsets.symmetric(horizontal: 10),
                            width: 1,
                            height: 14,
                            color: AppColors.hairline,
                          ),
                          Flexible(
                            child: _vitalChip(
                              Icons.schedule_rounded,
                              p.availability.first.split('(').first.trim(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 3. Scrollable Content
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (p.likedYou) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: AppColors.indigoSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.mark_chat_unread_rounded,
                                    size: 18,
                                    color: AppColors.indigo,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      p.incomingSparkNote.isNotEmpty
                                          ? p.incomingSparkNote
                                          : 'Interested in playing together — match to start chatting!',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.indigo,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Hinge-Style Prompt Card
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWarm,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.hairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "After 5 PM, you'll find me...",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  p.bio.isNotEmpty
                                      ? p.bio
                                      : 'Always down for evening games, walks & spontaneous hobby sessions after work!',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    height: 1.42,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: GestureDetector(
                                    onTap: widget.onSparkTap,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius:
                                            BorderRadius.circular(100),
                                        border: Border.all(
                                          color: AppColors.hairline,
                                        ),
                                        boxShadow: AppColors.subtleShadow,
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.chat_bubble_outline_rounded,
                                            size: 13.5,
                                            color: AppColors.brand,
                                          ),
                                          SizedBox(width: 5),
                                          Text(
                                            'Reply',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          Row(
                            children: [
                              const Text(
                                'Hobbies & Sports',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (p.sharedHobbies.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.matchGreenSoft,
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    '${p.sharedHobbies.length} in common',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.matchGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: sortedHobbies
                                .map(
                                  (h) => HobbyPill(
                                    label: h,
                                    isShared:
                                        sharedSet.contains(h.toLowerCase()),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              if (likeOpacity > 0.05)
                Positioned(
                  top: 22,
                  left: 20,
                  child: Opacity(
                    opacity: likeOpacity,
                    child: Transform.rotate(
                      angle: -math.pi / 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.matchGreen,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: AppColors.subtleShadow,
                        ),
                        child: const Text(
                          "LET'S PLAY",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              if (passOpacity > 0.05)
                Positioned(
                  top: 22,
                  right: 20,
                  child: Opacity(
                    opacity: passOpacity,
                    child: Transform.rotate(
                      angle: math.pi / 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: AppColors.subtleShadow,
                        ),
                        child: const Text(
                          'PASS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (!widget.isFrontCard) {
      return IgnorePointer(child: solidCard);
    }

    return GestureDetector(
      onPanStart: _onPanStart,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..translateByDouble(_dragOffset.dx, _dragOffset.dy, 0.0, 1.0)
          ..rotateZ(angle),
        child: solidCard,
      ),
    );
  }

  Widget _buildCardHeroHeader(UserProfile p, List<Color> headerGrad) {
    final locationSubtitle = p.distanceLabel.isNotEmpty
        ? '${p.city} · ${p.distanceLabel}'
        : p.city;

    if (p.photos.isNotEmpty) {
      final safeIdx = _photoIndex.clamp(0, p.photos.length - 1);
      final currentPhoto = p.photos[safeIdx];
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          if (!widget.isFrontCard) return;
          if (p.photos.length > 1) {
            final box = context.findRenderObject() as RenderBox?;
            final width = box?.size.width ?? 320;
            final localX = details.localPosition.dx;
            if (localX < width * 0.38 && safeIdx > 0) {
              HapticFeedback.selectionClick();
              setState(() => _photoIndex = safeIdx - 1);
              return;
            } else if (localX > width * 0.62 && safeIdx < p.photos.length - 1) {
              HapticFeedback.selectionClick();
              setState(() => _photoIndex = safeIdx + 1);
              return;
            }
          }
          widget.onTapCard?.call();
        },
        child: SizedBox(
          width: double.infinity,
          height: 210,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ProfilePhotoImage(
                photoData: currentPhoto,
                fit: BoxFit.cover,
                fallback: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: headerGrad,
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.78),
                    ],
                    stops: const [0.0, 0.42, 1.0],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.photos.length > 1) ...[
                      Row(
                        children: List.generate(p.photos.length, (i) {
                          return Expanded(
                            child: Container(
                              height: 3,
                              margin: EdgeInsets.only(
                                right: i == p.photos.length - 1 ? 0 : 6,
                              ),
                              decoration: BoxDecoration(
                                color: i == safeIdx
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.38),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 10),
                    ],
                    _buildTopHeaderPills(p),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_rounded,
                                    size: 14,
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      locationSubtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.94),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: widget.isFrontCard ? widget.onTapCard : null,
                          child: Icon(
                            Icons.info_outline_rounded,
                            color: Colors.white.withValues(alpha: 0.9),
                            size: 21,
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

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.isFrontCard ? widget.onTapCard : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: headerGrad,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopHeaderPills(p),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _initialsFor(p.name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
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
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              locationSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 13.2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.info_outline_rounded,
                  color: Colors.white.withValues(alpha: 0.85),
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeaderPills(UserProfile p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF4ADE80),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Active after 5 PM',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.bolt_rounded,
                size: 14,
                color: AppColors.matchGreen,
              ),
              const SizedBox(width: 2),
              Text(
                '${p.matchScore}% Match',
                style: const TextStyle(
                  color: AppColors.matchGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _initialsFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'AP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Widget _vitalChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.textSecondary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
