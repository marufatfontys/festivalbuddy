import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/festival_models.dart';
import '../services/weather_service.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';

/// Minimal mobile-home-screen style Weather widget with centered condition icon
/// and an AI-powered Tips box underneath analyzing weather, venue, and lineup.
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

    // Show instant smart tips right away, then refine with AI backend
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Minimal Weather Box
        PixelCard(
          strokeColor: borderAccent,
          strokeWidth: 1.8,
          stepSize: 6.0,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Weather',
                    style: ArcadeStyle.pixel(
                      fontSize: 13,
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
              const SizedBox(height: 12),
              if (_loadingWeather)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                  ),
                )
              else if (_forecast == null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'Weather unavailable right now.',
                      style: ArcadeStyle.body(fontSize: 13, color: textSecondary),
                    ),
                  ),
                )
              else
                Center(
                  child: Column(
                    children: [
                      SizedBox(
                        width: 68,
                        height: 68,
                        child: CustomPaint(
                          painter: _WeatherConditionPainter(
                            weatherCode: _forecast!.weatherCode,
                            isDark: isDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_forecast!.temperatureMax.round()}°C',
                        style: ArcadeStyle.pixel(
                          fontSize: 26,
                          color: textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _forecast!.description,
                        style: ArcadeStyle.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: yellow,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Low ${_forecast!.temperatureMin.round()}°C  •  Rain ${_forecast!.rainProbability}%  •  Wind ${_forecast!.windSpeed.round()} km/h',
                        textAlign: TextAlign.center,
                        style: ArcadeStyle.body(
                          fontSize: 12,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // 2. AI Tips Box Underneath
        if (_tips != null && _tips!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? ArcadeStyle.magenta.withValues(alpha: 0.75)
                    : ArcadeStyle.daylightMagenta.withValues(alpha: 0.75),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Tips',
                  style: ArcadeStyle.pixel(
                    fontSize: 12,
                    color: isDark
                        ? ArcadeStyle.magentaHot
                        : ArcadeStyle.daylightMagenta,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _tips!,
                  style: ArcadeStyle.body(
                    fontSize: 13,
                    color: textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Custom-drawn minimal weather icon (Sun / Cloud / Rain / Snow / Storm / Fog)
/// so it renders crisply over Shorebird OTA without depending on font glyphs.
class _WeatherConditionPainter extends CustomPainter {
  _WeatherConditionPainter({
    required this.weatherCode,
    required this.isDark,
  });

  final int weatherCode;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cloudColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF64748B);
    const sunColor = Color(0xFFFFCC00);
    final rainColor = isDark ? const Color(0xFF22D3EE) : const Color(0xFF0284C7);

    void drawSun(Offset center, double r) {
      final sunPaint = Paint()..color = sunColor;
      canvas.drawCircle(center, r, sunPaint);
      final rayPaint = Paint()
        ..color = sunColor
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final p1 = Offset(
          center.dx + math.cos(a) * (r + 4),
          center.dy + math.sin(a) * (r + 4),
        );
        final p2 = Offset(
          center.dx + math.cos(a) * (r + 9),
          center.dy + math.sin(a) * (r + 9),
        );
        canvas.drawLine(p1, p2, rayPaint);
      }
    }

    void drawCloud(Offset offset, double scale) {
      final p = Paint()..color = cloudColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            offset.dx + 6 * scale,
            offset.dy + 14 * scale,
            38 * scale,
            16 * scale,
          ),
          Radius.circular(8 * scale),
        ),
        p,
      );
      canvas.drawCircle(
        Offset(offset.dx + 18 * scale, offset.dy + 14 * scale),
        10 * scale,
        p,
      );
      canvas.drawCircle(
        Offset(offset.dx + 31 * scale, offset.dy + 11 * scale),
        12 * scale,
        p,
      );
    }

    if (weatherCode == 0) {
      // Clear sky: centered sun
      drawSun(Offset(w * 0.5, h * 0.5), w * 0.22);
    } else if (weatherCode <= 3) {
      // Partly cloudy: sun peeking behind cloud
      drawSun(Offset(w * 0.64, h * 0.34), w * 0.14);
      drawCloud(Offset(w * 0.10, h * 0.28), 1.05);
    } else if (weatherCode == 45 || weatherCode == 48) {
      // Foggy
      drawCloud(Offset(w * 0.14, h * 0.18), 0.95);
      final fogPaint = Paint()
        ..color = cloudColor.withValues(alpha: 0.75)
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(w * 0.22, h * 0.70), Offset(w * 0.78, h * 0.70), fogPaint);
      canvas.drawLine(Offset(w * 0.28, h * 0.82), Offset(w * 0.72, h * 0.82), fogPaint);
    } else if (weatherCode >= 95) {
      // Thunderstorm
      drawCloud(Offset(w * 0.14, h * 0.14), 1.0);
      final boltPaint = Paint()
        ..color = sunColor
        ..style = PaintingStyle.fill;
      final bolt = Path()
        ..moveTo(w * 0.52, h * 0.52)
        ..lineTo(w * 0.40, h * 0.72)
        ..lineTo(w * 0.50, h * 0.72)
        ..lineTo(w * 0.44, h * 0.90)
        ..lineTo(w * 0.62, h * 0.66)
        ..lineTo(w * 0.51, h * 0.66)
        ..close();
      canvas.drawPath(bolt, boltPaint);
    } else if ((weatherCode >= 71 && weatherCode <= 77) ||
        (weatherCode >= 85 && weatherCode <= 86)) {
      // Snow
      drawCloud(Offset(w * 0.14, h * 0.16), 1.0);
      final snowPaint = Paint()..color = isDark ? Colors.white : const Color(0xFF0284C7);
      for (final dx in [0.32, 0.50, 0.68]) {
        canvas.drawCircle(Offset(w * dx, h * 0.74), 2.8, snowPaint);
        canvas.drawCircle(Offset(w * (dx - 0.05), h * 0.86), 2.4, snowPaint);
      }
    } else {
      // Rain / Drizzle / Showers
      drawCloud(Offset(w * 0.14, h * 0.16), 1.0);
      final dropPaint = Paint()
        ..color = rainColor
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      for (final dx in [0.32, 0.50, 0.68]) {
        canvas.drawLine(
          Offset(w * dx, h * 0.65),
          Offset(w * (dx - 0.05), h * 0.80),
          dropPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeatherConditionPainter oldDelegate) {
    return oldDelegate.weatherCode != weatherCode || oldDelegate.isDark != isDark;
  }
}
