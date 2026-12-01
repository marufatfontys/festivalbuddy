import 'package:flutter/material.dart';
import '../models/festival_models.dart';
import '../services/weather_service.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';

/// Unified, compact retro Weather + AI Tips card for FestivalDetailScreen.
/// Displays a compact home-screen-style weather widget with a pixel-art
/// condition icon, paired directly with weather-aware AI tips underneath.
class WeatherForecastCard extends StatefulWidget {
  const WeatherForecastCard({
    super.key,
    required this.festival,
  });

  final Festival festival;

  @override
  State<WeatherForecastCard> createState() => _WeatherForecastCardState();
}

class _WeatherForecastCardState extends State<WeatherForecastCard> {
  WeatherForecast? _forecast;
  String? _tips;
  bool _loadingWeather = true;

  @override
  void initState() {
    super.initState();
    _loadWeatherAndTips();
  }

  Future<void> _loadWeatherAndTips() async {
    final fest = widget.festival;
    final eventDate = WeatherService.parseFestivalDate(fest.dates);
    final forecast = await WeatherService.getForecast(
      latitude: fest.latitude,
      longitude: fest.longitude,
      festivalDate: eventDate,
    );

    if (!mounted) return;
    if (forecast == null) {
      setState(() => _loadingWeather = false);
      return;
    }

    final instantTips = WeatherService.buildLocalWeatherTips(
      festival: fest,
      weather: forecast,
    );
    setState(() {
      _forecast = forecast;
      _tips = instantTips;
      _loadingWeather = false;
    });

    final aiTips = await WeatherService.fetchAiWeatherTips(
      festival: fest,
      weather: forecast,
    );
    if (mounted && aiTips.isNotEmpty) {
      setState(() => _tips = aiTips);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final yellow = isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow;
    final borderAccent = isDark ? ArcadeStyle.cyanBright : ArcadeStyle.daylightTicketYellow;
    final textPrimary = isDark ? Colors.white : ArcadeStyle.daylightText;
    final textSecondary = isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary;

    return PixelCard(
      strokeColor: borderAccent,
      strokeWidth: 1.8,
      stepSize: 6.0,
      fillColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Text(
                'Weather & AI Tips',
                style: ArcadeStyle.pixel(
                  fontSize: 12.5,
                  color: yellow,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (_forecast != null)
                Text(
                  _forecast!.isLiveVenueFallback
                      ? 'Live • ${widget.festival.city}'
                      : widget.festival.city,
                  style: ArcadeStyle.body(
                    fontSize: 11,
                    color: textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          if (_loadingWeather)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.0),
                ),
              ),
            )
          else if (_forecast == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Weather unavailable right now.',
                style: ArcadeStyle.body(fontSize: 12.5, color: textSecondary),
              ),
            )
          else ...[
            // Compact Home-Screen Style Weather Row with Retro Pixel Icon
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: CustomPaint(
                    painter: _RetroPixelWeatherPainter(
                      weatherCode: _forecast!.weatherCode,
                      isDark: isDark,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${_forecast!.temperatureMax.round()}°C',
                            style: ArcadeStyle.pixel(
                              fontSize: 22,
                              color: textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _forecast!.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ArcadeStyle.body(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: yellow,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Low ${_forecast!.temperatureMin.round()}° • Rain ${_forecast!.rainProbability}% • Wind ${_forecast!.windSpeed.round()} km/h',
                        style: ArcadeStyle.body(
                          fontSize: 11.5,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Unified Tips Section directly below Weather inside the same card
            if (_tips != null && _tips!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: (isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta)
                    .withValues(alpha: 0.4),
              ),
              const SizedBox(height: 10),
              Text(
                'Tips',
                style: ArcadeStyle.pixel(
                  fontSize: 11,
                  color: isDark
                      ? ArcadeStyle.magentaHot
                      : ArcadeStyle.daylightMagenta,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _tips!,
                style: ArcadeStyle.body(
                  fontSize: 12.5,
                  color: textPrimary,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// 14x14 retro 8-bit pixel-art weather icon matching the app's arcade style.
class _RetroPixelWeatherPainter extends CustomPainter {
  _RetroPixelWeatherPainter({
    required this.weatherCode,
    required this.isDark,
  });

  final int weatherCode;
  final bool isDark;

  static const int _grid = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _grid;

    void px(int x, int y, Color color, {int w = 1, int h = 1}) {
      final paint = Paint()
        ..color = color
        ..isAntiAlias = false;
      canvas.drawRect(
        Rect.fromLTWH(x * cell, y * cell, w * cell + 0.3, h * cell + 0.3),
        paint,
      );
    }

    const outline = Color(0xFF0F0A14);
    const sunYellow = Color(0xFFFFCC00);
    const sunGold = Color(0xFFF59E0B);
    final cloudFill = isDark ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1);
    final cloudShade = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final rainCyan = isDark ? const Color(0xFF00F0FF) : ArcadeStyle.daylightYellow;
    const lightning = Color(0xFFFFE600);

    void drawPixelCloud(int ox, int oy) {
      // Top outline
      px(ox + 3, oy, outline, w: 3, h: 1);
      px(ox + 2, oy + 1, outline);
      px(ox + 6, oy + 1, outline, w: 2, h: 1);
      px(ox + 1, oy + 2, outline);
      px(ox + 8, oy + 2, outline);
      px(ox, oy + 3, outline, w: 1, h: 3);
      px(ox + 9, oy + 3, outline, w: 1, h: 3);
      px(ox + 1, oy + 6, outline, w: 8, h: 1);
      // Fill
      px(ox + 3, oy + 1, cloudFill, w: 3, h: 1);
      px(ox + 2, oy + 2, cloudFill, w: 6, h: 1);
      px(ox + 1, oy + 3, cloudFill, w: 8, h: 2);
      px(ox + 1, oy + 5, cloudShade, w: 8, h: 1);
    }

    void drawPixelSun(int cx, int cy) {
      // Sun rays
      px(cx, cy - 4, sunGold);
      px(cx, cy + 4, sunGold);
      px(cx - 4, cy, sunGold);
      px(cx + 4, cy, sunGold);
      px(cx - 3, cy - 3, sunGold);
      px(cx + 3, cy - 3, sunGold);
      px(cx - 3, cy + 3, sunGold);
      px(cx + 3, cy + 3, sunGold);
      // Core
      px(cx - 2, cy - 1, sunYellow, w: 5, h: 3);
      px(cx - 1, cy - 2, sunYellow, w: 3, h: 5);
      px(cx, cy, const Color(0xFFFEF08A), w: 2, h: 2);
    }

    if (weatherCode == 0) {
      // Clear sky: centered pixel sun
      drawPixelSun(7, 7);
    } else if (weatherCode <= 3) {
      // Partly cloudy: pixel sun behind pixel cloud
      px(8, 2, sunGold);
      px(11, 4, sunGold);
      px(10, 1, sunGold);
      px(7, 3, sunYellow, w: 3, h: 3);
      drawPixelCloud(2, 4);
    } else if (weatherCode == 45 || weatherCode == 48) {
      // Foggy
      drawPixelCloud(2, 2);
      px(3, 10, cloudShade, w: 8, h: 1);
      px(4, 12, cloudShade, w: 6, h: 1);
    } else if (weatherCode >= 95) {
      // Thunderstorm
      drawPixelCloud(2, 1);
      px(6, 8, outline, w: 3, h: 2);
      px(7, 8, lightning, w: 2, h: 2);
      px(5, 10, lightning, w: 3, h: 1);
      px(6, 11, lightning, w: 2, h: 2);
    } else if ((weatherCode >= 71 && weatherCode <= 77) ||
        (weatherCode >= 85 && weatherCode <= 86)) {
      // Snow
      drawPixelCloud(2, 2);
      px(3, 10, rainCyan);
      px(7, 11, rainCyan);
      px(10, 10, rainCyan);
      px(5, 12, cloudFill);
      px(9, 12, cloudFill);
    } else {
      // Rain / Drizzle / Showers
      drawPixelCloud(2, 2);
      px(4, 9, rainCyan, w: 1, h: 2);
      px(3, 11, rainCyan);
      px(7, 9, rainCyan, w: 1, h: 2);
      px(6, 11, rainCyan);
      px(10, 9, rainCyan, w: 1, h: 2);
      px(9, 11, rainCyan);
    }
  }

  @override
  bool shouldRepaint(covariant _RetroPixelWeatherPainter oldDelegate) {
    return oldDelegate.weatherCode != weatherCode || oldDelegate.isDark != isDark;
  }
}
