import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/app_state.dart';
import '../theme/arcade_style.dart';

enum MoodIconId {
  thrilled,
  happy,
  sad,
  confused,
  drunk,
  hyped,
  chill,
  music,
  fire,
  star,
}

class MoodPreset {
  const MoodPreset({
    required this.id,
    required this.label,
    required this.color,
  });

  final MoodIconId id;
  final String label;
  final Color color;
}

class MoodCatalog {
  MoodCatalog._();

  static const List<MoodPreset> presets = [
    MoodPreset(id: MoodIconId.thrilled, label: 'Thrilled!', color: Color(0xFFFFD60A)),
    MoodPreset(id: MoodIconId.happy, label: 'Happy', color: Color(0xFF00F5D4)),
    MoodPreset(id: MoodIconId.sad, label: 'Sad', color: Color(0xFF60A5FA)),
    MoodPreset(id: MoodIconId.confused, label: 'Confused', color: Color(0xFFC084FC)),
    MoodPreset(id: MoodIconId.drunk, label: 'Drunk', color: Color(0xFFFF3BCC)),
  ];

  static const List<MoodPreset> customIcons = [
    ...presets,
    MoodPreset(id: MoodIconId.hyped, label: 'Hyped', color: Color(0xFFFF6B35)),
    MoodPreset(id: MoodIconId.chill, label: 'Chill', color: Color(0xFF38BDF8)),
    MoodPreset(id: MoodIconId.music, label: 'Vibing', color: Color(0xFF00FFFF)),
    MoodPreset(id: MoodIconId.fire, label: 'On Fire', color: Color(0xFFFF595E)),
    MoodPreset(id: MoodIconId.star, label: 'Starry', color: Color(0xFFFFE066)),
  ];

  static MoodIconId iconFromKey(String key) {
    for (final v in MoodIconId.values) {
      if (v.name == key) return v;
    }
    return MoodIconId.happy;
  }

  static Color colorFor(MoodIconId id, {bool isDark = true}) {
    if (!isDark) {
      switch (id) {
        case MoodIconId.thrilled:
          return const Color(0xFFB45309); // Deep Amber
        case MoodIconId.happy:
          return const Color(0xFF047857); // Deep Emerald
        case MoodIconId.sad:
          return const Color(0xFF1D4ED8); // Royal Blue
        case MoodIconId.confused:
          return const Color(0xFF6D28D9); // Deep Violet
        case MoodIconId.drunk:
          return const Color(0xFFB52B82); // Brand Magenta
        case MoodIconId.hyped:
          return const Color(0xFFC2410C); // Burnt Orange
        case MoodIconId.chill:
          return const Color(0xFF0369A1); // Deep Ocean
        case MoodIconId.music:
          return const Color(0xFF0F766E); // Deep Teal
        case MoodIconId.fire:
          return const Color(0xFFB91C1C); // Crimson Red
        case MoodIconId.star:
          return const Color(0xFFA16207); // Rich Gold
      }
    }
    for (final p in customIcons) {
      if (p.id == id) return p.color;
    }
    return ArcadeStyle.cyan;
  }
}

/// Lightweight, glowing vector-style mood emoji (CustomPaint, zero asset overhead).
class GlowingMoodIcon extends StatelessWidget {
  const GlowingMoodIcon({
    super.key,
    required this.iconId,
    this.size = 18,
    this.color,
  });

  final MoodIconId iconId;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = color ?? MoodCatalog.colorFor(iconId, isDark: isDark);
    return Container(
      width: size,
      height: size,
      decoration: isDark
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: c.withValues(alpha: 0.42),
                  blurRadius: size * 0.45,
                ),
              ],
            )
          : null,
      child: CustomPaint(
        painter: _GlowingMoodPainter(iconId: iconId, color: c),
      ),
    );
  }
}

/// Compact pill displaying a glowing vector mood icon + label (used on Profile
/// and beside usernames in Community Chat).
class GlowingMoodChip extends StatelessWidget {
  const GlowingMoodChip({
    super.key,
    required this.iconKey,
    required this.label,
    this.compact = false,
  });

