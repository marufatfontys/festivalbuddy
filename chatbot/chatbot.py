
import os
from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
from google import genai

load_dotenv()

app = Flask(__name__)
CORS(app)

GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")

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
        api_key = os.getenv("GEMINI_API_KEY")
        if not api_key:
            return jsonify({
                "error": "Gemini API key not found. Please set GEMINI_API_KEY in your .env file."
            }), 500

        client = genai.Client(api_key=api_key)

        data = request.get_json() or {}
        user_message = data.get("message", "")

        if not user_message.strip():
            return jsonify({"error": "Message is required"}), 400

        system_prompt = f"""
You are Festival Buddy's official AI assistant.
Help festivalgoers and organizers with festivals, navigation, sustainability, tickets, and event schedules.
Keep your responses friendly, concise, and helpful.

Active Official Festivals in Festival Buddy:
- RockFest (18-19 May, Waalre, Netherlands): €35 admission. Lineup includes The Electric Hawks, Neon Thunder. Free tap water refill stations, first aid quiet zones, festival shuttle from Eindhoven Station.
- ArtFest (24-25 June, Delft, Netherlands): €25 admission. Visual arts, illuminated galleries, interactive sculpture. 5-min walk from Delft Centraal, free guarded bicycle parking.
- FoodFest (1-2-3 July, Amsterdam, Netherlands): €25 admission. Artisan street food trucks, world flavors, acoustic live sessions. Metro 52 North Gate connection, public transit discount.

User question: {user_message}
"""

        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=system_prompt
        )

        return jsonify({
            "reply": response.text,
            "model": GEMINI_MODEL
        })

    except Exception as error:
        return jsonify({
            "error": str(error)
        }), 500


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)

