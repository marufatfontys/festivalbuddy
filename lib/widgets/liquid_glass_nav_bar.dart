import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/arcade_style.dart';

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

/// iOS 26/27-inspired Liquid Glass floating pill bottom navigation bar.
/// Blurs scrolling content behind a frosted pill and glides a liquid-morphing
/// selection circle smoothly across tabs with subtle haptic & scale feedback.
class LiquidGlassNavBar extends StatefulWidget {
  const LiquidGlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.items,
  });

  final int selectedIndex;
  final List<LiquidGlassNavItem> items;

  @override
  State<LiquidGlassNavBar> createState() => _LiquidGlassNavBarState();
}

class _LiquidGlassNavBarState extends State<LiquidGlassNavBar> {
  int? _pressedIndex;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();

    final glassBg = isDark
        ? const Color(0xFF141126).withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.76);
    final glassBorder = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.92);
    final pillAccent = ArcadeStyle.yellow;
    final selectedIconColor = const Color(0xFF0F172A);
    final unselectedIconColor = isDark
        ? Colors.white.withValues(alpha: 0.86)
        : const Color(0xFF0F172A).withValues(alpha: 0.82);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: glassBg,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: glassBorder, width: 1.3),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slotWidth = constraints.maxWidth / count;
                  final targetIndex =
                      widget.selectedIndex.clamp(0, count - 1).toDouble();

                  return TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: targetIndex),
                    duration: const Duration(milliseconds: 340),
                    curve: Curves.easeOutBack,
                    builder: (context, animPos, _) {
                      // Liquid stretch during transition between tabs
                      final travelDelta =
                          (animPos - targetIndex).abs().clamp(0.0, 1.0);
                      final pillWidth = 52.0 + travelDelta * 20.0;
                      final pillHeight = 52.0 - travelDelta * 4.0;
                      final centerX = (animPos + 0.5) * slotWidth;
                      final pillLeft = (centerX - pillWidth / 2)
                          .clamp(0.0, constraints.maxWidth - pillWidth);

                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Gliding iOS Liquid Glass Selection Lens
                          Positioned(
                            left: pillLeft,
                            child: Container(
                              width: pillWidth,
                              height: pillHeight,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    pillAccent,
                                    const Color(0xFFF59E0B),
                                  ],
                                ),
                                borderRadius:
                                    BorderRadius.circular(pillHeight / 2),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: pillAccent.withValues(
                                        alpha: isDark ? 0.38 : 0.32),
                                    blurRadius: 14,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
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
                                    onTapDown: (_) =>
                                        setState(() => _pressedIndex = i),
                                    onTapCancel: () =>
                                        setState(() => _pressedIndex = null),
                                    onTapUp: (_) =>
                                        setState(() => _pressedIndex = null),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      item.onTap();
                                    },
                                    child: Center(
                                      child: AnimatedScale(
                                        scale: isPressed
                                            ? 0.86
                                            : (isSelected ? 1.06 : 1.0),
                                        duration:
                                            const Duration(milliseconds: 160),
                                        curve: Curves.easeOutBack,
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
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
