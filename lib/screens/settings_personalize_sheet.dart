import 'package:flutter/material.dart';
import '../services/app_state.dart';
import '../services/sample_data.dart';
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

  static const List<String> _cities = [
    'All Cities',
    'Eindhoven',
    'Rotterdam',
    'Tilburg',
    'Arnhem',
  ];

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

              // 4. Personalize Discovery Page (Music Types + Location)
              PixelCard(
                strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.7),
                strokeWidth: 1.8,
                fillColor: const Color(0xFF131124),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: ArcadeStyle.yellow,
                      activeTrackColor: ArcadeStyle.yellow.withValues(alpha: 0.3),
                      secondary: const Icon(
                        Icons.auto_awesome_rounded,
                        color: ArcadeStyle.yellow,
                        size: 20,
                      ),
                      title: Text(
                        'Personalized Feed',
                        style: ArcadeStyle.pixel(
                          fontSize: 10,
                          color: ArcadeStyle.yellow,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: const Text(
                        'Show only your preferred genres and cities',
                        style: TextStyle(fontSize: 12, color: Colors.white60),
                      ),
                      value: appState.isPersonalizedDiscoveryEnabled,
                      onChanged: (v) =>
                          appState.setPersonalizedDiscovery(enabled: v),
                    ),
                    const Divider(height: 18, color: Colors.white12),
                    Text(
                      'Favorite Genres:',
                      style: ArcadeStyle.pixel(
                        fontSize: 9.5,
                        color: ArcadeStyle.cyan,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: SampleData.allGenres.map((genre) {
                        final selected =
                            appState.selectedGenres.contains(genre);
                        return FilterChip(
                          selected: selected,
                          selectedColor: ArcadeStyle.magenta.withValues(alpha: 0.3),
                          checkmarkColor: ArcadeStyle.yellow,
                          side: BorderSide(
                            color: selected ? ArcadeStyle.magentaHot : Colors.white24,
                            width: 1.2,
                          ),
                          label: Text(
                            genre,
                            style: TextStyle(
                              fontSize: 12,
                              color: selected ? ArcadeStyle.yellow : Colors.white70,
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          onSelected: (_) {
                            appState.togglePreferredGenre(genre);
                            appState.setPersonalizedDiscovery(enabled: true);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Preferred City:',
                      style: ArcadeStyle.pixel(
                        fontSize: 9.5,
                        color: ArcadeStyle.cyan,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _cities.map((city) {
                        final isSelected =
                            appState.preferredDiscoveryCity == city;
                        return ChoiceChip(
                          selected: isSelected,
                          selectedColor: ArcadeStyle.cyan.withValues(alpha: 0.25),
                          side: BorderSide(
                            color: isSelected ? ArcadeStyle.cyan : Colors.white24,
                            width: 1.2,
                          ),
                          label: Text(
                            city,
                            style: TextStyle(
                              fontSize: 12,
                              color: isSelected ? ArcadeStyle.cyanLight : Colors.white70,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          onSelected: (_) {
                            appState.setPersonalizedDiscovery(
                              enabled: true,
                              preferredCity: city,
                            );
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Max Distance:',
                          style: ArcadeStyle.pixel(
                            fontSize: 9.5,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '${appState.maxPreferredDistanceKm.round()} km',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: ArcadeStyle.yellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      activeColor: ArcadeStyle.yellow,
                      inactiveColor: Colors.white24,
                      value: appState.maxPreferredDistanceKm,
                      min: 10,
                      max: 150,
                      divisions: 14,
                      onChanged: (v) {
                        appState.updateAiPreferences(maxDistanceKm: v);
                        appState.setPersonalizedDiscovery(enabled: true);
                      },
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: onApplyPersonalizedFeed,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: ArcadeStyle.yellow,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(color: Color(0x66FFCC00), blurRadius: 8),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            'Apply Filter & Show Feed',
                            style: ArcadeStyle.pixel(
                              fontSize: 11,
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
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
}
