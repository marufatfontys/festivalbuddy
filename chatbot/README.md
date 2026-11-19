
# Festival Buddy Chatbot

## Overview
AI-powered chatbot for the Festival Buddy application.

## Technologies
- Python
- Flask
- Google Gemini API

## Features
- AI-powered conversations
- Festival-related assistance
- REST API integration

## API Endpoint

POST /chat

Request:
{
  "message": "Hello"
}

Response:
{
  "reply": "Hello! Welcome to Festival Buddy!"
}

## Installation

Install dependencies:

pip install -r requirements.txt

## Environment Variables

Create a .env file:

GEMINI_API_KEY=your_api_key

Never upload your API key to GitHub.
