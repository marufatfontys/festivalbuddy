
import 'package:flutter/material.dart';
import '../services/weather_service.dart';

class WeatherForecastCard extends StatelessWidget {
  final double latitude;
  final double longitude;
  final DateTime festivalDate;

  const WeatherForecastCard({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.festivalDate,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    return FutureBuilder<WeatherForecast?>(
      future: WeatherService.getForecast(
        latitude: latitude,
        longitude: longitude,
        festivalDate: festivalDate,
      ),
      builder: (context, snapshot) {
        final borderColor = isDark
            ? const Color(0xFF00E5FF)
            : const Color(0xFF0891B2);

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF17212B)
                : const Color(0xFFF0F9FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.wb_cloudy_rounded,
                    color: borderColor,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Weather Forecast',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (snapshot.connectionState ==
                  ConnectionState.waiting)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (snapshot.data == null ||
                  snapshot.hasError)
                Text(
                  'Weather forecast is not available yet.',
                  style: TextStyle(
                    color: isDark
                        ? Colors.white70
                        : Colors.black54,
                  ),
                )
              else
                _buildWeatherInfo(
                  snapshot.data!,
                  isDark,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWeatherInfo(
    WeatherForecast weather,
    bool isDark,
  ) {
    final textColor =
        isDark ? Colors.white : Colors.black87;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _getWeatherIcon(weather.weatherCode),
              size: 44,
              color: Colors.orange,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  '${weather.temperatureMax.round()}°C',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  weather.description,
                  style: TextStyle(
                    color: textColor.withValues(alpha: 0.7),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        Divider(
          color: textColor.withValues(alpha: 0.15),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment:
              MainAxisAlignment.spaceBetween,
          children: [
            _weatherDetail(
              Icons.thermostat,
              'Min temp',
              '${weather.temperatureMin.round()}°C',
              textColor,
            ),
            _weatherDetail(
              Icons.water_drop,
              'Rain chance',
              '${weather.rainProbability}%',
              textColor,
            ),
            _weatherDetail(
              Icons.air,
              'Wind',
              '${weather.windSpeed.round()} km/h',
              textColor,
            ),
          ],
        ),
      ],
    );
  }

  IconData _getWeatherIcon(int code) {
    if (code == 0) return Icons.wb_sunny;
    if (code <= 3) return Icons.cloud;
    if (code <= 48) return Icons.foggy;
    if (code <= 67) return Icons.water_drop;
    if (code <= 77) return Icons.ac_unit;
    if (code <= 82) return Icons.grain;
    if (code <= 86) return Icons.ac_unit;
    if (code >= 95) return Icons.thunderstorm;

    return Icons.cloud;
  }

  Widget _weatherDetail(
    IconData icon,
    String label,
    String value,
    Color textColor,
  ) {
    return Column(
      children: [
        Icon(
          icon,
          color: textColor.withValues(alpha: 0.7),
          size: 20,
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.65),
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}
