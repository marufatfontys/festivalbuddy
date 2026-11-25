import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/arcade_style.dart';

/// Animated, transparent pixel-art AI Buddy avatar matching the Festival Buddy
/// app icon, with natural blinking, gentle floating bob/sway, and subtle pulse.
class AnimatedAiBuddy extends StatefulWidget {
  const AnimatedAiBuddy({
    super.key,
    this.onTap,
    this.size = 46,
    this.showLabel = true,
  });

  final VoidCallback? onTap;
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
    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final animatedAvatar = AnimatedBuilder(
      animation: Listenable.merge([_idleController, _blinkController]),
      builder: (context, _) {
        final angle = _idleController.value * 2 * math.pi;
        final bobY = math.sin(angle) * 2.2;
        final tilt = math.sin(angle * 0.5 + 0.4) * 0.035;
        final pulse = math.sin(angle * 2) * 0.5 + 0.5;
        final blink = _computeBlinkAmount(_blinkController.value);

        return Transform.translate(
          offset: Offset(0, bobY),
          child: Transform.rotate(
            angle: tilt,
            child: SizedBox(
              width: widget.size * (20 / 17),
              height: widget.size,
              child: CustomPaint(
                painter: _BuddyIconPixelPainter(
                  blink: blink,
                  pulse: pulse,
                ),
              ),
            ),
          ),
        );
      },
    );

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        animatedAvatar,
        if (widget.showLabel) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark
                    ? ArcadeStyle.cyan.withValues(alpha: 0.75)
                    : const Color(0xFF0E7490).withValues(alpha: 0.85),
                width: 1.4,
              ),
            ),
            child: Text(
              'AI Buddy',
              style: ArcadeStyle.body(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? ArcadeStyle.cyan : const Color(0xFF0E7490),
              ),
            ),
          ),
        ],
      ],
    );

    if (widget.onTap == null) {
      return content;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapCancel: () => setState(() => _isPressed = false),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutBack,
        child: content,
      ),
    );
  }
}

class _BuddyIconPixelPainter extends CustomPainter {
  _BuddyIconPixelPainter({
    required this.blink,
    required this.pulse,
  });

  final double blink;
  final double pulse;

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
    final antennaCyan = Color.lerp(
      const Color(0xFF00E5FF),
      const Color(0xFF80F8FF),
      pulse,
    )!;
    const pink = Color(0xFFFF0088);
    const yellow = Color(0xFFFFE600);

    // 1. Antennas (top-left & top-right)
    px(4, 0, outline, w: 3, h: 3);
    px(5, 1, antennaCyan);
    px(5, 3, outline);

    px(13, 0, outline, w: 3, h: 3);
    px(14, 1, antennaCyan);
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
    // Leg outlines
    px(3, 14, outline, w: 3, h: 2);
    px(6, 14, outline, w: 3, h: 3);
    px(11, 14, outline, w: 3, h: 3);
    px(14, 14, outline, w: 3, h: 2);

    // 4. Cyan buddy fill
    // Two ear-horns
    px(7, 6, cyan, w: 1, h: 2);
    px(12, 6, cyan, w: 1, h: 2);
    // Main body
    px(6, 7, cyan, w: 8, h: 7);
    px(4, 9, cyan, w: 12, h: 5);
    // 4 little legs
    px(4, 14, cyan, w: 2, h: 1);
    px(7, 14, cyan, w: 2, h: 2);
    px(11, 14, cyan, w: 2, h: 2);
    px(14, 14, cyan, w: 2, h: 1);

    // 5. Left & Right Headphone Earcups (outlined)
    px(1, 7, outline, w: 3, h: 7);
    px(0, 8, outline, w: 2, h: 5);
    px(1, 9, pink, w: 1, h: 3);
    px(2, 8, yellow, w: 1, h: 5);

    px(16, 7, outline, w: 3, h: 7);
    px(18, 8, outline, w: 2, h: 5);
    px(18, 9, pink, w: 1, h: 3);
    px(17, 8, yellow, w: 1, h: 5);

    // 6. Animated Eyes (blink shrinks 2px -> 1px line)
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
    return oldDelegate.blink != blink || oldDelegate.pulse != pulse;
  }
}
