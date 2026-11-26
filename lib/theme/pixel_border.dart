import 'package:flutter/material.dart';

/// Custom stepped/notched 8-bit arcade pixel frame matching Figma design
class PixelBorderPainter extends CustomPainter {
  final Color strokeColor;
  final double strokeWidth;
  final Color? fillColor;
  final double stepSize;

  const PixelBorderPainter({
    this.strokeColor = const Color(0xFFCB30E0), // Neon Magenta
    this.strokeWidth = 3.0,
    this.fillColor = const Color(0xFF080713), // Midnight
    this.stepSize = 7.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final s = stepSize;
    final halfStroke = strokeWidth / 2;

    final path = Path();

    // Start at top-left flat top edge (inset by 2*s)
    path.moveTo(s * 2, halfStroke);
    path.lineTo(w - s * 2, halfStroke);

    // Top-Right stepped corner
    path.lineTo(w - s * 2, s);
    path.lineTo(w - s, s);
    path.lineTo(w - s, s * 2);
    path.lineTo(w - halfStroke, s * 2);

    // Right vertical edge
    path.lineTo(w - halfStroke, h - s * 2);

    // Bottom-Right stepped corner
    path.lineTo(w - s, h - s * 2);
    path.lineTo(w - s, h - s);
    path.lineTo(w - s * 2, h - s);
    path.lineTo(w - s * 2, h - halfStroke);

    // Bottom flat edge
    path.lineTo(s * 2, h - halfStroke);

    // Bottom-Left stepped corner
    path.lineTo(s * 2, h - s);
    path.lineTo(s, h - s);
    path.lineTo(s, h - s * 2);
    path.lineTo(halfStroke, h - s * 2);

    // Left vertical edge
    path.lineTo(halfStroke, s * 2);

    // Top-Left stepped corner
    path.lineTo(s, s * 2);
    path.lineTo(s, s);
    path.lineTo(s * 2, s);
    path.close();

    if (fillColor != null && fillColor != Colors.transparent) {
      final fillPaint = Paint()
        ..color = fillColor!
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, fillPaint);
    }

    final strokePaint = Paint()
      ..color = strokeColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant PixelBorderPainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.stepSize != stepSize;
  }
}

/// Reusable Pixel Card container wrapping child with the stepped pixel border
class PixelCard extends StatelessWidget {
  final Widget child;
  final Color strokeColor;
  final double strokeWidth;
  final Color? fillColor;
  final double stepSize;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const PixelCard({
    super.key,
    required this.child,
    this.strokeColor = const Color(0xFFCB30E0),
    this.strokeWidth = 3.0,
    this.fillColor,
    this.stepSize = 7.0,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveFill = fillColor ?? Colors.transparent;
    Color effectiveStroke = strokeColor;
    if (!isDark) {
      if (strokeColor == const Color(0xFF00FFFF) || strokeColor == const Color(0xFFA6FFFF)) {
        effectiveStroke = const Color(0xFFFFCC00); // Ticket-purchase yellow
      } else if (strokeColor == const Color(0xFFFFCC00)) {
        effectiveStroke = const Color(0xFFFFCC00); // Ticket-purchase yellow
      } else if (strokeColor == const Color(0xFFFF3BCC) || strokeColor == const Color(0xFFCB30E0)) {
        effectiveStroke = const Color(0xFFBE185D); // Rich Deep Berry Magenta
      }
    }

    Widget content = CustomPaint(
      painter: PixelBorderPainter(
        strokeColor: effectiveStroke,
        strokeWidth: strokeWidth,
        fillColor: effectiveFill,
        stepSize: stepSize,
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          splashColor: strokeColor.withValues(alpha: 0.2),
          highlightColor: strokeColor.withValues(alpha: 0.1),
          child: content,
        ),
      );
    }

    return content;
  }
}
