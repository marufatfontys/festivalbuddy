import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/festival_models.dart';
import 'api_service.dart';

/// Handles weather forecasts using the free Open-Meteo API.
class WeatherService {
  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

  /// Parses strings like "18–19 May" or "24-25 June" into an upcoming DateTime.
  static DateTime parseFestivalDate(String dates) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    final now = DateTime.now();
    final lower = dates.toLowerCase();
    int month = now.month;
    for (final entry in months.entries) {
      if (lower.contains(entry.key)) {
        month = entry.value;
        break;
      }
    }
    final dayMatch = RegExp(r'\d+').firstMatch(lower);
    final day = dayMatch != null ? (int.tryParse(dayMatch.group(0)!) ?? 1).clamp(1, 28) : now.day;
    var candidate = DateTime(now.year, month, day);
    if (candidate.isBefore(DateTime(now.year, now.month, now.day))) {
      candidate = DateTime(now.year + 1, month, day);
    }
    return candidate;
  }

  /// Fetches the weather forecast for a festival location and date.
  /// If [festivalDate] is more than 15 days away (outside Open-Meteo's 16-day
  /// window), falls back to today's live weather at that venue.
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
      final bool isFallback = daysDifference < 0 || daysDifference > 15;
      final queryDate = isFallback ? today : targetDate;

      final date = '${queryDate.year}-'
          '${queryDate.month.toString().padLeft(2, '0')}-'
          '${queryDate.day.toString().padLeft(2, '0')}';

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

      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final daily = data['daily'] as Map<String, dynamic>;

      return WeatherForecast(
        temperatureMax: (daily['temperature_2m_max'][0] as num).toDouble(),
        temperatureMin: (daily['temperature_2m_min'][0] as num).toDouble(),
        rainProbability:
            (daily['precipitation_probability_max'][0] as num?)?.toInt() ?? 0,
        windSpeed: (daily['wind_speed_10m_max'][0] as num).toDouble(),
        weatherCode: (daily['weather_code'][0] as num).toInt(),
        isLiveVenueFallback: isFallback,
      );
    } catch (_) {
      return null;
    }
  }

  /// Generates instant local tips from weather, venue, and lineup times.
  static String buildLocalWeatherTips({
    required Festival festival,
    required WeatherForecast weather,
  }) {
    final tips = <String>[];
    final isRainy = weather.rainProbability >= 45 ||
        (weather.weatherCode >= 51 && weather.weatherCode <= 67) ||
        (weather.weatherCode >= 80 && weather.weatherCode <= 82) ||
        weather.weatherCode >= 95;

    if (isRainy) {
      tips.add(
        "It's looking rainy (${weather.rainProbability}% chance) in ${festival.city} — don't forget to bring a raincoat or compact umbrella and waterproof shoes.",
      );
    } else if (weather.temperatureMax >= 24) {
      tips.add(
        'Warm weather ahead (${weather.temperatureMax.round()}°C) at ${festival.city} — pack sunglasses, sunscreen, and use the free water refill points.',
      );
    } else if (weather.temperatureMin <= 10) {
      tips.add(
        'Chilly evening ahead (down to ${weather.temperatureMin.round()}°C) — bring a warm jacket or hoodie for the late sets.',
      );
    } else {
      tips.add(
        'Comfortable ${weather.description.toLowerCase()} conditions (${weather.temperatureMin.round()}°–${weather.temperatureMax.round()}°C) in ${festival.city} — light layers will keep you comfortable all day.',
      );
    }

    if (weather.windSpeed >= 25) {
      tips.add(
        'Expect breezy ${weather.windSpeed.round()} km/h winds at ${festival.venueAddress} — a windbreaker will help.',
      );
    }

    if (festival.lineup.isNotEmpty) {
      final first = festival.lineup.first;
      final last = festival.lineup.last;
      tips.add(
        'Sets run from ${first.timeRange} (${first.artist}) through ${last.timeRange} (${last.artist}) — good luck at ${festival.name}!',
      );
    } else {
      tips.add('Good luck and have a great time at ${festival.name}!');
    }

    return tips.join(' ');
  }

  /// Calls AI backend to analyze weather, venue location, and lineup times,
  /// falling back gracefully to [buildLocalWeatherTips] if offline/slow.
  static Future<String> fetchAiWeatherTips({
    required Festival festival,
    required WeatherForecast weather,
  }) async {
    final fallback = buildLocalWeatherTips(
      festival: festival,
      weather: weather,
    );
    try {
      final lineupSummary = festival.lineup.isEmpty
          ? 'All-day schedule'
          : festival.lineup
              .take(4)
              .map((s) => '${s.artist} (${s.dayLabel} ${s.timeRange})')
              .join(', ');

      final prompt =
          'Give 2-3 short, friendly, practical tips (max 45 words total, plain text, no markdown bullets) for a visitor attending ${festival.name} at ${festival.venueAddress}, ${festival.city}. '
          'Weather: ${weather.description}, high ${weather.temperatureMax.round()}°C, low ${weather.temperatureMin.round()}°C, rain chance ${weather.rainProbability}%, wind ${weather.windSpeed.round()} km/h. '
          'Lineup times: $lineupSummary. End with a short encouraging sign-off like "Good luck at the festival!"';

      final reply = await ApiService.sendChatMessage(
        prompt,
        userRole: 'visitor',
      ).timeout(const Duration(seconds: 6));

      final trimmed = reply.trim();
      if (trimmed.isNotEmpty &&
          !trimmed.toLowerCase().contains('i can help you with')) {
        return trimmed;
      }
    } catch (_) {}
    return fallback;
  }
}

/// Weather information returned by Open-Meteo.
class WeatherForecast {
  final double temperatureMax;
  final double temperatureMin;
  final int rainProbability;
  final double windSpeed;
  final int weatherCode;
  final bool isLiveVenueFallback;

  const WeatherForecast({
    required this.temperatureMax,
    required this.temperatureMin,
    required this.rainProbability,
    required this.windSpeed,
    required this.weatherCode,
    this.isLiveVenueFallback = false,
  });

  String get description {
    if (weatherCode == 0) return 'Clear sky';
    if (weatherCode <= 3) return 'Partly cloudy';
    if (weatherCode == 45 || weatherCode == 48) return 'Foggy';
    if (weatherCode >= 51 && weatherCode <= 57) return 'Drizzle';
    if (weatherCode >= 61 && weatherCode <= 67) return 'Rain';
    if (weatherCode >= 71 && weatherCode <= 77) return 'Snow';
    if (weatherCode >= 80 && weatherCode <= 82) return 'Rain showers';
    if (weatherCode >= 85 && weatherCode <= 86) return 'Snow showers';
    if (weatherCode >= 95) return 'Thunderstorm';
    return 'Cloudy';
  }
}
