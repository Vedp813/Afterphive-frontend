import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'fun_widgets.dart';

/// Controller driving programmatic Pass / Like fly-outs and 120fps drag-progress interpolation.
class SwipeCardController {
  Future<void> Function(String direction)? _animateOut;

  static const double kCommitWidthFraction = 0.38;
  static const double kCommitVelocityPxPerSec = 950.0;
  static const SpringDescription kSnapSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 32.0,
  );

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
  final ValueNotifier<Offset> _dragOffset = ValueNotifier<Offset>(Offset.zero);
  Offset _accumDelta = Offset.zero;
  Offset _pointerDownPos = Offset.zero;
  Offset _lastPointerPos = Offset.zero;
  bool _hasPointerOrigin = false;
  bool _isHorizontalLocked = false;
  bool _isVerticalLocked = false;
  bool _firedThresholdHaptic = false;
  int _photoIndex = 0;

  late final AnimationController _animCtrl;
  Offset _animStart = Offset.zero;
  Offset _animEnd = Offset.zero;
  bool _usingSpring = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(_onAnimTick);
    _bindController();
  }

  void _onAnimTick() {
    if (_usingSpring) {
      final t = _animCtrl.value.clamp(0.0, 1.4);
      _dragOffset.value = Offset.lerp(_animStart, Offset.zero, t) ?? Offset.zero;
    } else {
      final curved = Curves.easeInCubic.transform(_animCtrl.value.clamp(0.0, 1.0));
      _dragOffset.value = Offset.lerp(_animStart, _animEnd, curved) ?? _animEnd;
    }
    _reportProgress();
  }

  @override
  void didUpdateWidget(covariant HobbySwipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id) {
      _photoIndex = 0;
      _dragOffset.value = Offset.zero;
      _resetGestureLock();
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

  void _resetGestureLock() {
    _accumDelta = Offset.zero;
    _isHorizontalLocked = false;
    _isVerticalLocked = false;
    _firedThresholdHaptic = false;
    _hasPointerOrigin = false;
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  double _cardWidthFallback() {
    final box = context.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.width > 0) {
      return box.size.width;
    }
    return MediaQuery.sizeOf(context).width;
  }

  void _reportProgress() {
    final commitPx = _cardWidthFallback() * SwipeCardController.kCommitWidthFraction;
    final progress = (_dragOffset.value.dx.abs() / math.max(100.0, commitPx))
        .clamp(0.0, 1.0);
    widget.onDragProgress?.call(progress);
  }

  Future<void> _springBackToCenter() async {
    if (_dragOffset.value == Offset.zero) return;
    _usingSpring = true;
    _animStart = _dragOffset.value;
    final sim = SpringSimulation(
      SwipeCardController.kSnapSpring,
      0.0,
      1.0,
      0.0,
    );
    await _animCtrl.animateWith(sim);
    if (!mounted) return;
    _dragOffset.value = Offset.zero;
    widget.onDragProgress?.call(0.0);
  }

  Future<void> _triggerProgrammaticSwipe(String dir) async {
    if (_animCtrl.isAnimating || !mounted) return;
    if (dir == 'right' && !widget.canLike) {
      await _springBackToCenter();
      if (!mounted) return;
      widget.onLike();
      return;
    }

    _usingSpring = false;
    _animStart = _dragOffset.value;
    final flyX = _cardWidthFallback() * 1.35;
    _animEnd = Offset(dir == 'right' ? flyX : -flyX, -24);
    _animCtrl.value = 0.0;
    await _animCtrl.animateTo(
      1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.linear,
    );
    if (!mounted) return;
    _dragOffset.value = Offset.zero;
    widget.onDragProgress?.call(0.0);
    if (dir == 'right') {
      widget.onLike();
    } else {
      widget.onPass();
    }
  }

  void _onPanStart(DragStartDetails details) {
    if (!widget.isFrontCard || _animCtrl.isAnimating) return;
    _accumDelta = Offset.zero;
    _isHorizontalLocked = false;
    _isVerticalLocked = false;
    _firedThresholdHaptic = false;
    if (!_hasPointerOrigin) {
      _pointerDownPos = details.globalPosition;
      _lastPointerPos = details.globalPosition;
      _hasPointerOrigin = true;
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!widget.isFrontCard || _animCtrl.isAnimating) return;
    _lastPointerPos = details.globalPosition;
    _accumDelta += details.delta;
    final totalFromTouchDown =
        _hasPointerOrigin ? (_lastPointerPos - _pointerDownPos) : _accumDelta;

    // Disambiguate vertical bio scrolling vs horizontal card swiping (|dx| > |dy| * 1.35)
    if (!_isHorizontalLocked && !_isVerticalLocked) {
      if (totalFromTouchDown.distance < 10.0) return;
      if (totalFromTouchDown.dx.abs() > totalFromTouchDown.dy.abs() * 1.35) {
        _isHorizontalLocked = true;
        // Fold initial recognizer touch slop + disambiguation delta so 42% drag commits > 38% cleanly!
        _dragOffset.value = Offset(
          totalFromTouchDown.dx,
          totalFromTouchDown.dy * 0.35,
        );
      } else {
        _isVerticalLocked = true;
        return;
      }
    } else if (_isVerticalLocked) {
      return;
    } else {
      _dragOffset.value = _dragOffset.value +
          Offset(details.delta.dx, details.delta.dy * 0.35);
    }

    final next = _dragOffset.value;
    final commitPx = _cardWidthFallback() * SwipeCardController.kCommitWidthFraction;
    final crossed = next.dx.abs() >= commitPx;
    if (crossed && !_firedThresholdHaptic) {
      _firedThresholdHaptic = true;
      HapticFeedback.lightImpact();
    } else if (!crossed && _firedThresholdHaptic) {
      _firedThresholdHaptic = false;
    }
    _reportProgress();
  }

  Future<void> _onPanEnd(DragEndDetails details) async {
    if (!widget.isFrontCard || _animCtrl.isAnimating) return;
    if (_isVerticalLocked || !_isHorizontalLocked) {
      _resetGestureLock();
      return;
    }

    final commitPx = _cardWidthFallback() * SwipeCardController.kCommitWidthFraction;
    final velocityX = details.velocity.pixelsPerSecond.dx;
    final dx = _dragOffset.value.dx;
    _resetGestureLock();

    if (dx >= commitPx ||
        (dx > 16.0 && velocityX >= SwipeCardController.kCommitVelocityPxPerSec)) {
      HapticFeedback.mediumImpact();
      await _triggerProgrammaticSwipe('right');
      return;
    }

    if (dx <= -commitPx ||
        (dx < -16.0 && velocityX <= -SwipeCardController.kCommitVelocityPxPerSec)) {
      HapticFeedback.lightImpact();
      await _triggerProgrammaticSwipe('left');
      return;
    }

    await _springBackToCenter();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final p = widget.profile;
    final headerGrad = AppColors.gradientForSeed(
      p.id + p.name,
      preferredHex: p.avatarColor,
    );
    final sharedSet = p.sharedHobbies.map((e) => e.toLowerCase()).toSet();
    final sortedHobbies = [...p.hobbies]..sort((a, b) {
        final aS = sharedSet.contains(a.toLowerCase()) ? 0 : 1;
        final bS = sharedSet.contains(b.toLowerCase()) ? 0 : 1;
        return aS.compareTo(bS);
      });

    // Responsive 2-pane layout ONLY on true Landscape (`width >= 460 && width > height * 1.08`),
    // while compact portrait cards (`maxHeight < 430`) scroll as one unified sheet so 2.0x text never clips!
    final cardContent = LayoutBuilder(
      builder: (context, constraints) {
        final isLandscapeSplit = constraints.maxWidth >= 460 &&
            constraints.maxWidth > constraints.maxHeight * 1.08;

        if (isLandscapeSplit) {
          final ultraShortLandscape = constraints.maxHeight < 280;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: _buildCardHeroHeader(
                  p,
                  headerGrad,
                  fillHeight: true,
                ),
              ),
              Container(width: 1, color: palette.hairline),
              Expanded(
                flex: 6,
                child: ultraShortLandscape
                    ? _buildScrollableBody(
                        p,
                        sortedHobbies,
                        sharedSet,
                        palette,
                        leadingVitals: _buildVitalsStrip(p, palette),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildVitalsStrip(p, palette),
                          Expanded(
                            child: _buildScrollableBody(
                              p,
                              sortedHobbies,
                              sharedSet,
                              palette,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          );
        }

        if (constraints.maxHeight < 430) {
          return _buildScrollableBody(
            p,
            sortedHobbies,
            sharedSet,
            palette,
            leadingHero: _buildCardHeroHeader(
              p,
              headerGrad,
              fillHeight: false,
            ),
            leadingVitals: _buildVitalsStrip(p, palette),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCardHeroHeader(p, headerGrad, fillHeight: false),
            _buildVitalsStrip(p, palette),
            Expanded(
              child: _buildScrollableBody(
                p,
                sortedHobbies,
                sharedSet,
                palette,
              ),
            ),
          ],
        );
      },
    );

    if (!widget.isFrontCard) {
      return IgnorePointer(
        child: RepaintBoundary(
          child: _buildOpaqueCardShell(
            palette: palette,
            isFreeTonight: p.isFreeTonight,
            likeOpacity: 0,
            passOpacity: 0,
            child: cardContent,
          ),
        ),
      );
    }

    // Isolate GPU repaints on every drag frame strictly inside ValueListenableBuilder
    return Listener(
      onPointerDown: (evt) {
        if (!widget.isFrontCard || _animCtrl.isAnimating) return;
        _pointerDownPos = evt.position;
        _lastPointerPos = evt.position;
        _hasPointerOrigin = true;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        onPanCancel: () {
          _resetGestureLock();
          if (_dragOffset.value != Offset.zero && !_animCtrl.isAnimating) {
            _springBackToCenter();
          }
        },
        child: RepaintBoundary(
          child: ValueListenableBuilder<Offset>(
            valueListenable: _dragOffset,
            child: cardContent,
            builder: (context, offset, staticBody) {
              final angle = (offset.dx / 380).clamp(-0.32, 0.32) * 0.34;
              final likeOpacity = (offset.dx / 110).clamp(0.0, 1.0);
              final passOpacity = (-offset.dx / 110).clamp(0.0, 1.0);

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..translateByDouble(offset.dx, offset.dy, 0.0, 1.0)
                  ..rotateZ(angle),
                child: _buildOpaqueCardShell(
                  palette: palette,
                  isFreeTonight: p.isFreeTonight,
                  likeOpacity: likeOpacity,
                  passOpacity: passOpacity,
                  child: staticBody!,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildOpaqueCardShell({
    required AppPalette palette,
    required bool isFreeTonight,
    required double likeOpacity,
    required double passOpacity,
    required Widget child,
  }) {
    final Color borderColor;
    double borderWidth = 1.0;
    if (likeOpacity > 0.15) {
      borderColor = AppColors.matchGreen.withValues(alpha: 0.75);
      borderWidth = 2.0;
    } else if (passOpacity > 0.15) {
      borderColor = AppColors.danger.withValues(alpha: 0.65);
      borderWidth = 2.0;
    } else if (isFreeTonight) {
      borderColor = AppColors.brand.withValues(alpha: 0.65);
      borderWidth = 1.8;
    } else {
      borderColor = palette.hairline;
    }

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: palette.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ColoredBox(
          color: palette.card,
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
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
                          boxShadow: palette.subtleShadow,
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
                          boxShadow: palette.subtleShadow,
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
  }

  Widget _buildVitalsStrip(UserProfile p, AppPalette palette) {
    final hasReliabilityHistory = p.verifiedMeetupsCount > 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(bottom: BorderSide(color: palette.hairline)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Anti-Flake Trust & Show-Up Reliability Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: hasReliabilityHistory
                  ? palette.emeraldSoft
                  : palette.subtle,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasReliabilityHistory
                      ? Icons.verified_rounded
                      : Icons.spa_outlined,
                  size: 13.5,
                  color: hasReliabilityHistory
                      ? palette.emeraldOnSurface
                      : palette.textSecondary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    p.reliabilityLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                      color: hasReliabilityHistory
                          ? palette.emeraldOnSurface
                          : palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _vitalChip(
            Icons.workspace_premium_outlined,
            p.skillLevel.split('/').first.trim(),
            palette,
          ),
          if (p.availability.isNotEmpty)
            _vitalChip(
              Icons.schedule_rounded,
              p.availability.first.split('(').first.trim(),
              palette,
            ),
        ],
      ),
    );
  }

  Widget _buildScrollableBody(
    UserProfile p,
    List<String> sortedHobbies,
    Set<String> sharedSet,
    AppPalette palette, {
    Widget? leadingHero,
    Widget? leadingVitals,
  }) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leadingHero != null) leadingHero,
          if (leadingVitals != null) leadingVitals,
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Spontaneous "Free Tonight?" Flare Banner
                if (p.isFreeTonight) ...[
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: palette.brandSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.brand.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.bolt_rounded,
                          size: 18,
                          color: palette.brandOnSurface,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p.freeTonightText.isNotEmpty
                                ? p.freeTonightText
                                : 'Free tonight after 5 PM — tap to play!',
                            style: TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              color: palette.brandOnSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (p.likedYou) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.indigoSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.mark_chat_unread_rounded,
                          size: 18,
                          color: palette.indigoOnSurface,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            p.incomingSparkNote.isNotEmpty
                                ? p.incomingSparkNote
                                : 'Invited you to play — match for free to start chatting!',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.indigoOnSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (p.bio.trim().isNotEmpty) ...[
                  Text(
                    'Bio',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    p.bio.trim(),
                    style: TextStyle(
                      fontSize: 14.8,
                      height: 1.44,
                      fontWeight: FontWeight.w400,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Hobbies & Sports',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    if (p.sharedHobbies.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.emeraldSoft,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          '${p.sharedHobbies.length} in common',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.emeraldOnSurface,
                          ),
                        ),
                      ),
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
                          isShared: sharedSet.contains(h.toLowerCase()),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardHeroHeader(
    UserProfile p,
    List<Color> headerGrad, {
    required bool fillHeight,
  }) {
    // Clean non-truncating 2-part location badge ("Malleswaram, Bengaluru" + dedicated proximity pill)
    final locationPrimary = p.cleanLocationLabel;
    final proximityPill = p.distanceLabel.trim();
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    if (p.photos.isNotEmpty) {
      final safeIdx = _photoIndex.clamp(0, p.photos.length - 1);
      final currentPhoto = p.photos[safeIdx];
      final portraitPhotoHeight = (178.0 + 34.0 * textScale).clamp(204.0, 260.0);

      return LayoutBuilder(
        builder: (heroCtx, heroConstraints) {
          final heroWidth = heroConstraints.maxWidth.isFinite &&
                  heroConstraints.maxWidth > 0
              ? heroConstraints.maxWidth
              : 320.0;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              if (!widget.isFrontCard) return;
              if (p.photos.length > 1) {
                final localX = details.localPosition.dx;
                if (localX < heroWidth * 0.38 && safeIdx > 0) {
                  HapticFeedback.selectionClick();
                  setState(() => _photoIndex = safeIdx - 1);
                  return;
                } else if (localX > heroWidth * 0.62 &&
                    safeIdx < p.photos.length - 1) {
                  HapticFeedback.selectionClick();
                  setState(() => _photoIndex = safeIdx + 1);
                  return;
                }
              }
              widget.onTapCard?.call();
            },
            child: SizedBox(
              width: double.infinity,
              height: fillHeight ? double.infinity : portraitPhotoHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProfilePhotoImage(
                    photoData: currentPhoto,
                    fit: BoxFit.cover,
                    memCacheWidth: 720,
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
                          Colors.black.withValues(alpha: 0.38),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.84),
                        ],
                        stops: const [0.0, 0.38, 1.0],
                      ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (_, overlayBox) => SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: overlayBox.maxHeight.isFinite
                              ? overlayBox.maxHeight
                              : 0,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (p.photos.length > 1) ...[
                                    Row(
                                      children: List.generate(p.photos.length, (i) {
                                        return Expanded(
                                          child: Container(
                                            height: 3,
                                            margin: EdgeInsets.only(
                                              right: i == p.photos.length - 1
                                                  ? 0
                                                  : 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: i == safeIdx
                                                  ? Colors.white
                                                  : Colors.white
                                                      .withValues(alpha: 0.38),
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  _buildTopHeaderPills(p, proximityPill),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _buildNameAndLocationRow(p, locationPrimary),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    Widget monogramColumn({double? minHeight}) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight ?? 0),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: fillHeight
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.start,
            children: [
              _buildTopHeaderPills(p, proximityPill),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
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
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _buildNameAndLocationRow(p, locationPrimary)),
                ],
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
        height: fillHeight ? double.infinity : null,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: headerGrad,
          ),
        ),
        child: fillHeight
            ? LayoutBuilder(
                builder: (_, box) => SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: monogramColumn(
                    minHeight: box.maxHeight.isFinite ? box.maxHeight : null,
                  ),
                ),
              )
            : monogramColumn(),
      ),
    );
  }

  Widget _buildNameAndLocationRow(UserProfile p, String locationPrimary) {
    return Row(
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
                  fontSize: 22,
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
                      locationPrimary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.95),
                        fontSize: 13.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (widget.isFrontCard)
          Semantics(
            button: true,
            label: 'View ${p.name} full profile and safety options',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTapCard,
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.info_outline_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopHeaderPills(UserProfile p, String proximityPill) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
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
              Flexible(
                child: Text(
                  proximityPill.isNotEmpty ? proximityPill : 'Active after 5 PM',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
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
                color: Color(0xFF0B756C),
              ),
              const SizedBox(width: 2),
              Flexible(
                child: Text(
                  '${p.matchScore}% Match',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF0B756C),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _firstRuneUpper(String s) {
    if (s.isEmpty) return '';
    return String.fromCharCode(s.runes.first).toUpperCase();
  }

  String _initialsFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'AP';
    if (parts.length == 1) return _firstRuneUpper(parts.first);
    return _firstRuneUpper(parts.first) + _firstRuneUpper(parts.last);
  }

  Widget _vitalChip(IconData icon, String text, AppPalette palette) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: palette.textSecondary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w600,
              color: palette.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
