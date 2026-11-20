import 'package:flutter/material.dart';
import '../services/app_state.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';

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
      backgroundColor: ArcadeStyle.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: ArcadeStyle.cyan, width: 1.5),
      ),
      builder: (_) => DraggableScrollableSheet(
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
                    color: ArcadeStyle.cyan.withValues(alpha: 0.4),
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
                      color: ArcadeStyle.yellow,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'SETTINGS & PREFERENCES',
                      style: ArcadeStyle.pixel(
                        fontSize: 12,
                        color: ArcadeStyle.yellow,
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
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.palette_outlined, color: ArcadeStyle.cyan, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'Theme Mode',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: ArcadeStyle.cyan,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<bool>(
                      style: SegmentedButton.styleFrom(
                        backgroundColor: const Color(0xFF080713),
                        selectedBackgroundColor: ArcadeStyle.magenta.withValues(alpha: 0.3),
                        selectedForegroundColor: ArcadeStyle.yellow,
                        foregroundColor: Colors.white70,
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

              // 2. Sound Settings
              PixelCard(
                strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.6),
                strokeWidth: 1.5,
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: ArcadeStyle.cyan,
                      activeTrackColor: ArcadeStyle.cyan.withValues(alpha: 0.3),
                      secondary: const Icon(
                        Icons.volume_up_rounded,
                        color: ArcadeStyle.cyan,
                        size: 20,
                      ),
                      title: Text(
                        'Sound & Alert Effects',
                        style: ArcadeStyle.pixel(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      value: appState.soundEffectsEnabled,
                      onChanged: (v) =>
                          appState.setSoundSettings(enabled: v),
                    ),
                    if (appState.soundEffectsEnabled) ...[
                      Row(
                        children: [
                          const Icon(Icons.volume_mute_rounded, size: 18, color: Colors.white60),
                          Expanded(
                            child: Slider(
                              activeColor: ArcadeStyle.cyan,
                              inactiveColor: Colors.white24,
                              value: appState.soundVolume,
                              onChanged: (v) =>
                                  appState.setSoundSettings(volume: v),
                            ),
                          ),
                          Text(
                            '${(appState.soundVolume * 100).round()}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: ArcadeStyle.cyan,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 3. Text Size Option
              PixelCard(
                strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.6),
                strokeWidth: 1.5,
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.format_size_rounded,
                          color: ArcadeStyle.magentaHot,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Text Scale',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: ArcadeStyle.magentaHot,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<double>(
                      style: SegmentedButton.styleFrom(
                        backgroundColor: const Color(0xFF080713),
                        selectedBackgroundColor: ArcadeStyle.magenta.withValues(alpha: 0.3),
                        selectedForegroundColor: ArcadeStyle.yellow,
                        foregroundColor: Colors.white70,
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

              // 4. About Us Section
              PixelCard(
                strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.7),
                strokeWidth: 1.8,
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, color: ArcadeStyle.yellow, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'ABOUT FESTIVAL BUDDY',
                          style: ArcadeStyle.pixel(
                            fontSize: 10.5,
                            color: ArcadeStyle.yellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Festival Buddy is your ultimate festival companion across the Netherlands. We bring you verified live festival discoveries, seamless digital ticketing, eco-points, and smart on-site crowd perks — all wrapped in our signature retro arcade vibe.',
                      style: ArcadeStyle.body(fontSize: 12, color: Colors.white70, height: 1.45),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildAboutBadge('⚡ 100% VERIFIED EVENTS', ArcadeStyle.cyan),
                        _buildAboutBadge('🌱 ECO REUSABLE CUPS', ArcadeStyle.green),
                        _buildAboutBadge('🎟️ SMART PASS WALLET', ArcadeStyle.magenta),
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
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.support_agent_rounded, color: ArcadeStyle.magenta, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'HELP & CONTACT',
                          style: ArcadeStyle.pixel(
                            fontSize: 10.5,
                            color: ArcadeStyle.magenta,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildContactRow(
                      icon: Icons.email_outlined,
                      label: 'SUPPORT EMAIL',
                      value: 'support@festivalbuddy.nl',
                      iconColor: ArcadeStyle.cyan,
                    ),
                    const Divider(color: Colors.white12, height: 16),
                    _buildContactRow(
                      icon: Icons.health_and_safety_outlined,
                      label: 'SAFETY & FIRST AID',
                      value: '24/7 Stewards & Quiet Zones on venue grounds',
                      iconColor: ArcadeStyle.green,
                    ),
                    const Divider(color: Colors.white12, height: 16),
                    _buildContactRow(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'AI BUDDY CHATBOT',
                      value: 'Tap the bottom AI Buddy banner for 24/7 answers',
                      iconColor: ArcadeStyle.yellow,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 6. Social Media Section (Icons ONLY, NO texts as requested)
              PixelCard(
                strokeColor: ArcadeStyle.yellow.withValues(alpha: 0.7),
                strokeWidth: 1.8,
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.share_rounded, color: ArcadeStyle.yellow, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'FOLLOW OUR SOCIALS',
                          style: ArcadeStyle.pixel(
                            fontSize: 10.5,
                            color: ArcadeStyle.yellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Icons ONLY with NO text labels
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildSocialIconTile(
                          child: const Icon(Icons.camera_alt_rounded, color: ArcadeStyle.magentaHot, size: 22),
                          glowColor: ArcadeStyle.magentaHot,
                          onTap: () {},
                        ),
                        _buildSocialIconTile(
                          child: const Icon(Icons.music_note_rounded, color: ArcadeStyle.cyan, size: 22),
                          glowColor: ArcadeStyle.cyan,
                          onTap: () {},
                        ),
                        _buildSocialIconTile(
                          child: const Icon(Icons.play_arrow_rounded, color: Colors.redAccent, size: 24),
                          glowColor: Colors.redAccent,
                          onTap: () {},
                        ),
                        _buildSocialIconTile(
                          child: const Icon(Icons.headphones_rounded, color: Color(0xFF1DB954), size: 22),
                          glowColor: const Color(0xFF1DB954),
                          onTap: () {},
                        ),
                        _buildSocialIconTile(
                          child: const Icon(Icons.forum_rounded, color: Color(0xFF5865F2), size: 22),
                          glowColor: const Color(0xFF5865F2),
                          onTap: () {},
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

  Widget _buildAboutBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.7), width: 1),
      ),
      child: Text(
        label,
        style: ArcadeStyle.pixel(
          fontSize: 7.5,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildContactRow({
    required IconData icon,
    required String label,
    required String value,
    required Color iconColor,
  }) {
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
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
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
