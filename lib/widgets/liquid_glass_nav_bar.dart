import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LiquidGlassNavItem {
  const LiquidGlassNavItem({
    required this.tooltip,
    required this.iconBuilder,
    required this.onTap,
    this.isSelectable = true,
  });

  final String tooltip;
  final Widget Function(bool isSelected, Color iconColor) iconBuilder;
  final VoidCallback onTap;
  final bool isSelectable;
}

/// iOS 26 Liquid Glass floating pill bottom navigation bar.
///
/// Matches the iOS 26 / Instagram Liquid Glass tab bar:
/// - Translucent frosted outer capsule with directional specular rim.
/// - Wide horizontal frosted-glass active pill synchronized 1:1 with
///   [pageController] for silky-smooth tab switches and horizontal swipes.
/// - Optional [isMinimized] mode for scroll-down zoom-out & scroll-up reshape.
class LiquidGlassNavBar extends StatefulWidget {
  const LiquidGlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.items,
    this.pageController,
    this.isMinimized = false,
    this.onExpandRequested,
  });

  final int selectedIndex;
  final List<LiquidGlassNavItem> items;
  final PageController? pageController;
  final bool isMinimized;
  final VoidCallback? onExpandRequested;

  @override
  State<LiquidGlassNavBar> createState() => _LiquidGlassNavBarState();
}

class _LiquidGlassNavBarState extends State<LiquidGlassNavBar> {
  int? _pressedIndex;
  double? _dragPos;
  bool _isDragging = false;

  int _nearestSelectableIndex(double pos) {
    final count = widget.items.length;
    final clamped = pos.round().clamp(0, count - 1);
    if (widget.items[clamped].isSelectable) return clamped;
    for (int offset = 1; offset < count; offset++) {
      final left = clamped - offset;
      if (left >= 0 && widget.items[left].isSelectable) return left;
      final right = clamped + offset;
      if (right < count && widget.items[right].isSelectable) return right;
    }
    return widget.selectedIndex.clamp(0, count - 1);
  }

  void _updateDragPosition(double localX, double totalWidth) {
    final count = widget.items.length;
    if (count == 0 || totalWidth <= 0) return;
    final slotWidth = totalWidth / count;
    final rawPos = (localX / slotWidth) - 0.5;
    setState(() {
      _dragPos = rawPos.clamp(0.0, (count - 1).toDouble());
      _pressedIndex = _nearestSelectableIndex(_dragPos!);
    });
  }

  void _endDrag() {
    final pos = _dragPos;
    setState(() {
      _isDragging = false;
      _dragPos = null;
      _pressedIndex = null;
    });
    if (pos == null) return;
    final target = _nearestSelectableIndex(pos);
    if (target != widget.selectedIndex) {
      HapticFeedback.selectionClick();
      widget.items[target].onTap();
    }
  }

  double? _readLivePagePos(int count) {
    final controller = widget.pageController;
    if (controller == null ||
        !controller.hasClients ||
        controller.positions.length != 1) {
      return null;
    }
    final position = controller.position;
    if (!position.haveDimensions) return null;
    final page = controller.page;
    if (page == null) return null;
    return page.clamp(0.0, (count - 1).toDouble());
  }

  Widget _buildPillAndSlots({
    required double effectivePos,
    required double bloomT,
    required double totalWidth,
    required double barHeight,
    required int count,
    required bool isDark,
    required Color selectedIconColor,
    required Color unselectedIconColor,
  }) {
    final slotWidth = totalWidth / count;
    final frac = (effectivePos - effectivePos.round()).abs();
    final stretch = math.sin(frac * math.pi);

    final basePillWidth = (slotWidth - 4).clamp(54.0, totalWidth);
    final basePillHeight = barHeight - 10.0;

    // Frame-locked liquid stretch mid-glide + subtle bloom when pressed/dragged
    final pillWidth = basePillWidth + stretch * 24.0 + bloomT * 6.0;
    final pillHeight = basePillHeight - stretch * 3.0 + bloomT * 3.0;

    final centerX = (effectivePos + 0.5) * slotWidth;
    final pillLeft = (centerX - pillWidth / 2).clamp(
      0.0,
      (totalWidth - pillWidth).clamp(0.0, double.infinity),
    );

    final lensTopAlpha = isDark
        ? (0.21 + bloomT * 0.07)
        : (0.10 + bloomT * 0.04);
    final lensBottomAlpha = isDark
        ? (0.13 + bloomT * 0.06)
        : (0.06 + bloomT * 0.03);
    final borderAlpha = isDark ? (0.16 + bloomT * 0.14) : 0.55;

    return Stack(
      alignment: Alignment.center,
      children: [
        // Frame-locked iOS 26 Liquid Glass active capsule (no nested AnimatedContainer)
        Positioned(
          left: pillLeft,
          child: Container(
            width: pillWidth,
            height: pillHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  (isDark ? Colors.white : Colors.black)
                      .withValues(alpha: lensTopAlpha),
                  (isDark ? Colors.white : Colors.black)
                      .withValues(alpha: lensBottomAlpha),
                ],
              ),
              borderRadius: BorderRadius.circular(pillHeight / 2),
              border: Border.all(
                color: Colors.white.withValues(alpha: borderAlpha),
                width: 0.8,
              ),
            ),
          ),
        ),

