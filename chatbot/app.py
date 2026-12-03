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
)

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
        weather_context = get_festival_weather_context(
            user_message, festivals, history
        )
        prompt = (
            create_system_prompt(
                festivals,
                user_name=user_name,
                user_role=user_role,
            )
            + "\n\nPREVIOUS CONVERSATION:\n" + history_text
            + "\n\n" + weather_context
            + "\n\nCurrent user question: " + user_message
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


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
