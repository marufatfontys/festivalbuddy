
import os
import requests
from datetime import date, datetime
from dotenv import load_dotenv
from google import genai

# Load environment variables
load_dotenv()

API_KEY = os.getenv("GEMINI_API_KEY")
MODEL = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")

FESTIVAL_API = "https://festivalbuddy.live/api/festivals"
WEATHER_API = "https://api.open-meteo.com/v1/forecast"

if not API_KEY:
    raise ValueError("GEMINI_API_KEY not found. Check your .env file.")

client = genai.Client(api_key=API_KEY)


def get_festivals():
    """Get approved festivals from Festival Buddy API."""

    response = requests.get(FESTIVAL_API, timeout=20)
    response.raise_for_status()

    data = response.json()

    # API can return a list or an object containing festivals
    if isinstance(data, list):
        festivals = data
    elif isinstance(data, dict):
        festivals = data.get("festivals", [])
    else:
        festivals = []

    return [
        festival for festival in festivals
        if festival.get("isApprovedByAdmin") is True
    ]


def find_festival(festival_name, festivals):
    """Find a festival by its name."""

    search_name = festival_name.strip().casefold()

    matches = [
        festival for festival in festivals
        if search_name in festival.get("name", "").casefold()
    ]

    if not matches:
        return None

    if len(matches) == 1:
        return matches[0]

    print("\nMultiple festivals found:")

    for index, festival in enumerate(matches, start=1):
        print(
            f"{index}. {festival.get('name')} "
            f"- {festival.get('city')} "
            f"- {festival.get('dates')}"
        )

    try:
        choice = int(input("\nChoose a festival number: "))
        if 1 <= choice <= len(matches):
            return matches[choice - 1]
    except ValueError:
        pass

    return None


def parse_festival_date(date_text):
    """Extract the first festival date from formats such as 18-20 July 2027."""

    formats = [
        "%d %B %Y",
        "%d %b %Y",
    ]

    import re

    match = re.search(
        r"(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})",
        date_text
    )

    if not match:
        raise ValueError(
            f"Unsupported festival date format: {date_text}"
        )

    date_value = " ".join(match.groups())

    for fmt in formats:
        try:
            return datetime.strptime(date_value, fmt).date()
        except ValueError:
            continue

    raise ValueError(f"Could not read festival date: {date_text}")


def get_weather(festival):
    """Get weather forecast using festival coordinates and date."""

    latitude = festival.get("latitude")
    longitude = festival.get("longitude")
    dates = festival.get("dates", "")

    if latitude is None or longitude is None:
        print("Festival coordinates are missing.")
        return None

    festival_date = parse_festival_date(dates)

    days_until = (festival_date - date.today()).days

    if days_until < 0:
        print("This festival has already taken place.")
        return None

    if days_until > 15:
        print(
            f"Festival date: {festival_date}\n"
            "Weather forecast is not available yet. "
            "Open-Meteo provides forecasts up to 16 days ahead."
        )
        return None

    params = {
        "latitude": latitude,
        "longitude": longitude,
        "daily": (
            "weather_code,"
            "temperature_2m_max,"
            "temperature_2m_min,"
            "precipitation_probability_max,"
            "wind_speed_10m_max"
        ),
        "start_date": festival_date.isoformat(),
        "end_date": festival_date.isoformat(),
        "timezone": "auto"
    }

    response = requests.get(
        WEATHER_API,
        params=params,
        timeout=20
    )
    response.raise_for_status()

    daily = response.json()["daily"]

    return {
        "date": daily["time"][0],
        "max_temperature": daily["temperature_2m_max"][0],
        "min_temperature": daily["temperature_2m_min"][0],
        "rain_probability": daily["precipitation_probability_max"][0],
        "wind_speed": daily["wind_speed_10m_max"][0],
        "weather_code": daily["weather_code"][0]
    }


def create_ai_tips(festival, weather):
    """Generate practical weather tips using Gemini."""

    prompt = f"""
You are Festival Buddy's weather assistant.

Create 2-3 short and practical weather tips for festival visitors.

Festival: {festival.get('name')}
City: {festival.get('city')}
Venue: {festival.get('venueAddress')}
Date: {weather['date']}

Weather information:
Maximum temperature: {weather['max_temperature']} °C
Minimum temperature: {weather['min_temperature']} °C
Rain probability: {weather['rain_probability']}%
Maximum wind speed: {weather['wind_speed']} km/h
Weather code: {weather['weather_code']}

Instructions:
- Use only the weather information provided.
- Do not invent weather conditions.
- Give practical advice for festival visitors.
- Keep the answer friendly and concise.
- Answer in English.
"""

    response = client.models.generate_content(
        model=MODEL,
        contents=prompt
    )

    return response.text


def main():
    print("\n===== FESTIVAL BUDDY WEATHER & AI =====\n")

    festival_name = input("Enter festival name: ")

    try:
        print("\nLoading festivals from Festival Buddy API...")

        festivals = get_festivals()

        print(f"{len(festivals)} approved festivals found.")

        festival = find_festival(festival_name, festivals)

        if festival is None:
            print("Festival not found. Check the festival name.")
            return

        print("\n===== FESTIVAL FOUND =====")
        print("Name:", festival.get("name"))
        print("City:", festival.get("city"))
        print("Date:", festival.get("dates"))

        print("\nGetting weather forecast...")

        weather = get_weather(festival)

        if weather is None:
            return

        print("\n===== WEATHER FORECAST =====")
        print("Date:", weather["date"])
        print("Maximum temperature:", weather["max_temperature"], "°C")
        print("Minimum temperature:", weather["min_temperature"], "°C")
        print("Rain probability:", weather["rain_probability"], "%")
        print("Wind speed:", weather["wind_speed"], "km/h")

        print("\nGemini AI is generating tips...")

        tips = create_ai_tips(festival, weather)

        print("\n===== GEMINI AI TIPS =====")
        print(tips)

    except requests.RequestException as error:
        print("\nAPI connection error:", error)

    except Exception as error:
        print("\nAn error occurred:", error)


if __name__ == "__main__":
    main()
