import os
from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
from google import genai

load_dotenv()

app = Flask(__name__)
CORS(app)

GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-3.5-flash-lite")


def _local_fallback_reply(user_message: str) -> str:
    lower = user_message.lower()
    if "water" in lower or "drink" in lower or "refill" in lower:
        return (
            "Free Water Refills: RockFest has 10 free chilled tap water refill "
            "points, and ArtFest & FoodFest offer unlimited free drinking water. "
            "Bring a reusable cup or grab a smart token cup at the entrance!"
        )
    if "rock" in lower:
        return (
            "RockFest takes place on 18-19 May in Waalre, Netherlands (€35 entry). "
            "Headliners include The Electric Hawks and Neon Thunder, with shuttles "
            "every 15 minutes from Eindhoven Central Station."
        )
    if "art" in lower:
        return (
            "ArtFest is on 24-25 June in Delft, Netherlands (€25 entry), featuring "
            "illuminated galleries and interactive sculptures just a 5-min walk "
            "from Delft Centraal."
        )
    if "food" in lower:
        return (
            "FoodFest is on 1-2-3 July in Amsterdam (€25 entry) with 40+ artisan "
            "food trucks and an acoustic stage right off Metro 52 North Gate."
        )
    return (
        "Hey! I'm Festival Buddy AI. Ask me about RockFest, ArtFest, FoodFest, "
        "free water refills, transit shuttles, sustainability perks, or tickets!"
    )


@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "status": "ok",
        "service": "Festival Buddy Chatbot API",
        "model": GEMINI_MODEL,
        "source": "python-chatbot",
    })


@app.route("/chat", methods=["POST"])
def chat():
    try:
        data = request.get_json() or {}
        user_message = data.get("message", "")

        if not user_message.strip():
            return jsonify({"error": "Message is required"}), 400

        api_key = os.getenv("GEMINI_API_KEY")
        if api_key:
            client = genai.Client(api_key=api_key)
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
            models_to_try = list(
                dict.fromkeys([
                    GEMINI_MODEL if GEMINI_MODEL != "gemini-3.8-flash" else "gemini-3.5-flash-lite",
                    "gemini-3.5-flash-lite",
                    "gemini-3.8-flash",
                ])
            )
            last_error = None
            for model_name in models_to_try:
                try:
                    response = client.models.generate_content(
                        model=model_name,
                        contents=system_prompt,
                    )
                    if getattr(response, "text", None):
                        return jsonify({
                            "reply": response.text,
                            "model": model_name,
                            "source": "python-chatbot",
                        })
                except Exception as model_err:
                    last_error = model_err

            if last_error is not None:
                app.logger.warning("Gemini API fallback triggered: %s", last_error)

        return jsonify({
            "reply": _local_fallback_reply(user_message),
            "model": "python-chatbot-fallback",
            "source": "python-chatbot",
        })

    except Exception as error:
        return jsonify({
            "error": str(error),
            "source": "python-chatbot",
        }), 500


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=False)
