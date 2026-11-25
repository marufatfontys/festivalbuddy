import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Transparent pixel-art Buddy icon that walks slowly left and right between
/// the screen corners while looking forward, blinking, and opening AI Buddy
/// chat when tapped.
class AnimatedAiBuddy extends StatefulWidget {
  const AnimatedAiBuddy({
    super.key,
    this.onTap,
    this.size = 44,
  });

  final VoidCallback? onTap;
  final double size;

  @override
  State<AnimatedAiBuddy> createState() => _AnimatedAiBuddyState();
}

class _AnimatedAiBuddyState extends State<AnimatedAiBuddy>
    with TickerProviderStateMixin {
  late final AnimationController _walkController;
  late final AnimationController _stepController;
  late final AnimationController _blinkController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    // Slow patrol from left corner to right corner and back
    _walkController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 11),
    )..repeat(reverse: true);

    // Gentle stepping cadence for the pixel legs
    _stepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )..repeat();

    // Natural front-facing eye blink every 3.4s
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _walkController.dispose();
    _stepController.dispose();
    _blinkController.dispose();
    super.dispose();
  }

  double _computeBlinkAmount(double t) {
    if (t >= 0.72 && t <= 0.78) {
      return math.sin(((t - 0.72) / 0.06) * math.pi);
    }
    if (t >= 0.82 && t <= 0.87) {
      return math.sin(((t - 0.82) / 0.05) * math.pi);
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final avatarWidth = widget.size * (20 / 17);
    const edgePadding = 12.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final travelWidth =
            (totalWidth - avatarWidth - edgePadding * 2).clamp(0.0, double.infinity);

        return SizedBox(
          width: totalWidth,
          height: widget.size + 4,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _walkController,
              _stepController,
              _blinkController,
            ]),
            builder: (context, _) {
              final walkProgress =
                  Curves.easeInOutSine.transform(_walkController.value);
              final leftOffset = edgePadding + travelWidth * walkProgress;
              final stepPhase = _stepController.value;
              final blink = _computeBlinkAmount(_blinkController.value);

              return Stack(
                children: [
                  Positioned(
                    left: leftOffset,
                    top: 2,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _isPressed = true),
                      onTapCancel: () => setState(() => _isPressed = false),
                      onTapUp: (_) => setState(() => _isPressed = false),
                      onTap: widget.onTap,
                      child: AnimatedScale(
                        scale: _isPressed ? 0.90 : 1.0,
                        duration: const Duration(milliseconds: 110),
                        curve: Curves.easeOutBack,
                        child: SizedBox(
                          width: avatarWidth,
                          height: widget.size,
                          child: CustomPaint(
                            painter: _BuddyIconPixelPainter(
                              blink: blink,
                              stepPhase: stepPhase,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _BuddyIconPixelPainter extends CustomPainter {
  _BuddyIconPixelPainter({
    required this.blink,
    required this.stepPhase,
  });

  final double blink;
  final double stepPhase;

  static const int _cols = 20;
  static const int _rows = 17;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / _cols;
    final ch = size.height / _rows;

    void px(int x, int y, Color color, {int w = 1, int h = 1}) {
      final paint = Paint()
        ..color = color
        ..isAntiAlias = false;
      canvas.drawRect(
        Rect.fromLTWH(
          x * cw,
          y * ch,
          w * cw + 0.3,
          h * ch + 0.3,
        ),
        paint,
      );
    }

    const outline = Color(0xFF0F0A14);
    const cyan = Color(0xFF00F0FF);
    const pink = Color(0xFFFF0088);
    const yellow = Color(0xFFFFE600);

    // Alternating leg lift for a gentle pixel walk
    final leftLift = stepPhase < 0.5 ? 1 : 0;
    final rightLift = stepPhase >= 0.5 ? 1 : 0;

    // 1. Antennas (top-left & top-right)
    px(4, 0, outline, w: 3, h: 3);
    px(5, 1, cyan);
    px(5, 3, outline);

    px(13, 0, outline, w: 3, h: 3);
    px(14, 1, cyan);
    px(14, 3, outline);

    // 2. Headphone band
    px(6, 3, outline, w: 8, h: 2);
    px(4, 4, outline, w: 2, h: 2);
    px(14, 4, outline, w: 2, h: 2);
    px(3, 5, outline, w: 2, h: 3);
    px(15, 5, outline, w: 2, h: 3);

    // 3. Cyan buddy body outline (behind cyan fill)
    px(6, 5, outline, w: 3, h: 2);
    px(11, 5, outline, w: 3, h: 2);
    px(8, 6, outline, w: 4, h: 2);
    px(5, 7, outline, w: 10, h: 7);
    px(3, 8, outline, w: 14, h: 6);

    // Leg outlines (animated step)
    px(3, 14 - leftLift, outline, w: 3, h: 2);
    px(6, 14 - rightLift, outline, w: 3, h: 3);
    px(11, 14 - leftLift, outline, w: 3, h: 3);
    px(14, 14 - rightLift, outline, w: 3, h: 2);

    // 4. Cyan buddy fill
    px(7, 6, cyan, w: 1, h: 2);
    px(12, 6, cyan, w: 1, h: 2);
    px(6, 7, cyan, w: 8, h: 7);
    px(4, 9, cyan, w: 12, h: 5);

    // 4 little legs (animated step)
    px(4, 14 - leftLift, cyan, w: 2, h: 1);
    px(7, 14 - rightLift, cyan, w: 2, h: 2);
    px(11, 14 - leftLift, cyan, w: 2, h: 2);
    px(14, 14 - rightLift, cyan, w: 2, h: 1);

    // 5. Left & Right Headphone Earcups (outlined)
    px(1, 7, outline, w: 3, h: 7);
    px(0, 8, outline, w: 2, h: 5);
    px(1, 9, pink, w: 1, h: 3);
    px(2, 8, yellow, w: 1, h: 5);

    px(16, 7, outline, w: 3, h: 7);
    px(18, 8, outline, w: 2, h: 5);
    px(18, 9, pink, w: 1, h: 3);
    px(17, 8, yellow, w: 1, h: 5);

    // 6. Front-facing Animated Eyes (blink shrinks 2px -> 1px line)
    if (blink < 0.55) {
      px(7, 9, outline, w: 1, h: 2);
      px(12, 9, outline, w: 1, h: 2);
    } else {
      px(7, 10, outline, w: 1, h: 1);
      px(12, 10, outline, w: 1, h: 1);
    }

    // 7. Pink cheeks
    px(5, 11, pink, w: 2, h: 1);
    px(13, 11, pink, w: 2, h: 1);

    // 8. Cute pixel smile
    px(8, 11, outline);
    px(9, 12, outline, w: 2, h: 1);
    px(11, 11, outline);
  }

  @override
  bool shouldRepaint(covariant _BuddyIconPixelPainter oldDelegate) {
    return oldDelegate.blink != blink || oldDelegate.stepPhase != stepPhase;
  }
}
