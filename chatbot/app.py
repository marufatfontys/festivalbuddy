import os

from dotenv import load_dotenv
from flask import Flask, jsonify, request
from flask_cors import CORS
from google.genai import types

load_dotenv()

from chatbot import (
    create_system_prompt,
    get_approved_festivals,
    get_festival_weather_context,
    get_genai_client,
    get_weather_data,
)
import json
import random

app = Flask(__name__)
CORS(app)

GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite")


@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "status": "ok",
        "service": "Festival Buddy Chatbot API",
        "model": GEMINI_MODEL,
    })


@app.route("/chat", methods=["POST"])
def chat():
    try:
        data = request.get_json(silent=True) or {}
        user_message = str(data.get("message", "")).strip()
        if not user_message:
            return jsonify({"error": "Message is required"}), 400

        festivals = get_approved_festivals()
        if festivals is None:
            return jsonify({"error": "Could not retrieve verified festival database."}), 502

        history = data.get("conversation_history", [])
        if not isinstance(history, list):
            history = []
        history = [
            item for item in history[-12:]
            if isinstance(item, dict) and isinstance(item.get("text"), str)
        ]
        history_text = "\n".join(
            f'{item.get("role", "User")}: {item["text"]}' for item in history
        ) or "No previous messages."


        user_name = data.get("userName")
        user_role = data.get("role") or "guest"
        user_lat = data.get("userLat")
        user_lng = data.get("userLng")

        weather_context = get_festival_weather_context(
            user_message, festivals, history, user_lat=user_lat, user_lng=user_lng
        )
        prompt = (
            create_system_prompt(festivals, user_name=user_name, user_role=user_role)
            + "\n\nPREVIOUS CONVERSATION:\n" + history_text
            + "\n\n" + weather_context
            + "\n\nCurrent user question: " + user_message
            + "\nLANGUAGE REQUIREMENT: Answer in the exact same language as the current user question."
            + "\nUse the previous conversation to understand follow-up questions."
        )

        client = get_genai_client()
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config=types.GenerateContentConfig(
                max_output_tokens=350,
                temperature=0.5,
            ),
        )
        reply = response.text.strip() if response.text else ""
        if not reply:
            return jsonify({"error": "I couldn't generate an answer. Please try again."}), 500

        return jsonify({"reply": reply, "model": GEMINI_MODEL})
    except Exception as error:
        app.logger.exception("Chat request failed")
        return jsonify({"error": str(error)}), 500


@app.route("/bubbles", methods=["POST"])
def bubbles():
    """Short, personalized speech-bubble lines for the walking AI Buddy."""
    try:
        data = request.get_json(silent=True) or {}
        user_name = str(data.get("userName") or "").strip().split(" ")[0][:20]
        user_role = str(data.get("role") or "guest")
        count = max(1, min(int(data.get("count", 6)), 10))
        avoid = [str(x)[:60] for x in (data.get("avoid") or [])][:30]

        festivals = get_approved_festivals() or []
        picks = random.sample(festivals, min(3, len(festivals)))
        fest_lines = [
            f'- {f.get("name")} ({f.get("dates", "")}, {f.get("city", "")})' for f in picks
        ]
        weather_line = ""
        if picks and picks[0].get("city"):
            w = get_weather_data(str(picks[0]["city"]))
            if w and w.get("forecasts"):
                d = w["forecasts"][0]
                weather_line = (
                    f'Today in {w["city"]}: {d["conditions"]}, '
                    f'{d["temperature_max"]}°C, rain {d["rain_probability"]}%.'
                )

        prompt = (
            "You write tiny speech-bubble lines for 'Buddy', a cute retro pixel-art "
            "mascot walking along the bottom of the Festival Buddy app. "
            f"Write {count} DIFFERENT lines. Rules: max 28 characters each, "
            "friendly, helpful, playful, at most one emoji, no quotes, no hashtags. "
            "Each line should invite the user to tap Buddy or hint at something "
            "Buddy can help with (tickets, maps, lineups, weather, friends, tips).\n"
            f"User first name: {user_name or 'unknown (do not use a name)'}\n"
            f"User role: {user_role} (organizer = runs festivals; visitor = attends)\n"
            "Festivals in the app:\n" + ("\n".join(fest_lines) or "- none") + "\n"
            + (weather_line + "\n" if weather_line else "")
            + ("Do NOT repeat these: " + " | ".join(avoid) + "\n" if avoid else "")
            + 'Return ONLY a JSON array of strings, e.g. ["Hi!", "Need a map?"]'
        )

        client = get_genai_client()
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config=types.GenerateContentConfig(
                max_output_tokens=300,
                temperature=1.0,
                response_mime_type="application/json",
            ),
        )
        raw = (response.text or "").strip()
        lines = json.loads(raw) if raw else []
        lines = [
            str(x).strip().strip('"')[:40]
            for x in lines
            if isinstance(x, str) and str(x).strip()
        ]
        if not lines:
            return jsonify({"error": "No bubble lines generated"}), 500
        return jsonify({"messages": lines[:count], "model": GEMINI_MODEL})
    except Exception as error:
        app.logger.exception("Bubble request failed")
        return jsonify({"error": str(error)}), 500


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