        // Icon Slots
        Row(
          children: List.generate(count, (i) {
            final item = widget.items[i];
            final isSelected =
                item.isSelectable && i == widget.selectedIndex;
            final isPressed = _pressedIndex == i;

            return Expanded(
              child: Tooltip(
                message: item.tooltip,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => setState(() => _pressedIndex = i),
                  onTapCancel: () => setState(() => _pressedIndex = null),
                  onTapUp: (_) => setState(() => _pressedIndex = null),
                  onTap: () {
                    if (widget.isMinimized &&
                        widget.onExpandRequested != null) {
                      widget.onExpandRequested!();
                      return;
                    }
                    HapticFeedback.selectionClick();
                    item.onTap();
                  },
                  child: Center(
                    child: AnimatedScale(
                      scale: isPressed ? 0.90 : (isSelected ? 1.05 : 1.0),
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      child: item.iconBuilder(
                        isSelected,
                        isSelected ? selectedIconColor : unselectedIconColor,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();

    final outerBg = isDark
        ? const Color(0xFF101014).withValues(alpha: 0.62)
        : Colors.white.withValues(alpha: 0.68);
    final selectedIconColor =
        isDark ? Colors.white : const Color(0xFF0F172A);
    final unselectedIconColor = isDark
        ? Colors.white.withValues(alpha: 0.86)
        : const Color(0xFF0F172A).withValues(alpha: 0.72);

    const double fullHeight = 62.0;
    const double minimizedHeight = 52.0;
    final double barHeight =
        widget.isMinimized ? minimizedHeight : fullHeight;
    final double horizontalInset = widget.isMinimized ? 42.0 : 18.0;

    return RepaintBoundary(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 300),
        curve: Curves.fastEaseInToSlowEaseOut,
        padding: EdgeInsets.symmetric(horizontal: horizontalInset),
        child: AnimatedScale(
          scale: widget.isMinimized ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.fastEaseInToSlowEaseOut,
          child: GestureDetector(
            onTap: widget.isMinimized ? widget.onExpandRequested : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.fastEaseInToSlowEaseOut,
              height: barHeight,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(barHeight / 2),
                boxShadow: [
                  BoxShadow(
                    color:
                        Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(barHeight / 2),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: CustomPaint(
                    painter: _SpecularRimPainter(
                      radius: barHeight / 2,
                      isDark: isDark,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: outerBg,
                        borderRadius: BorderRadius.circular(barHeight / 2),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final totalWidth = constraints.maxWidth;
                          final targetIndex = widget.selectedIndex
                              .clamp(0, count - 1)
                              .toDouble();
                          final isInteracting =
                              _isDragging || _pressedIndex != null;

                          return GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onHorizontalDragStart: widget.isMinimized
                                ? null
                                : (details) {
                                    HapticFeedback.selectionClick();
                                    setState(() => _isDragging = true);
                                    _updateDragPosition(
                                      details.localPosition.dx,
                                      totalWidth,
                                    );
                                  },
                            onHorizontalDragUpdate: widget.isMinimized
                                ? null
                                : (details) {
                                    _updateDragPosition(
                                      details.localPosition.dx,
                                      totalWidth,
                                    );
                                  },
                            onHorizontalDragEnd:
                                widget.isMinimized ? null : (_) => _endDrag(),
                            onHorizontalDragCancel:
                                widget.isMinimized ? null : _endDrag,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                end: isInteracting ? 1.0 : 0.0,
                              ),
                              duration: const Duration(milliseconds: 140),
                              curve: Curves.easeOutCubic,
                              builder: (context, bloomT, _) {
                                if (_isDragging && _dragPos != null) {
                                  return TweenAnimationBuilder<double>(
                                    tween: Tween<double>(end: _dragPos!),
                                    duration: const Duration(milliseconds: 50),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, dragAnimPos, _) =>
                                        _buildPillAndSlots(
                                      effectivePos: dragAnimPos,
                                      bloomT: bloomT,
                                      totalWidth: totalWidth,
                                      barHeight: barHeight,
                                      count: count,
                                      isDark: isDark,
                                      selectedIconColor: selectedIconColor,
                                      unselectedIconColor: unselectedIconColor,
                                    ),
                                  );
                                }

                                final controller = widget.pageController;
                                if (controller != null) {
                                  return AnimatedBuilder(
                                    animation: controller,
                                    builder: (context, _) {
                                      final livePos =
                                          _readLivePagePos(count) ??
                                              targetIndex;
                                      return _buildPillAndSlots(
                                        effectivePos: livePos,
                                        bloomT: bloomT,
                                        totalWidth: totalWidth,
                                        barHeight: barHeight,
                                        count: count,
                                        isDark: isDark,
                                        selectedIconColor: selectedIconColor,
                                        unselectedIconColor:
                                            unselectedIconColor,
                                      );
                                    },
                                  );
                                }

                                return TweenAnimationBuilder<double>(
                                  tween: Tween<double>(end: targetIndex),
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.fastEaseInToSlowEaseOut,
                                  builder: (context, animPos, _) =>
                                      _buildPillAndSlots(
                                    effectivePos: animPos,
                                    bloomT: bloomT,
                                    totalWidth: totalWidth,
                                    barHeight: barHeight,
                                    count: count,
                                    isDark: isDark,
                                    selectedIconColor: selectedIconColor,
                                    unselectedIconColor: unselectedIconColor,
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecularRimPainter extends CustomPainter {
  const _SpecularRimPainter({
    required this.radius,
    required this.isDark,
  });

  final double radius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(radius),
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.34),
                Colors.white.withValues(alpha: 0.08),
                Colors.white.withValues(alpha: 0.20),
              ]
            : [
                Colors.white.withValues(alpha: 0.95),
                Colors.white.withValues(alpha: 0.45),
                Colors.white.withValues(alpha: 0.85),
              ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.isDark != isDark;
}
