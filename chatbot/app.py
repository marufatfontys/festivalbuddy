import json
import os
import random
import re

from dotenv import load_dotenv
from flask import Flask, jsonify, request
from flask_cors import CORS
from google.genai import types

load_dotenv()

from chatbot import (
    create_system_prompt,
    get_approved_festivals,
    get_genai_client,
    get_model_chain,
    get_weather_data,
    make_weather_tool,
)

app = Flask(__name__)
CORS(app)

GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3.5-flash")


def _build_multi_turn_contents(history, user_message):
    """Convert conversation history + current message into native Gemini user/model turns."""
    contents = []
    # Skip leading canned bot greeting so it never pollutes festival/location context
    trimmed = list(history[-12:])
    while trimmed and str(trimmed[0].get("role", "")).lower() != "user":
        trimmed.pop(0)

    for item in trimmed:
        text = str(item.get("text", "")).strip()
        if not text:
            continue
        role = "user" if str(item.get("role", "")).lower() == "user" else "model"
        # Merge adjacent same-role turns cleanly for Gemini API compliance
        if contents and contents[-1].role == role:
            contents[-1].parts.append(types.Part.from_text(text=text))
        else:
            contents.append(
                types.Content(role=role, parts=[types.Part.from_text(text=text)])
            )

    if contents and contents[-1].role == "user":
        contents[-1].parts.append(types.Part.from_text(text=user_message))
    else:
        contents.append(
            types.Content(role="user", parts=[types.Part.from_text(text=user_message)])
        )
    return contents


def _parse_optional_coord(val):
    if val is None or val == "":
        return None
    try:
        num = float(val)
        if abs(num) < 0.0001:
            return None
        return num
    except (TypeError, ValueError):
        return None


@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "status": "ok",
        "service": "Festival Buddy Chatbot API",
        "model": os.getenv("GEMINI_MODEL", GEMINI_MODEL),
        "fallback_chain": get_model_chain(),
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

        user_name = data.get("userName")
        user_role = data.get("role") or "guest"
        user_lat = _parse_optional_coord(data.get("userLat"))
        user_lng = _parse_optional_coord(data.get("userLng"))
        has_gps = user_lat is not None and user_lng is not None
        raw_tickets = data.get("userTickets")
        user_tickets = raw_tickets if isinstance(raw_tickets, list) else None

        system_instruction = create_system_prompt(
            festivals,
            user_name=user_name,
            user_role=user_role,
            has_gps=has_gps,
            user_tickets=user_tickets,
        )
        contents = _build_multi_turn_contents(history, user_message)
        weather_tool = make_weather_tool(festivals, user_lat=user_lat, user_lng=user_lng)

        client = get_genai_client()
        last_error = None
        for model_name in get_model_chain():
            try:
                response = client.models.generate_content(
                    model=model_name,
                    contents=contents,
                    config=types.GenerateContentConfig(
                        system_instruction=system_instruction,
                        tools=[weather_tool],
                        automatic_function_calling=types.AutomaticFunctionCallingConfig(
                            maximum_remote_calls=3
                        ),
                        thinking_config=types.ThinkingConfig(thinking_budget=0),
                        max_output_tokens=1024,
                        temperature=0.45,
                    ),
                )
                reply = (response.text or "").strip()
                if reply:
                    # Strip any stray Markdown bold/italic asterisks since mobile chat UI renders plain text
                    reply = re.sub(r"\*\*(.+?)\*\*", r"\1", reply)
                    reply = reply.replace("**", "")
                    return jsonify({"reply": reply, "model": model_name})
            except Exception as model_err:
                last_error = model_err
                app.logger.warning("Model %s failed (%s); trying fallback...", model_name, model_err)
                continue

        return jsonify({"error": str(last_error or "Could not generate an answer.")}), 503
    except Exception as error:
        app.logger.exception("Chat request failed")
        return jsonify({"error": str(error)}), 500


@app.route("/bubbles", methods=["POST"])
def bubbles():
    """Short, personalized speech-bubble lines for the walking AI Buddy."""
    try:
        data = request.get_json(silent=True) or {}
        user_name = str(data.get("userName") or "").strip().split(" ")[0][:20]
        if user_name.lower() == "guest":
            user_name = ""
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
        bubble_models = get_model_chain("gemini-3.5-flash-lite")
        last_error = None
        for model_name in bubble_models:
            try:
                response = client.models.generate_content(
                    model=model_name,
                    contents=prompt,
                    config=types.GenerateContentConfig(
                        thinking_config=types.ThinkingConfig(thinking_budget=0),
                        max_output_tokens=512,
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
                if lines:
                    return jsonify({"messages": lines[:count], "model": model_name})
            except Exception as model_err:
                last_error = model_err
                app.logger.warning("Bubble model %s failed (%s); trying fallback...", model_name, model_err)
                continue

        return jsonify({"error": str(last_error or "No bubble lines generated")}), 503
    except Exception as error:
        app.logger.exception("Bubble request failed")
        return jsonify({"error": str(error)}), 500


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
