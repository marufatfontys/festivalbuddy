import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/legal_documents.dart';
import '../services/app_state.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../widgets/legal_consent_widgets.dart';

class SettingsPersonalizeSheet extends StatelessWidget {
  const SettingsPersonalizeSheet({
    super.key,
    required this.appState,
    this.onApplyPersonalizedFeed,
  });

  final AppState appState;
  final VoidCallback? onApplyPersonalizedFeed;

  static Future<void> show(
    BuildContext context,
    AppState appState, {
    VoidCallback? onApplyPersonalizedFeed,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ListenableBuilder(
        listenable: appState,
        builder: (modalCtx, _) {
          final isDark = appState.isHighContrastNightMode;
          return Container(
            decoration: BoxDecoration(
              color: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(
                color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                width: 1.5,
              ),
            ),
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.85,
              minChildSize: 0.55,
              maxChildSize: 0.94,
              builder: (ctx, scrollController) => SingleChildScrollView(
                controller: scrollController,
                child: SettingsPersonalizeSheet(
                  appState: appState,
                  onApplyPersonalizedFeed: () {
                    Navigator.pop(ctx);
                    onApplyPersonalizedFeed?.call();
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final isDark = appState.isHighContrastNightMode;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightYellow)
                        .withValues(alpha: isDark ? 0.4 : 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.magenta.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ArcadeStyle.magenta, width: 1.2),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: Color(0xFF9F1239),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'SETTINGS & PREFERENCES',
                      style: ArcadeStyle.pixel(
                        fontSize: 12,
                        color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 1. Theme Option
              PixelCard(
                strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.6),
                strokeWidth: 1.5,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.palette_outlined,
                          color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Theme Mode',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        selectedBackgroundColor: ArcadeStyle.magenta.withValues(alpha: isDark ? 0.3 : 0.15),
                        selectedForegroundColor: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightMagenta,
                        foregroundColor: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      segments: const [
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.dark_mode_rounded, size: 16),
                          label: Text('Neon Dark'),
                        ),
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.light_mode_rounded, size: 16),
                          label: Text('Daylight'),
                        ),
                      ],
                      selected: {isDark},
                      onSelectionChanged: (sel) {
                        if (sel.first != isDark) {
                          appState.toggleNightMode();
                        }
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 2. Text Size Option
              PixelCard(
                strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.6),
                strokeWidth: 1.5,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.format_size_rounded,
                          color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Text Scale',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<double>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        selectedBackgroundColor: ArcadeStyle.magenta.withValues(alpha: isDark ? 0.3 : 0.15),
                        selectedForegroundColor: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightMagenta,
                        foregroundColor: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      segments: const [
                        ButtonSegment(value: 0.9, label: Text('Small')),
                        ButtonSegment(value: 1.0, label: Text('Normal')),
                        ButtonSegment(value: 1.15, label: Text('Large')),
                        ButtonSegment(value: 1.25, label: Text('XL')),
                      ],
                      selected: {appState.textScale},
                      onSelectionChanged: (sel) =>
                          appState.setTextScale(sel.first),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 3. Font Selector
              PixelCard(
                strokeColor: isDark
                    ? ArcadeStyle.cyan.withValues(alpha: 0.6)
                    : ArcadeStyle.daylightTicketYellow.withValues(alpha: 0.9),
                strokeWidth: 1.5,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.text_fields_rounded,
                          color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightYellow,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Fonts',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightYellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        selectedBackgroundColor: ArcadeStyle.magenta.withValues(alpha: isDark ? 0.3 : 0.15),
                        selectedForegroundColor: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightMagenta,
                        foregroundColor: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      segments: const [
                        ButtonSegment(value: 'CourierPrime', label: Text('Courier Prime')),
                        ButtonSegment(value: 'Jersey10', label: Text('Jersey 10')),
                        ButtonSegment(value: 'Futura', label: Text('Futura')),
                      ],
                      selected: {appState.appFontFamily},
                      onSelectionChanged: (sel) =>
                          appState.setAppFontFamily(sel.first),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 4. About Us Section
              PixelCard(
                strokeColor: isDark
                    ? ArcadeStyle.cyan.withValues(alpha: 0.7)
                    : ArcadeStyle.daylightTicketYellow.withValues(alpha: 0.9),
                strokeWidth: 1.8,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'ABOUT FESTIVAL BUDDY',
                          style: ArcadeStyle.pixel(
                            fontSize: 10.5,
                            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Festival Buddy is your ultimate festival companion across the Netherlands. We bring you verified live festival discoveries, seamless digital ticketing, eco-points, and smart on-site crowd perks — all wrapped in our signature retro arcade vibe.',
                      style: ArcadeStyle.body(
                        fontSize: 12,
                        color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildLegalChip(
                          context,
                          label: 'Privacy Notice',
                          onTap: () => showLegalDocumentSheet(
                            context,
                            LegalDocType.privacyNotice,
                          ),
                        ),
                        _buildLegalChip(
                          context,
                          label: 'Visitor Terms',
                          onTap: () => showLegalDocumentSheet(
                            context,
                            LegalDocType.visitorTerms,
                          ),
                        ),
                        _buildLegalChip(
                          context,
                          label: 'Organizer Terms',
                          onTap: () => showLegalDocumentSheet(
                            context,
                            LegalDocType.organizerTerms,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 5. Help & Contact Section
              PixelCard(
                strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.7),
                strokeWidth: 1.8,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.support_agent_rounded,
                          color: isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'HELP & CONTACT',
                          style: ArcadeStyle.pixel(
                            fontSize: 10.5,
                            color: isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildContactRow(
                      context,
                      icon: Icons.email_outlined,
                      label: 'SUPPORT EMAIL',
                      value: 'support@festivalbuddy.nl',
                      iconColor: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                    ),
                    Divider(color: isDark ? Colors.white12 : const Color(0xFFCBD5E1), height: 16),
                    _buildContactRow(
                      context,
                      icon: Icons.health_and_safety_outlined,
                      label: 'SAFETY & FIRST AID',
                      value: '24/7 Stewards & Quiet Zones on venue grounds',
                      iconColor: ArcadeStyle.green,
                    ),
                    Divider(color: isDark ? Colors.white12 : const Color(0xFFCBD5E1), height: 16),
                    _buildContactRow(
                      context,
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'AI BUDDY CHATBOT',
                      value: 'Tap the bottom AI Buddy banner for 24/7 answers',
                      iconColor: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 6. Social Media Section (Instagram, Facebook, TikTok - Icons ONLY)
              PixelCard(
                strokeColor: ArcadeStyle.yellow.withValues(alpha: 0.7),
                strokeWidth: 1.8,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.share_rounded,
                          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'FOLLOW OUR SOCIALS',
                          style: ArcadeStyle.pixel(
                            fontSize: 10.5,
                            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Exactly Instagram, Facebook, TikTok (Icons only, no text labels, clickable)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildSocialIconTile(
                          child: CustomPaint(
                            size: const Size(22, 22),
                            painter: const _InstagramIconPainter(),
                          ),
                          glowColor: ArcadeStyle.magentaHot,
                          onTap: () async {
                            final uri = Uri.parse('https://www.instagram.com');
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                        ),
                        _buildSocialIconTile(
                          child: CustomPaint(
                            size: const Size(22, 22),
                            painter: const _FacebookIconPainter(),
                          ),
                          glowColor: const Color(0xFF1877F2),
                          onTap: () async {
                            final uri = Uri.parse('https://www.facebook.com');
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                        ),
                        _buildSocialIconTile(
                          child: CustomPaint(
                            size: const Size(22, 22),
                            painter: _TikTokIconPainter(isDark: isDark),
                          ),
                          glowColor: isDark
                              ? ArcadeStyle.cyan
                              : ArcadeStyle.daylightYellow,
                          onTap: () async {
                            final uri = Uri.parse('https://www.tiktok.com');
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContactRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color iconColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: iconColor.withValues(alpha: 0.4), width: 1),
          ),
          child: Icon(icon, color: iconColor, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: ArcadeStyle.pixel(
                  fontSize: 7.5,
                  color: iconColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: ArcadeStyle.body(
                  fontSize: 12,
                  color: isDark ? Colors.white : ArcadeStyle.daylightText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegalChip(
    BuildContext context, {
    required String label,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = ArcadeStyle.adaptiveCyan(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: isDark ? 0.14 : 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.description_outlined, size: 13, color: accent),
            const SizedBox(width: 5),
            Text(
              label,
              style: ArcadeStyle.body(
                fontSize: 10.5,
                color: accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialIconTile({
    required Widget child,
    required Color glowColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: glowColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: glowColor.withValues(alpha: 0.8), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: glowColor.withValues(alpha: 0.3),
              blurRadius: 8,
            ),
          ],
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _InstagramIconPainter extends CustomPainter {
  const _InstagramIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = ArcadeStyle.magentaHot
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final dotPaint = Paint()
      ..color = ArcadeStyle.magentaHot
      ..style = PaintingStyle.fill;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      const Radius.circular(5.5),
    );
    canvas.drawRRect(rrect, strokePaint);

    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      (size.width - 4) / 4.2,
      strokePaint,
    );

    canvas.drawCircle(
      Offset(size.width - 6.2, 6.2),
      1.4,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FacebookIconPainter extends CustomPainter {
  const _FacebookIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = const Color(0xFF1877F2)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2 - 1,
      bgPaint,
    );

    final fPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final path = Path();
    final w = size.width;
    final h = size.height;

    path.moveTo(w * 0.58, h * 0.88);
    path.lineTo(w * 0.44, h * 0.88);
    path.lineTo(w * 0.44, h * 0.52);
    path.lineTo(w * 0.34, h * 0.52);
    path.lineTo(w * 0.34, h * 0.39);
    path.lineTo(w * 0.44, h * 0.39);
    path.lineTo(w * 0.44, h * 0.28);
    path.cubicTo(w * 0.44, h * 0.16, w * 0.52, h * 0.12, w * 0.63, h * 0.12);
    path.lineTo(w * 0.69, h * 0.12);
    path.lineTo(w * 0.69, h * 0.24);
    path.lineTo(w * 0.61, h * 0.24);
    path.cubicTo(w * 0.57, h * 0.24, w * 0.57, h * 0.27, w * 0.57, h * 0.31);
    path.lineTo(w * 0.57, h * 0.39);
    path.lineTo(w * 0.68, h * 0.39);
    path.lineTo(w * 0.66, h * 0.52);
    path.lineTo(w * 0.57, h * 0.52);
    path.close();

    canvas.drawPath(path, fPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TikTokIconPainter extends CustomPainter {
  const _TikTokIconPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final cyanPaint = Paint()
      ..color = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightYellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final magentaPaint = Paint()
      ..color = ArcadeStyle.magentaHot
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void drawNote(Canvas c, Paint p, double dx, double dy) {
      final path = Path();
      final cx = size.width / 2 + dx;
      final cy = size.height / 2 + dy;

      path.addOval(Rect.fromCenter(
        center: Offset(cx - 3, cy + 4),
        width: 8,
        height: 6,
      ));

      path.moveTo(cx + 1, cy + 4);
      path.lineTo(cx + 1, cy - 6);

      path.cubicTo(
        cx + 2, cy - 7,
        cx + 6, cy - 7,
        cx + 7, cy - 4,
      );

      c.drawPath(path, p);
    }

    drawNote(canvas, cyanPaint, -1.0, -1.0);
    drawNote(canvas, magentaPaint, 1.0, 1.0);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
