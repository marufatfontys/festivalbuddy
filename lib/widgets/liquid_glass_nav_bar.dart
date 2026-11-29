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
/// - Wide horizontal frosted-glass active pill that glides, stretches
///   mid-flight, and blooms/reshapes on tap or horizontal drag scrubbing.
/// - Optional [isMinimized] mode for scroll-down zoom-out & scroll-up reshape.
class LiquidGlassNavBar extends StatefulWidget {
  const LiquidGlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.items,
    this.isMinimized = false,
    this.onExpandRequested,
  });

  final int selectedIndex;
  final List<LiquidGlassNavItem> items;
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

    return AnimatedPadding(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(horizontal: horizontalInset),
      child: AnimatedScale(
        scale: widget.isMinimized ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        child: GestureDetector(
          onTap: widget.isMinimized ? widget.onExpandRequested : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            height: barHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(barHeight / 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(barHeight / 2),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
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
                        final slotWidth = constraints.maxWidth / count;
                        final targetIndex = widget.selectedIndex
                            .clamp(0, count - 1)
                            .toDouble();
                        final activeTarget = _dragPos ?? targetIndex;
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
                                    constraints.maxWidth,
                                  );
                                },
                          onHorizontalDragUpdate: widget.isMinimized
                              ? null
                              : (details) {
                                  _updateDragPosition(
                                    details.localPosition.dx,
                                    constraints.maxWidth,
                                  );
                                },
                          onHorizontalDragEnd:
                              widget.isMinimized ? null : (_) => _endDrag(),
                          onHorizontalDragCancel:
                              widget.isMinimized ? null : _endDrag,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: activeTarget),
                            duration: Duration(
                              milliseconds: _isDragging ? 60 : 290,
                            ),
                            curve: Curves.easeOutCubic,
                            builder: (context, animPos, _) {
                              final travelDelta = (animPos - activeTarget)
                                  .abs()
                                  .clamp(0.0, 1.0);
                              final basePillWidth = (slotWidth - 4)
                                  .clamp(54.0, constraints.maxWidth);
                              final basePillHeight = barHeight - 10.0;

                              // Liquid stretch mid-glide + bloom when pressed/dragged
                              final pillWidth = basePillWidth +
                                  travelDelta * 22.0 +
                                  (isInteracting ? 6.0 : 0.0);
                              final pillHeight = basePillHeight -
                                  travelDelta * 3.0 +
                                  (isInteracting ? 3.0 : 0.0);

                              final centerX = (animPos + 0.5) * slotWidth;
                              final pillLeft = (centerX - pillWidth / 2).clamp(
                                0.0,
                                (constraints.maxWidth - pillWidth)
                                    .clamp(0.0, double.infinity),
                              );

                              final lensTopAlpha = isDark
                                  ? (isInteracting ? 0.28 : 0.21)
                                  : (isInteracting ? 0.14 : 0.10);
                              final lensBottomAlpha = isDark
                                  ? (isInteracting ? 0.19 : 0.13)
                                  : (isInteracting ? 0.09 : 0.06);

                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Gliding iOS 26 Liquid Glass active capsule
                                  Positioned(
                                    left: pillLeft,
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      curve: Curves.easeOutCubic,
                                      width: pillWidth,
                                      height: pillHeight,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            (isDark
                                                    ? Colors.white
                                                    : Colors.black)
                                                .withValues(
                                                    alpha: lensTopAlpha),
                                            (isDark
                                                    ? Colors.white
                                                    : Colors.black)
                                                .withValues(
                                                    alpha: lensBottomAlpha),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(
                                            pillHeight / 2),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: isDark
                                                ? (isInteracting ? 0.30 : 0.16)
                                                : 0.55,
                                          ),
                                          width: 0.8,
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Icon Slots
                                  Row(
                                    children: List.generate(count, (i) {
                                      final item = widget.items[i];
                                      final isSelected = item.isSelectable &&
                                          i == widget.selectedIndex;
                                      final isPressed = _pressedIndex == i;

                                      return Expanded(
                                        child: Tooltip(
                                          message: item.tooltip,
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTapDown: (_) => setState(
                                                () => _pressedIndex = i),
                                            onTapCancel: () => setState(
                                                () => _pressedIndex = null),
                                            onTapUp: (_) => setState(
                                                () => _pressedIndex = null),
                                            onTap: () {
                                              if (widget.isMinimized &&
                                                  widget.onExpandRequested !=
                                                      null) {
                                                widget.onExpandRequested!();
                                                return;
                                              }
                                              HapticFeedback.selectionClick();
                                              item.onTap();
                                            },
                                            child: Center(
                                              child: AnimatedScale(
                                                scale: isPressed
                                                    ? 0.90
                                                    : (isSelected ? 1.05 : 1.0),
                                                duration: const Duration(
                                                    milliseconds: 160),
                                                curve: Curves.easeOutCubic,
                                                child: item.iconBuilder(
                                                  isSelected,
                                                  isSelected
                                                      ? selectedIconColor
                                                      : unselectedIconColor,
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
