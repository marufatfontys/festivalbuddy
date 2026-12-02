import os
from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
from google.genai import types

from chatbot import (
    get_approved_festivals,
    create_system_prompt,
    get_genai_client,
)

load_dotenv()

app = Flask(__name__)
CORS(app)

GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite")


@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "status": "ok",
        "service": "Festival Buddy Chatbot API",
        "model": GEMINI_MODEL
    })


@app.route("/chat", methods=["POST"])
def chat():
    try:
        data = request.get_json() or {}
        user_message = str(data.get("message", "")).strip()

        if not user_message:
            return jsonify({"error": "Message is required"}), 400

        festivals = get_approved_festivals()
        if festivals is None:
            return jsonify({
                "error": "Could not retrieve verified festival database."
            }), 502

        system_prompt = create_system_prompt(festivals)
        prompt = system_prompt + "\n\nUser question: " + user_message

        client = get_genai_client()
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config=types.GenerateContentConfig(
                max_output_tokens=350,
                temperature=0.5
            )
        )

        reply_text = response.text.strip() if response.text else ""
        if not reply_text:
            return jsonify({
                "error": "I couldn't generate an answer. Please try again."
            }), 500

        return jsonify({
            "reply": reply_text,
            "model": GEMINI_MODEL
        })

    except Exception as error:
        return jsonify({
            "error": str(error)
        }), 500


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
