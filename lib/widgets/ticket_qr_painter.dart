import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/arcade_style.dart';

class TicketQrCodePainter extends CustomPainter {
  const TicketQrCodePainter({required this.seed, this.isDark = true});
  final int seed;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final magentaPaint = Paint()
      ..color = isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta
      ..style = PaintingStyle.fill;
    final cyanPaint = Paint()
      ..color = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan
      ..style = PaintingStyle.fill;
    final darkPaint = Paint()
      ..color = isDark ? const Color(0xFF0D0B18) : ArcadeStyle.daylightBackground
      ..style = PaintingStyle.fill;

    final cellW = size.width / 16;
    final cellH = size.height / 16;
    final rnd = Random(seed);

    void drawMarker(double startX, double startY) {
      canvas.drawRect(Rect.fromLTWH(startX, startY, cellW * 4, cellH * 4), magentaPaint);
      canvas.drawRect(Rect.fromLTWH(startX + cellW, startY + cellH, cellW * 2, cellH * 2), darkPaint);
      canvas.drawRect(Rect.fromLTWH(startX + cellW * 1.3, startY + cellH * 1.3, cellW * 1.4, cellH * 1.4), cyanPaint);
    }

    drawMarker(0, 0);
    drawMarker(size.width - cellW * 4, 0);
    drawMarker(0, size.height - cellH * 4);

    for (int r = 0; r < 16; r++) {
      for (int c = 0; c < 16; c++) {
        final inTopLeft = r < 5 && c < 5;
        final inTopRight = r < 5 && c > 10;
        final inBottomLeft = r > 10 && c < 5;
        if (!inTopLeft && !inTopRight && !inBottomLeft) {
          if (rnd.nextDouble() > 0.45) {
            canvas.drawRect(
              Rect.fromLTWH(c * cellW + 0.5, r * cellH + 0.5, cellW - 1, cellH - 1),
              rnd.nextBool()
                  ? cyanPaint
                  : (Paint()..color = isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightText),
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant TicketQrCodePainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.isDark != isDark;
}
