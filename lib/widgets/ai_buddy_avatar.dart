import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/arcade_style.dart';

/// Animated, transparent pixel-art AI Buddy avatar with natural blinking,
/// gentle floating bob/sway, and subtle arm/headphone movement.
class AnimatedAiBuddy extends StatefulWidget {
  const AnimatedAiBuddy({
    super.key,
    required this.onTap,
    this.size = 66,
    this.showLabel = true,
  });

  final VoidCallback onTap;
  final double size;
  final bool showLabel;

  @override
  State<AnimatedAiBuddy> createState() => _AnimatedAiBuddyState();
}

class _AnimatedAiBuddyState extends State<AnimatedAiBuddy>
    with TickerProviderStateMixin {
  late final AnimationController _idleController;
  late final AnimationController _blinkController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    // Continuous 2.8s idle loop for bobbing, swaying, and subtle wave
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    // Periodic blink loop every 3.4s
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _idleController.dispose();
    _blinkController.dispose();
    super.dispose();
  }

  /// Returns 0.0 (open) -> 1.0 (closed) for natural quick blinks.
  double _computeBlinkAmount(double t) {
    // Primary blink around t = 0.72..0.78
    if (t >= 0.72 && t <= 0.78) {
      final local = (t - 0.72) / 0.06;
      return math.sin(local * math.pi);
    }
    // Occasional quick second blink around t = 0.82..0.87
    if (t >= 0.82 && t <= 0.87) {
      final local = (t - 0.82) / 0.05;
      return math.sin(local * math.pi);
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapCancel: () => setState(() => _isPressed = false),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutBack,
        child: AnimatedBuilder(
          animation: Listenable.merge([_idleController, _blinkController]),
          builder: (context, _) {
            final idle = _idleController.value;
            final angle = idle * 2 * math.pi;
            final bobY = math.sin(angle) * 3.5;
            final tilt = math.sin(angle * 0.5 + 0.4) * 0.045;
            final wave = math.sin(angle * 2) * 0.5 + 0.5; // 0..1
            final pulse = math.sin(angle * 2 + math.pi / 2) * 0.5 + 0.5;
            final blink = _computeBlinkAmount(_blinkController.value);

            // Shadow shrinks slightly as buddy bobs higher
            final shadowScale = 1.0 - (bobY / 24.0);

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.translate(
                  offset: Offset(0, bobY),
                  child: Transform.rotate(
                    angle: tilt,
                    child: SizedBox(
                      width: widget.size,
                      height: widget.size,
                      child: CustomPaint(
                        painter: _AiBuddyPixelPainter(
                          blink: blink,
                          wave: wave,
                          pulse: pulse,
                          isDark: isDark,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                // Subtle floating ground shadow
                Transform.scale(
                  scaleX: shadowScale,
                  scaleY: 1.0,
                  child: Container(
                    width: widget.size * 0.56,
                    height: 5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: (isDark ? Colors.black : const Color(0xFF0F172A))
                          .withValues(alpha: isDark ? 0.45 : 0.16),
                    ),
                  ),
                ),
                if (widget.showLabel) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: (isDark
                              ? const Color(0xFF121024)
                              : Colors.white)
                          .withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: ArcadeStyle.cyan.withValues(
                          alpha: isDark ? 0.75 : 0.9,
                        ),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.35 : 0.12,
                          ),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      'AI Buddy',
                      style: ArcadeStyle.body(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? ArcadeStyle.cyan
                            : const Color(0xFF0E7490),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AiBuddyPixelPainter extends CustomPainter {
  _AiBuddyPixelPainter({
    required this.blink,
    required this.wave,
    required this.pulse,
    required this.isDark,
  });

  final double blink; // 0 = open, 1 = closed
  final double wave; // 0..1 subtle arm bounce
  final double pulse; // 0..1 subtle headphone glow
  final bool isDark;

  // 16x16 pixel grid coordinate helper
  static const int _grid = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _grid;

    void px(int x, int y, Color color, {int w = 1, int h = 1}) {
      final paint = Paint()
        ..color = color
        ..isAntiAlias = false;
      canvas.drawRect(
        Rect.fromLTWH(
          x * cell,
          y * cell,
          w * cell + 0.35,
          h * cell + 0.35,
        ),
        paint,
      );
    }

    const outline = Color(0xFF0F172A);
    const bodyYellow = Color(0xFFFACC15);
    const bodyHighlight = Color(0xFFFEF08A);
    const bodyShade = Color(0xFFEAB308);
    const headBand = Color(0xFFD946EF);
    const headBandDark = Color(0xFFA21CAF);
    const shades = Color(0xFF0F172A);
    const cyanEye = Color(0xFF22D3EE);
    final phoneAccent = Color.lerp(
      const Color(0xFF22D3EE),
      const Color(0xFF67E8F9),
      pulse,
    )!;

    // Subtle dark outline halo in light mode so yellow pops cleanly
    if (!isDark) {
      px(4, 3, outline, w: 8, h: 1);
      px(3, 4, outline, w: 10, h: 7);
    }

    // Headphone top band
    px(5, 1, headBandDark, w: 6, h: 1);
    px(4, 2, headBand, w: 8, h: 1);
    px(3, 3, headBand, w: 2, h: 2);
    px(11, 3, headBand, w: 2, h: 2);

    // Headphone ear cups (left & right)
    px(1, 5, headBandDark, w: 2, h: 4);
    px(2, 5, headBand, w: 1, h: 4);
    px(1, 6, phoneAccent, w: 1, h: 2);

    px(13, 5, headBandDark, w: 2, h: 4);
    px(13, 5, headBand, w: 1, h: 4);
    px(14, 6, phoneAccent, w: 1, h: 2);

    // Character yellow head/body
    px(4, 3, bodyYellow, w: 8, h: 9);
    px(3, 4, bodyYellow, w: 10, h: 7);
    // Subtle top highlight & bottom shade
    px(5, 3, bodyHighlight, w: 6, h: 1);
    px(4, 11, bodyShade, w: 8, h: 1);

    // Sunglasses frame
    px(3, 5, shades, w: 10, h: 3);
    px(4, 8, shades, w: 3, h: 1);
    px(9, 8, shades, w: 3, h: 1);

    // Animated eyes inside glasses (blink closes vertically)
    if (blink < 0.55) {
      // Open bright cyan pixel eyes
      px(5, 6, cyanEye, w: 2, h: 2);
      px(9, 6, cyanEye, w: 2, h: 2);
      // Tiny sparkle pixel
      px(5, 6, Colors.white, w: 1, h: 1);
      px(9, 6, Colors.white, w: 1, h: 1);
    } else {
      // Closed blink line
      px(5, 7, cyanEye, w: 2, h: 1);
      px(9, 7, cyanEye, w: 2, h: 1);
    }

    // Cute pixel smile
    px(6, 9, outline, w: 1, h: 1);
    px(7, 10, outline, w: 2, h: 1);
    px(9, 9, outline, w: 1, h: 1);

    // Left arm (subtle wave offset)
    final leftArmY = wave > 0.5 ? 9 : 10;
    px(2, leftArmY, bodyShade, w: 1, h: 2);
    px(3, 10, bodyYellow, w: 1, h: 1);

    // Right arm (waves slightly higher in opposite phase)
    final rightArmY = wave > 0.5 ? 8 : 9;
    px(13, rightArmY, bodyYellow, w: 1, h: 2);
    px(14, rightArmY - 1, bodyHighlight, w: 1, h: 1);

    // Little feet
    px(5, 12, bodyShade, w: 2, h: 2);
    px(9, 12, bodyShade, w: 2, h: 2);
    px(4, 13, outline, w: 3, h: 1);
    px(9, 13, outline, w: 3, h: 1);
  }

  @override
  bool shouldRepaint(covariant _AiBuddyPixelPainter oldDelegate) {
    return oldDelegate.blink != blink ||
        oldDelegate.wave != wave ||
        oldDelegate.pulse != pulse ||
        oldDelegate.isDark != isDark;
  }
}
