
# Weather Forecast - Open-Meteo API

## 1. Overview

Festival Buddy uses the Open-Meteo API to
retrieve weather forecasts for festival locations.

The feature helps users check the expected weather
before attending a festival.

## 2. API Provider

- Provider: Open-Meteo
- API: https://api.open-meteo.com/v1/forecast
- Authentication: Not required
- API Key: Not required

## 3. Files

### Weather Service
Location: lib/services/weather_service.dart

Responsibilities:
- Connects to the Open-Meteo API.
- Sends festival coordinates and date.
- Retrieves weather information.
- Processes the API response.

### Weather Forecast Card
Location: lib/widgets/weather_forecast_card.dart

Responsibilities:
- Displays maximum temperature.
- Displays minimum temperature.
- Displays rain probability.
- Displays wind speed.
- Shows weather conditions.

## 4. Weather Data

The application retrieves:

- Maximum temperature (°C)
- Minimum temperature (°C)
- Rain probability (%)
- Maximum wind speed (km/h)
- Weather condition code

## 5. Forecast Limitations

Open-Meteo provides forecasts up to 16 days ahead.

If the festival date is outside the available forecast
period, the application displays an unavailable message.

## 6. Integration

The Software CI developer needs to:

1. Import WeatherForecastCard into
   festival_detail_screen.dart.
2. Pass the festival latitude and longitude.
3. Pass the festival date as a DateTime.
4. Place the weather card below Festival Description.
5. Test the API integration.