  final String iconKey;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (label.trim().isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final id = MoodCatalog.iconFromKey(iconKey);
    final c = MoodCatalog.colorFor(id, isDark: isDark);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: isDark ? c.withValues(alpha: 0.16) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: c.withValues(alpha: isDark ? 0.65 : 0.70),
          width: 1.1,
        ),
        boxShadow: isDark
            ? [BoxShadow(color: c.withValues(alpha: 0.22), blurRadius: 8)]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlowingMoodIcon(iconId: id, size: compact ? 13 : 15, color: c),
          SizedBox(width: compact ? 4 : 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark ? Colors.white : ArcadeStyle.daylightText,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showMoodPickerDialog(
  BuildContext context,
  AppState appState,
) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  MoodIconId selectedCustomIcon = appState.visitorMoodIcon.isNotEmpty
      ? MoodCatalog.iconFromKey(appState.visitorMoodIcon)
      : MoodIconId.thrilled;
  final customCtrl = TextEditingController(
    text: MoodCatalog.presets.any((p) => p.label == appState.visitorMoodLabel)
        ? ''
        : appState.visitorMoodLabel,
  );
  bool showCustom = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final accent = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan;
        final textPrimary = isDark ? Colors.white : ArcadeStyle.daylightText;
        final textSecondary = isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary;

        return AlertDialog(
          backgroundColor: isDark ? ArcadeStyle.background : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: accent, width: 1.5),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'SET YOUR MOOD',
                  style: ArcadeStyle.pixel(
                    fontSize: 12,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (appState.visitorMoodLabel.isNotEmpty)
                TextButton(
                  onPressed: () {
                    appState.updateVisitorMood(iconKey: '', label: '');
                    Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'Clear',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Visible next to your name in Community chat',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: MoodCatalog.presets.map((preset) {
                    final isActive = appState.visitorMoodLabel == preset.label &&
                        appState.visitorMoodIcon == preset.id.name;
                    final chipColor = MoodCatalog.colorFor(preset.id, isDark: isDark);
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        appState.updateVisitorMood(
                          iconKey: preset.id.name,
                          label: preset.label,
                        );
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? chipColor.withValues(alpha: isActive ? 0.25 : 0.12)
                              : (isActive
                                  ? chipColor.withValues(alpha: 0.14)
                                  : ArcadeStyle.daylightBackground),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: chipColor.withValues(alpha: isActive ? 1.0 : 0.55),
                            width: isActive ? 1.6 : 1.1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GlowingMoodIcon(
                              iconId: preset.id,
                              size: 18,
                              color: chipColor,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              preset.label,
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Divider(color: isDark ? Colors.white12 : Colors.black12),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setDialogState(() => showCustom = !showCustom),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        GlowingMoodIcon(
                          iconId: selectedCustomIcon,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Custom Mood',
                            style: ArcadeStyle.pixel(
                              fontSize: 10.5,
                              color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Icon(
                          showCustom ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                          color: textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (showCustom) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: MoodCatalog.customIcons.map((opt) {
                      final picked = selectedCustomIcon == opt.id;
                      return GestureDetector(
                        onTap: () => setDialogState(() => selectedCustomIcon = opt.id),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: opt.color.withValues(alpha: picked ? 0.28 : 0.08),
                            border: Border.all(
                              color: picked ? opt.color : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: GlowingMoodIcon(
                            iconId: opt.id,
                            size: 20,
                            color: opt.color,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: customCtrl,
                    maxLength: 24,
                    style: TextStyle(color: textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'e.g. Front row!, Ready to dance...',
                      hintStyle: TextStyle(
                        color: isDark ? Colors.white38 : Colors.black38,
                        fontSize: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            if (showCustom)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ArcadeStyle.yellow,
                  foregroundColor: Colors.black,
                ),
                onPressed: () {
                  final text = customCtrl.text.trim();
                  if (text.isNotEmpty) {
                    appState.updateVisitorMood(
                      iconKey: selectedCustomIcon.name,
                      label: text,
                    );
                    Navigator.of(ctx).pop();
                  }
                },
                child: Text(
                  'Save',
                  style: ArcadeStyle.pixel(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        );
      },
    ),
  );
  customCtrl.dispose();
}

class _GlowingMoodPainter extends CustomPainter {
  const _GlowingMoodPainter({
    required this.iconId,
    required this.color,
  });

  final MoodIconId iconId;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(s / 2, s / 2);
    final r = s * 0.44;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Non-face special icons
    if (iconId == MoodIconId.music) {
      final head = Offset(s * 0.38, s * 0.72);
      canvas.drawCircle(head, s * 0.14, stroke);
      final stem = Path()
        ..moveTo(head.dx + s * 0.14, head.dy)
        ..lineTo(head.dx + s * 0.14, s * 0.20)
        ..lineTo(s * 0.78, s * 0.30);
      canvas.drawPath(stem, stroke);
      return;
    }
    if (iconId == MoodIconId.fire) {
      final flame = Path()
        ..moveTo(s * 0.50, s * 0.12)
        ..quadraticBezierTo(s * 0.84, s * 0.44, s * 0.72, s * 0.74)
        ..quadraticBezierTo(s * 0.50, s * 0.94, s * 0.28, s * 0.74)
        ..quadraticBezierTo(s * 0.16, s * 0.48, s * 0.50, s * 0.12);
      canvas.drawPath(flame, stroke);
      return;
    }
    if (iconId == MoodIconId.star) {
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final rad = i.isEven ? r : r * 0.46;
        final angle = -math.pi / 2 + i * math.pi / 5;
        final pt = Offset(c.dx + rad * math.cos(angle), c.dy + rad * math.sin(angle));
        if (i == 0) {
          star.moveTo(pt.dx, pt.dy);
        } else {
          star.lineTo(pt.dx, pt.dy);
        }
      }
      star.close();
      canvas.drawPath(star, stroke);
      return;
    }

    // Face circle
    canvas.drawCircle(c, r, stroke);

    switch (iconId) {
      case MoodIconId.thrilled:
        // Starry/sparkle eyes + wide grin
        canvas.drawCircle(Offset(s * 0.36, s * 0.40), s * 0.06, fill);
        canvas.drawCircle(Offset(s * 0.64, s * 0.40), s * 0.06, fill);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.50, s * 0.54), width: s * 0.44, height: s * 0.32),
          0.1,
          math.pi - 0.2,
          false,
          stroke,
        );
        break;
      case MoodIconId.happy:
        canvas.drawCircle(Offset(s * 0.36, s * 0.42), s * 0.052, fill);
        canvas.drawCircle(Offset(s * 0.64, s * 0.42), s * 0.052, fill);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.50, s * 0.55), width: s * 0.36, height: s * 0.22),
          0.15,
          math.pi - 0.3,
          false,
          stroke,
        );
        break;
      case MoodIconId.sad:
        canvas.drawCircle(Offset(s * 0.36, s * 0.42), s * 0.052, fill);
        canvas.drawCircle(Offset(s * 0.64, s * 0.42), s * 0.052, fill);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.50, s * 0.72), width: s * 0.34, height: s * 0.22),
          math.pi + 0.25,
          math.pi - 0.5,
          false,
          stroke,
        );
        break;
      case MoodIconId.confused:
        canvas.drawCircle(Offset(s * 0.36, s * 0.42), s * 0.052, fill);
        canvas.drawCircle(Offset(s * 0.64, s * 0.42), s * 0.052, fill);
        canvas.drawLine(
          Offset(s * 0.35, s * 0.66),
          Offset(s * 0.65, s * 0.60),
          stroke,
        );
        break;
      case MoodIconId.drunk:
        // X / dizzy eyes + wavy mouth
        canvas.drawLine(Offset(s * 0.31, s * 0.37), Offset(s * 0.41, s * 0.47), stroke);
        canvas.drawLine(Offset(s * 0.41, s * 0.37), Offset(s * 0.31, s * 0.47), stroke);
        canvas.drawLine(Offset(s * 0.59, s * 0.37), Offset(s * 0.69, s * 0.47), stroke);
        canvas.drawLine(Offset(s * 0.69, s * 0.37), Offset(s * 0.59, s * 0.47), stroke);
        final wave = Path()
          ..moveTo(s * 0.32, s * 0.66)
          ..quadraticBezierTo(s * 0.41, s * 0.58, s * 0.50, s * 0.66)
          ..quadraticBezierTo(s * 0.59, s * 0.74, s * 0.68, s * 0.66);
        canvas.drawPath(wave, stroke);
        break;
      case MoodIconId.hyped:
        canvas.drawLine(Offset(s * 0.30, s * 0.42), Offset(s * 0.42, s * 0.42), stroke);
        canvas.drawLine(Offset(s * 0.58, s * 0.42), Offset(s * 0.70, s * 0.42), stroke);
        canvas.drawCircle(Offset(s * 0.50, s * 0.64), s * 0.10, stroke);
        break;
      case MoodIconId.chill:
        // Cool shades + slight smile
        canvas.drawLine(Offset(s * 0.26, s * 0.43), Offset(s * 0.74, s * 0.43), stroke);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.50, s * 0.58), width: s * 0.30, height: s * 0.16),
          0.2,
          math.pi - 0.4,
          false,
          stroke,
        );
        break;
      case MoodIconId.music:
      case MoodIconId.fire:
      case MoodIconId.star:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _GlowingMoodPainter oldDelegate) =>
      oldDelegate.iconId != iconId || oldDelegate.color != color;
}
