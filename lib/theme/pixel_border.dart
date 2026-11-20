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
class PixelCard extends StatefulWidget {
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
    this.fillColor = const Color(0xFF080713),
    this.stepSize = 7.0,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
  });

  @override
  State<PixelCard> createState() => _PixelCardState();
}

class _PixelCardState extends State<PixelCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    Widget content = CustomPaint(
      painter: PixelBorderPainter(
        strokeColor: widget.strokeColor,
        strokeWidth: widget.strokeWidth,
        fillColor: widget.fillColor,
        stepSize: widget.stepSize,
      ),
      child: Padding(
        padding: widget.padding,
        child: widget.child,
      ),
    );

    if (widget.onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isPressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: content,
        ),
      );
    }

    return content;
  }
}
