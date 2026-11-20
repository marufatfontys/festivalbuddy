import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/festival_models.dart';

class ApiService {
  /// Live Vercel REST API URL connected to Turso Cloud SQLite
  static const String cloudApiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://festivalbuddy-seven.vercel.app',
  );

  // Configured dynamically:
  // - On Web in production (Vercel): uses the same Vercel domain automatically (Uri.base.origin)
  // - On Web locally (localhost): uses http://localhost:3000
  // - On iPhone / Mobile: uses cloudApiUrl
  static String get baseUrl {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
        return Uri.base.origin;
      }
      return 'http://localhost:3000';
    }
    return cloudApiUrl;
  }

  /// Uploads a file (banner image, profile picture) to the SQLite Node server
  /// Returns the public network URL of the uploaded image
  static Future<String?> uploadImage(String filePath) async {
    try {
      final uri = Uri.parse('$baseUrl/api/upload');
      final request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
      
      final streamedResponse = await request.send().timeout(const Duration(seconds: 15));
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['url'] as String?;
      }
    } catch (_) {}
    return null;
  }

  /// Fetches all festivals from the SQLite backend database
  static Future<List<Festival>> fetchFestivals() async {
    try {
      final uri = Uri.parse('$baseUrl/api/festivals');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list.map((json) => Festival.fromJson(json as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Syncs/Publishes a festival to the SQLite backend database
  static Future<bool> publishFestival(Festival festival) async {
    try {
      final uri = Uri.parse('$baseUrl/api/festivals');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(festival.toJson()),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// Updates an existing festival in the backend database
  static Future<bool> updateFestival(String festivalId, Map<String, dynamic> updateData) async {
    try {
      final uri = Uri.parse('$baseUrl/api/festivals/$festivalId');
      final response = await http.put(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateData),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Deletes a festival from the backend database
  static Future<bool> deleteFestival(String festivalId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/festivals/$festivalId');
      final response = await http.delete(uri).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Explicitly approves a pending festival in the backend database
  static Future<bool> approveFestival(String festivalId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/festivals/$festivalId/approve');
      final response = await http.post(uri).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Fetches registered organizers for admin review
  static Future<List<Map<String, dynamic>>> fetchOrganizers() async {
    try {
      final uri = Uri.parse('$baseUrl/api/organizers');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Approves or rejects an organizer account
  static Future<bool> approveOrganizer(String email, {required bool approved, String? statusNote}) async {
    try {
      final uri = Uri.parse('$baseUrl/api/organizers/$email/approve');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'approved': approved,
          'statusNote': statusNote,
        }),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Registers an organizer account to the backend database (`pending_organizer_accounts`)
  static Future<bool> registerOrganizer(Map<String, dynamic> organizerData) async {
    try {
      final uri = Uri.parse('$baseUrl/api/organizers/register');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(organizerData),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// Registers or updates a visitor account in `visitor_accounts` database
  static Future<bool> registerVisitor(Map<String, dynamic> visitorData) async {
    try {
      final uri = Uri.parse('$baseUrl/api/visitors/register');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(visitorData),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// Fetches registered visitors from `visitor_accounts` database
  static Future<List<Map<String, dynamic>>> fetchVisitors() async {
    try {
      final uri = Uri.parse('$baseUrl/api/visitors');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list.map((item) => Map<String, dynamic>.from(item as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Fetches active system announcements
  static Future<List<SystemAnnouncement>> fetchAnnouncements() async {
    try {
      final uri = Uri.parse('$baseUrl/api/announcements');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list.map((json) => SystemAnnouncement.fromJson(json as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Publishes a system announcement
  static Future<bool> publishAnnouncement(SystemAnnouncement announcement) async {
    try {
      final uri = Uri.parse('$baseUrl/api/announcements');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(announcement.toJson()),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  /// Deletes a system announcement
  static Future<bool> deleteAnnouncement(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/api/announcements/$id');
      final response = await http.delete(uri).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static const String _geminiApiKey = 'AQ.Ab8RN6JGR12hyTvithkstmS5ZbDQ5-f6urWGkWYBCM9L3kXlSA';

  static Future<String> _callDirectGemini(String message) async {
    const models = ['gemini-3.1-flash-lite', 'gemini-3.5-flash-lite', 'gemini-3.8-flash'];
    final prompt = '''
You are Festival Buddy's official AI assistant.
Help festivalgoers with festivals, navigation, sustainability, tickets, and event schedules in the Netherlands.
Active festivals:
- RockFest (18-19 May, Waalre, €35, Rock music, live acts: The Electric Hawks, Neon Thunder. Shuttles from Eindhoven Station, 10 free tap water refill stations).
- ArtFest (24-25 June, Delft, €25, illuminated galleries, visual arts, interactive sculptures. 5-min walk from Delft Centraal, free guarded bicycle parking).
- FoodFest (1-2-3 July, Amsterdam, €25, artisan street food, culinary beats, acoustic live sessions. Metro 52 North Gate connection, public transit discount).

Be friendly, concise, and helpful.
User: $message
''';

    for (final model in models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_geminiApiKey',
        );
        final res = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [{'text': prompt}]
              }
            ]
          }),
        ).timeout(const Duration(seconds: 12));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            return text.trim();
          }
        }
      } catch (_) {}
    }
    return '';
  }

  /// Sends a user question to the Festival Buddy AI Chatbot (Gemini)
  static Future<String> sendChatMessage(String message) async {
    // 1. Direct call to Google Gemini with your API key
    final directReply = await _callDirectGemini(message);
    if (directReply.isNotEmpty) {
      return directReply;
    }

    // 2. Fallback to Cloud Backend
    try {
      final uri = Uri.parse('$baseUrl/api/chat');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'message': message}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final reply = data['reply'] as String?;
        if (reply != null && reply.trim().isNotEmpty) {
          return reply.trim();
        }
      }
    } catch (_) {}

    // 3. Smart offline festival assistant fallback
    final lower = message.toLowerCase();
    if (lower.contains('water') || lower.contains('refill') || lower.contains('drink')) {
      return '💧 Free Water Refills: RockFest has 10 free chilled tap water refill points, and ArtFest & FoodFest offer unlimited free drinking water. You can bring your own reusable cup or get a smart token cup at the entrance!';
    }
    if (lower.contains('rock') || lower.contains('rockfest')) {
      return '🎸 RockFest is on 18-19 May in Waalre, Netherlands! Admission is €35. Headliners: The Electric Hawks & Neon Thunder. Shuttles run regularly from Eindhoven Centraal.';
    }
    if (lower.contains('art') || lower.contains('artfest')) {
      return '🎨 ArtFest is on 24-25 June in Delft, Netherlands! Admission is €25. Features illuminated galleries and interactive sculptures, 5 min from Delft Centraal with free guarded bike parking.';
    }
    if (lower.contains('food') || lower.contains('foodfest')) {
      return '🍔 FoodFest is on 1-2-3 July in Amsterdam! Admission is €25. Enjoy artisan food trucks and acoustic live sessions. Metro 52 connects right to the North Gate!';
    }
    if (lower.contains('cup') || lower.contains('reusable')) {
      return '♻️ All Festival Buddy events use 100% reusable cups! Return your cup at any recycling station across the grounds for a token refund.';
    }

    return 'Hey! I am Festival Buddy AI. Ask me about RockFest, ArtFest, or FoodFest, stages, lineups, tickets, or free water refill stations!';
  }
}
