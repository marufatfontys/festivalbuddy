import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../theme/arcade_style.dart';

class AvatarCropDialog extends StatefulWidget {
  const AvatarCropDialog({
    super.key,
    required this.sourceBytes,
  });

  final Uint8List sourceBytes;

  static Future<Uint8List?> show(
    BuildContext context,
    Uint8List sourceBytes,
  ) {
    return showDialog<Uint8List?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AvatarCropDialog(sourceBytes: sourceBytes),
    );
  }

  @override
  State<AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<AvatarCropDialog> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();
  bool _saving = false;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureAndSave() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) Navigator.pop(context, widget.sourceBytes);
        return;
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      if (byteData != null) {
        Navigator.pop(context, byteData.buffer.asUint8List());
      } else {
        Navigator.pop(context, widget.sourceBytes);
      }
    } catch (_) {
      if (mounted) Navigator.pop(context, widget.sourceBytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    const double cropSize = 270;
    return Dialog(
      backgroundColor: const Color(0xFF100C1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: ArcadeStyle.magenta.withValues(alpha: 0.6),
          width: 1.6,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.crop_rounded, color: ArcadeStyle.magentaHot),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Adjust Profile Photo',
                    style: ArcadeStyle.pixel(
                      fontSize: 13,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Reset',
                  onPressed: () =>
                      _transformCtrl.value = Matrix4.identity(),
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Pinch to zoom and drag to fit inside the circle',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: cropSize,
              height: cropSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    RepaintBoundary(
                      key: _cropKey,
                      child: SizedBox(
                        width: cropSize,
                        height: cropSize,
                        child: ColoredBox(
                          color: Colors.black,
                          child: InteractiveViewer(
                            transformationController: _transformCtrl,
                            minScale: 1.0,
                            maxScale: 4.5,
                            boundaryMargin: const EdgeInsets.all(220),
                            child: Image.memory(
                              widget.sourceBytes,
                              width: cropSize,
                              height: cropSize,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IgnorePointer(
                      child: CustomPaint(
                        size: const Size(cropSize, cropSize),
                        painter: _CircleCropOverlayPainter(
                          ringColor: ArcadeStyle.cyan,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _captureAndSave,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(_saving ? 'Saving...' : 'Save Photo'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleCropOverlayPainter extends CustomPainter {
  const _CircleCropOverlayPainter({required this.ringColor});

  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.shortestSide / 2;

    final scrimPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect)
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.drawPath(
      scrimPath,
      Paint()..color = const Color(0xAA0A0716),
    );

    canvas.drawCircle(
      center,
      radius - 1.25,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _CircleCropOverlayPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor;
}
