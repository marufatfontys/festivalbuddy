
import os
from flask import Flask, request, jsonify
from dotenv import load_dotenv
from google import genai

load_dotenv()

api_key = os.getenv("GEMINI_API_KEY")

if not api_key:
    raise ValueError("Gemini API key not found!")

client = genai.Client(api_key=api_key)

app = Flask(__name__)

@app.route("/", methods=["GET"])
def home():
    return "Festival Buddy Chatbot API is running!"

@app.route("/chat", methods=["POST"])
def chat():
    try:
        data = request.get_json()
        user_message = data.get("message", "")

        if not user_message.strip():
            return jsonify({"error": "Message is required"}), 400

        response = client.models.generate_content(
            model="gemini-3.5-flash-lite",
            contents=f"""
            You are Festival Buddy's AI assistant.
            Help users with festivals and festival experiences.
            Be friendly and helpful.
            Do not invent specific festival dates or events.

            User question: {user_message}
            """
        )

        return jsonify({
            "reply": response.text
        })

    except Exception as error:
        return jsonify({
            "error": str(error)
        }), 500


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
