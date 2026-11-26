
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Handles weather forecasts using the free Open-Meteo API.
class WeatherService {
  static const String _baseUrl =
      'https://api.open-meteo.com/v1/forecast';

  /// Fetches the weather forecast for a festival location and date.
  static Future<WeatherForecast?> getForecast({
    required double latitude,
    required double longitude,
    required DateTime festivalDate,
  }) async {
    try {
      final now = DateTime.now();

      final today = DateTime(now.year, now.month, now.day);
      final targetDate = DateTime(
        festivalDate.year,
        festivalDate.month,
        festivalDate.day,
      );

      final daysDifference = targetDate.difference(today).inDays;

      // Open-Meteo provides forecasts up to 16 days ahead.
      if (daysDifference < 0 || daysDifference > 15) {
        return null;
      }

      final date = '${targetDate.year}-'
          '${targetDate.month.toString().padLeft(2, '0')}-'
          '${targetDate.day.toString().padLeft(2, '0')}';

      final uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'latitude': latitude.toString(),
          'longitude': longitude.toString(),
          'daily': 'weather_code,temperature_2m_max,'
              'temperature_2m_min,precipitation_probability_max,'
              'wind_speed_10m_max',
          'start_date': date,
          'end_date': date,
          'timezone': 'auto',
        },
      );

      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return null;
      }

      final data = jsonDecode(response.body)
          as Map<String, dynamic>;

      final daily = data['daily'] as Map<String, dynamic>;

      return WeatherForecast(
        temperatureMax:
            (daily['temperature_2m_max'][0] as num).toDouble(),
        temperatureMin:
            (daily['temperature_2m_min'][0] as num).toDouble(),
        rainProbability:
            (daily['precipitation_probability_max'][0] as num)
                .toInt(),
        windSpeed:
            (daily['wind_speed_10m_max'][0] as num).toDouble(),
        weatherCode:
            (daily['weather_code'][0] as num).toInt(),
      );
    } catch (e) {
      return null;
    }
  }
}

/// Weather information returned by Open-Meteo.
class WeatherForecast {
  final double temperatureMax;
  final double temperatureMin;
  final int rainProbability;
  final double windSpeed;
  final int weatherCode;

  const WeatherForecast({
    required this.temperatureMax,
    required this.temperatureMin,
    required this.rainProbability,
    required this.windSpeed,
    required this.weatherCode,
  });

  String get description {
    if (weatherCode == 0) return 'Clear sky';
    if (weatherCode <= 3) return 'Partly cloudy';
    if (weatherCode == 45 || weatherCode == 48) {
      return 'Foggy';
    }
    if (weatherCode >= 51 && weatherCode <= 57) {
      return 'Drizzle';
    }
    if (weatherCode >= 61 && weatherCode <= 67) {
      return 'Rain';
    }
    if (weatherCode >= 71 && weatherCode <= 77) {
      return 'Snow';
    }
    if (weatherCode >= 80 && weatherCode <= 82) {
      return 'Rain showers';
    }
    if (weatherCode >= 85 && weatherCode <= 86) {
      return 'Snow showers';
    }
    if (weatherCode >= 95) return 'Thunderstorm';

    return 'Unknown weather';
  }
}
