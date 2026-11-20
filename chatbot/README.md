
# Festival Buddy Chatbot

## Overview
AI-powered festival companion chatbot for the Festival Buddy mobile & web application, powered by Google's latest **Gemini 2.5 Flash** model.

## Technologies
- Python 3.10+
- Flask & Flask-CORS
- Google GenAI SDK (`google-genai`)
- Model: `gemini-2.5-flash`

## Features
- AI-powered real-time festival assistance
- Knowledge of active events (RockFest, ArtFest, FoodFest), stages, lineups, transit, and sustainability points
- REST API integration for Flutter app (`POST /chat`)

## API Endpoints

### 1. Health Check
`GET /`
```json
{
  "status": "ok",
  "service": "Festival Buddy Chatbot API",
  "model": "gemini-2.5-flash"
}
```

### 2. Chat
`POST /chat`

Request:
```json
{
  "message": "Where are the free water refill stations at RockFest?"
}
```

Response:
```json
{
  "reply": "At RockFest in Waalre, there are 10 free drinking water refill points across the festival grounds...",
  "model": "gemini-2.5-flash"
}
```

## Setup & Running

1. Install dependencies:
```bash
pip install -r requirements.txt
```

2. Environment Variables:
Create `.env` in the `chatbot` folder (or project root):
```env
GEMINI_API_KEY=your_gemini_api_key
GEMINI_MODEL=gemini-2.5-flash
PORT=5000
```

3. Run the service:
```bash
python chatbot.py
```
The chatbot server will be live at `http://localhost:5000`.

