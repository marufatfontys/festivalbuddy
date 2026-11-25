import 'package:flutter/material.dart';

/// Pixel-art circular monster avatar matching the Community design assets
/// (`profile-cyan.png` and `profile-purple.png`), rendered in pure Dart so
/// it remains 100% Shorebird OTA patchable.
class PixelMonsterAvatar extends StatelessWidget {
  const PixelMonsterAvatar({
    super.key,
    required this.isPurple,
    this.size = 60,
  });

  final bool isPurple;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PixelMonsterPainter(isPurple: isPurple),
      ),
    );
  }
}

class _PixelMonsterPainter extends CustomPainter {
  _PixelMonsterPainter({required this.isPurple});

  final bool isPurple;

  static const int _grid = 22;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _grid;

    void px(int x, int y, Color color, {int w = 1, int h = 1}) {
      final paint = Paint()
        ..color = color
        ..isAntiAlias = false;
      canvas.drawRect(
        Rect.fromLTWH(x * cell, y * cell, w * cell + 0.35, h * cell + 0.35),
        paint,
      );
    }

    const bgDark = Color(0xFF0A0418);
    const cyan = Color(0xFF00F0FF);
    const pink = Color(0xFFFF0088);
    const yellow = Color(0xFFFFE600);
    const purple = Color(0xFF9300FF);

    final outerRing = isPurple ? yellow : pink;
    const innerRing = cyan;

    // Circular pixel badge background
    const cx = 10.5;
    const cy = 10.5;
    for (int y = 0; y < _grid; y++) {
      for (int x = 0; x < _grid; x++) {
        final dx = x - cx;
        final dy = y - cy;
        final distSq = dx * dx + dy * dy;
        if (distSq <= 105 && distSq > 86) {
          px(x, y, outerRing);
        } else if (distSq <= 86 && distSq > 70) {
          px(x, y, innerRing);
        } else if (distSq <= 70) {
          px(x, y, bgDark);
        }
      }
    }

    if (!isPurple) {
      // === CYAN MONSTER (profile-cyan) ===
      // Cyan antennas
      px(7, 3, cyan, w: 2, h: 2);
      px(8, 5, cyan, w: 1, h: 2);
      px(13, 3, cyan, w: 2, h: 2);
      px(13, 5, cyan, w: 1, h: 2);

      // Yellow headphone arch
      px(9, 6, yellow, w: 4, h: 1);
      px(7, 7, yellow, w: 2, h: 1);
      px(13, 7, yellow, w: 2, h: 1);
      px(6, 8, yellow, w: 1, h: 2);
      px(15, 8, yellow, w: 1, h: 2);

      // Headphone earcups (yellow + pink outer)
      px(4, 11, pink, w: 1, h: 3);
      px(5, 10, yellow, w: 2, h: 5);
      px(17, 11, pink, w: 1, h: 3);
      px(15, 10, yellow, w: 2, h: 5);

      // Cyan body
      px(8, 7, cyan, w: 6, h: 9);
      px(7, 8, cyan, w: 8, h: 7);
      px(6, 10, cyan, w: 10, h: 5);
      // Arms & feet
      px(5, 14, cyan, w: 2, h: 2);
      px(15, 14, cyan, w: 2, h: 2);
      px(7, 16, cyan, w: 2, h: 2);
      px(10, 16, cyan, w: 2, h: 2);
      px(13, 16, cyan, w: 2, h: 2);

      // Happy curved eyes
      px(8, 10, bgDark, w: 2, h: 1);
      px(7, 11, bgDark, w: 1, h: 1);
      px(9, 11, bgDark, w: 1, h: 1);

      px(12, 10, bgDark, w: 2, h: 1);
      px(12, 11, bgDark, w: 1, h: 1);
      px(14, 11, bgDark, w: 1, h: 1);

      // Pink cheeks
      px(7, 12, pink, w: 2, h: 2);
      px(13, 12, pink, w: 2, h: 2);

      // Open happy mouth with pink tongue
      px(9, 12, bgDark, w: 4, h: 1);
      px(10, 13, pink, w: 2, h: 2);
      px(9, 13, bgDark, w: 1, h: 1);
      px(12, 13, bgDark, w: 1, h: 1);
      px(10, 14, bgDark, w: 2, h: 1);
    } else {
      // === PURPLE MONSTER (profile-purple) ===
      // Pink-tipped yellow antennas
      px(7, 4, pink, w: 2, h: 1);
      px(8, 5, yellow, w: 1, h: 2);
      px(13, 4, pink, w: 2, h: 1);
      px(13, 5, yellow, w: 1, h: 2);

      // Yellow horn/ear accents
      px(6, 8, yellow, w: 2, h: 1);
      px(5, 9, yellow, w: 2, h: 1);
      px(14, 8, yellow, w: 2, h: 1);
      px(15, 9, yellow, w: 2, h: 1);

      // Purple body
      px(8, 7, purple, w: 6, h: 9);
      px(7, 8, purple, w: 8, h: 8);
      px(6, 10, purple, w: 10, h: 5);
      // Arms & feet
      px(5, 12, purple, w: 2, h: 2);
      px(15, 12, purple, w: 2, h: 2);
      px(8, 16, purple, w: 2, h: 2);
      px(12, 16, purple, w: 2, h: 2);

      // Cyan eyes with dark pupils
      px(7, 9, cyan, w: 3, h: 2);
      px(8, 10, bgDark, w: 1, h: 1);
      px(12, 9, cyan, w: 3, h: 2);
      px(13, 10, bgDark, w: 1, h: 1);

      // Pink cheeks
      px(7, 12, pink, w: 2, h: 1);
      px(13, 12, pink, w: 2, h: 1);

      // Mouth
      px(10, 11, bgDark, w: 2, h: 1);
      px(10, 12, pink, w: 2, h: 1);

      // Yellow tummy stripe
      px(9, 14, yellow, w: 4, h: 2);
    }
  }

  @override
  bool shouldRepaint(covariant _PixelMonsterPainter oldDelegate) {
    return oldDelegate.isPurple != isPurple;
  }
}
