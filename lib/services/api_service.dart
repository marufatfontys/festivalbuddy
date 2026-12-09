import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/festival_models.dart';

class AuthApiResult {
  const AuthApiResult({
    required this.ok,
    required this.statusCode,
    this.error,
    this.token,
    this.user,
  });

  final bool ok;
  final int statusCode;
  final String? error;
  final String? token;
  final Map<String, dynamic>? user;
}

class ApiService {
  /// Live Fontys EduCloud REST API URL (via Permanent Cloudflare Tunnel)
  static const String cloudApiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://festivalbuddy.live',
  );

  /// Active Bearer session token attached to protected API requests (e.g. Web Admin).
  static String? activeAuthToken;

  static Map<String, String> _headers({
    bool json = false,
    String? tokenOverride,
  }) {
    final tok = tokenOverride ?? activeAuthToken;
    return {
      if (json) 'Content-Type': 'application/json',
      if (tok != null && tok.isNotEmpty) 'Authorization': 'Bearer $tok',
    };
  }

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
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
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
        headers: _headers(json: true),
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
        headers: _headers(json: true),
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
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Explicitly approves a pending festival in the backend database
  static Future<bool> approveFestival(String festivalId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/festivals/$festivalId/approve');
      final response = await http
          .post(uri, headers: _headers())
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Fetches registered organizers for admin review
  static Future<List<Map<String, dynamic>>> fetchOrganizers() async {
    try {
      final uri = Uri.parse('$baseUrl/api/organizers');
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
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
      final uri = Uri.parse('$baseUrl/api/organizers/${Uri.encodeComponent(email)}/approve');
      final response = await http.post(
        uri,
        headers: _headers(json: true),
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
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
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
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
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
        headers: _headers(json: true),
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
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Fetches fresh, personalized speech-bubble lines for the walking AI Buddy.
  /// Returns an empty list when offline so callers can fall back to static lines.
  static Future<List<String>> fetchBuddyBubbles({
    String userRole = 'guest',
    String? userName,
    int count = 6,
    List<String> avoid = const [],
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/chat/bubbles'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'role': userRole,
              'userName': userName,
              'count': count,
              'avoid': avoid.length > 30 ? avoid.sublist(avoid.length - 30) : avoid,
            }),
          )
          .timeout(const Duration(seconds: 35));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = data['messages'];
        if (list is List) {
          return list
              .whereType<String>()
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  /// Sends a user question to the Festival Buddy AI endpoint.
  static Future<String> sendChatMessage(
    String message, {
    String userRole = 'guest',
    String? userName,
    double? userLat,
    double? userLng,
    List<Map<String, String>> conversationHistory = const [],
  }) async {
    // The backend owns Gemini credentials; Flutter only calls this endpoint.
    try {
      final uri = Uri.parse('$baseUrl/api/chat');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'message': message,
              'role': userRole,
              'userName': userName,
              if (userLat != null && userLng != null) 'userLat': userLat,
              if (userLat != null && userLng != null) 'userLng': userLng,
              'conversation_history': conversationHistory.length > 12
                  ? conversationHistory.sublist(conversationHistory.length - 12)
                  : conversationHistory,
            }),
          )
          .timeout(const Duration(seconds: 80));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final reply = data['reply'] as String?;
        if (reply != null && reply.trim().isNotEmpty) {
          return reply.trim();
        }
      }
    } catch (_) {}

    // Local fallback when the backend cannot be reached.
    final lower = message.toLowerCase();
    final isTurkish = lower.contains('ç') ||
        lower.contains('ğ') ||
        lower.contains('ı') ||
        lower.contains('ş') ||
        lower.contains('ü') ||
        lower.contains('ö') ||
        RegExp(r'\b(merhaba|selam|nasıl|hava|ücretsiz|bedava|bilet|konser|yağmur|kamp|ücret)\b')
            .hasMatch(lower);

    if (isTurkish) {
      if (lower.contains('ücretsiz') ||
          lower.contains('ucuz') ||
          lower.contains('para') ||
          lower.contains('bedava')) {
        return '✨ Ücretsiz festivaller: Hollanda\'da 5 Mayıs Bevrijdingsfestival, King\'s Day sokak sahneleri ve yazın Vondelpark Open Air gibi ücretsiz etkinlikler bulunuyor. Festival Buddy ayrıca ücretsiz su noktalarını, bisiklet park alanlarını ve ulaşım indirimlerini gösterir!';
      }
      if (lower.contains('hava') || lower.contains('yağmur') || lower.contains('sıcak')) {
        return '🌦️ Canlı hava durumu için sunucuya bağlanmam gerekiyor. Bağlantı kurulabilirse Festival Buddy sana bulunduğun konum veya seçtiğin festival için güncel hava tahminini verebilir.';
      }
      if (lower.contains('su') || lower.contains('içecek') || lower.contains('dolum')) {
        return '💧 RockFest\'te 10 ücretsiz içme suyu noktası var. ArtFest ve FoodFest de ücretsiz su imkanları sunar. Yanında yeniden kullanılabilir bir kupa götürebilirsin.';
      }
      if (lower.contains('çadır') || lower.contains('kamp')) {
        return '⛺ Kamp çadırı, kulak tıkacı, taşınabilir şarj cihazı ve sıcak katmanlar getir. Hollanda geceleri serin olabilir.';
      }
      if (lower.contains('rockfest')) {
        return '🎸 RockFest 18-19 Mayıs tarihlerinde Waalre\'de! Giriş €35. The Electric Hawks ve Neon Thunder sahnede olacak.';
      }
      if (lower.contains('artfest')) {
        return '🎨 ArtFest 24-25 Haziran tarihlerinde Delft\'te! Giriş €25. Işıklı galeriler ve interaktif eserler var.';
      }
      if (lower.contains('foodfest')) {
        return '🍔 FoodFest 1-2-3 Temmuz tarihlerinde Amsterdam\'da! Giriş €25. Dünya mutfağından yemek araçları ve akustik sahne var.';
      }
      return 'Merhaba! Festival Buddy yapay zekasına bağlanmak için internet bağlantısı gerekiyor. Bağlantını kontrol edip tekrar deneyebilirsin.';
    }

    if (userRole == 'organizer') {
      if (lower.contains('approval') || lower.contains('verify') || lower.contains('status')) {
        return '📋 Organizer Approval Status: Once you register with your KVK number and Dutch ID, your account is queued in the Web Admin Panel. Once approved, the "Create" tab unlocks so you can publish festivals, manage ticket tiers, and view gate analytics.';
      }
      if (lower.contains('sdg') || lower.contains('green') || lower.contains('sustainability')) {
        return '🌱 SDG Checklist for Organizers: To earn the verified Green Badge, your festival must provide: 1) Free chilled tap water refill points (SDG 6), 2) 100% reusable deposit cups (SDG 12), 3) Zero-emission transit shuttles or bike parking (SDG 11), and 4) A quiet sensory zone + 24/7 first aid (SDG 3).';
      }
      if (lower.contains('scan') || lower.contains('ticket') || lower.contains('gate') || lower.contains('check in')) {
        return '🎟️ Gate Ticket Scanner: Go to the "Ticket Check" tab in your organizer navigation. You can tap "Scan Ticket QR Code" to use your device camera or manually input attendee ticket IDs (e.g. TKT-GP-88412) to verify passes instantly in real time!';
      }
      return '🎪 As an Event Organizer on Festival Buddy, you can create new festivals under the "Create" tab, scan attendee passes at the gate, and promote your events to thousands of festivalgoers across the Netherlands! Let me know if you need help with lineup setup, permits, or sustainability guidelines.';
    }

    // 3. Smart offline festival assistant fallback for visitors & general queries
    if (lower.contains('more') || lower.contains('next') || lower.contains('future') || lower.contains('when')) {
      return '🎉 More events are dropping soon! Festival Buddy is currently verifying new summer electronic raves, indie acoustic sessions, and city street fests. Event organizers also submit live listings weekly via the Organizer Studio — check the Discover feed regularly!';
    }
    if (lower.contains('free') || lower.contains('cheap') || lower.contains('budget') || lower.contains('no money')) {
      return '✨ Looking for free festivals? The Netherlands hosts world-class free events like Bevrijdingsfestival (May 5 nationwide), King\'s Day street stages across Amsterdam & Eindhoven, and Vondelpark Open Air in the summer! On Festival Buddy, we also highlight free water refills, bike parking, and transit discounts!';
    }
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
    if (lower.contains('cup') || lower.contains('reusable') || lower.contains('eco')) {
      return '♻️ All Festival Buddy events use 100% reusable cups! Return your cup at any recycling station across the grounds for a token refund.';
    }
    if (lower.contains('camp') || lower.contains('tent') || lower.contains('sleep')) {
      return '⛺ Camping Guide: Remember a lightweight waterproof tent, earplugs, portable charger, and warm layers for Dutch nights. Quiet zones and 24/7 first aid stewards are located near all campsite grounds!';
    }
    if (lower.contains('organizer') || lower.contains('host') || lower.contains('add event')) {
      return '📋 Want to host an event? Tap the Profile tab, switch to "Organizer", complete your quick KVK verification, and publish your festival via the Organizer Studio for admin approval!';
    }

    return 'Hey! I am Festival Buddy AI. Ask me about upcoming events, free festivals, RockFest, ArtFest, FoodFest, camping tips, stage lineups, or eco perks!';
  }

  // ============================================================================
  // ARGON2ID AUTHENTICATION & SESSION API
  // ============================================================================

  static AuthApiResult _parseAuthResponse(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final ok = response.statusCode >= 200 && response.statusCode < 300;
        return AuthApiResult(
          ok: ok,
          statusCode: response.statusCode,
          error: decoded['error'] as String?,
          token: decoded['token'] as String?,
          user: decoded['user'] is Map
              ? Map<String, dynamic>.from(decoded['user'] as Map)
              : null,
        );
      }
    } catch (_) {}
    return AuthApiResult(
      ok: false,
      statusCode: response.statusCode,
      error: 'Unexpected server response (${response.statusCode}).',
    );
  }

  static Future<AuthApiResult> authRegisterVisitor({
    required String email,
    required String username,
    required String password,
    required String verificationCode,
    String? acceptedPrivacyVersion,
    String? acceptedTermsVersion,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/register');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'username': username.trim(),
              'password': password,
              'verificationCode': verificationCode.trim(),
              'acceptedPrivacyVersion': ?acceptedPrivacyVersion,
              'acceptedTermsVersion': ?acceptedTermsVersion,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authRegisterOrganizer({
    required String email,
    required String username,
    required String password,
    required String verificationCode,
    required Map<String, dynamic> organizerData,
    String? acceptedPrivacyVersion,
    String? acceptedTermsVersion,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/register-organizer');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'username': username.trim(),
              'password': password,
              'verificationCode': verificationCode.trim(),
              'acceptedPrivacyVersion': ?acceptedPrivacyVersion,
              'acceptedTermsVersion': ?acceptedTermsVersion,
              ...organizerData,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authLogin({
    required String email,
    required String password,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/login');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authAdminLogin({
    required String identifier,
    required String password,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/admin/login');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'identifier': identifier.trim(),
              'email': identifier.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authUpdateAdminProfile({
    required String name,
    required String phone,
    required String address,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/admin/profile');
      final response = await http
          .put(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'name': name.trim(),
              'phone': phone.trim(),
              'address': address.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authMe(String token) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/me');
      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 6));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not verify session.',
      );
    }
  }

  static Future<void> authLogout(String? token) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/logout');
      await http.post(
        uri,
        headers: {
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<bool?> authCheckEmail(String email) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/check-email');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email.trim()}),
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded['registered'] == true;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<AuthApiResult> authSendVerificationCode({
    required String email,
    bool? expectOrganizer,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/send-verification-code');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'expectOrganizer': ?expectOrganizer,
            }),
          )
          .timeout(const Duration(seconds: 15));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authVerifyEmailCode({
    required String email,
    required String code,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/verify-email-code');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'code': code.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authForgotPassword({
    required String email,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/forgot-password');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email.trim()}),
          )
          .timeout(const Duration(seconds: 15));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<AuthApiResult> authResetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/reset-password');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'code': code.trim(),
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));
      return _parseAuthResponse(response);
    } catch (_) {
      return const AuthApiResult(
        ok: false,
        statusCode: 0,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<
      ({
        bool ok,
        List<Map<String, dynamic>> emails,
        int unreadCount,
        bool inboundConfigured,
        String? error,
      })> fetchAdminEmails({
    String folder = 'all',
    String query = '',
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/admin/mail').replace(
        queryParameters: {
          'folder': folder,
          if (query.trim().isNotEmpty) 'q': query.trim(),
        },
      );
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded is Map<String, dynamic>) {
        final rawList = (decoded['emails'] as List<dynamic>? ?? []);
        final emails = rawList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        return (
          ok: true,
          emails: emails,
          unreadCount: (decoded['unreadCount'] as num?)?.toInt() ?? 0,
          inboundConfigured: decoded['inboundConfigured'] == true,
          error: null,
        );
      }
      final errMsg = decoded is Map<String, dynamic>
          ? (decoded['error'] as String?) ?? 'Could not load mailbox.'
          : 'Could not load mailbox.';
      return (
        ok: false,
        emails: <Map<String, dynamic>>[],
        unreadCount: 0,
        inboundConfigured: false,
        error: errMsg,
      );
    } catch (_) {
      return (
        ok: false,
        emails: <Map<String, dynamic>>[],
        unreadCount: 0,
        inboundConfigured: false,
        error: 'Could not reach server. Please check your connection.',
      );
    }
  }

  static Future<({bool ok, String? error, Map<String, dynamic>? email})>
      sendAdminEmail({
    required String fromMailbox,
    required String to,
    required String subject,
    required String body,
    String? inReplyTo,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/admin/mail/send');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'fromMailbox': fromMailbox.trim(),
              'to': to.trim(),
              'subject': subject.trim(),
              'body': body.trim(),
              if (inReplyTo != null && inReplyTo.trim().isNotEmpty)
                'inReplyTo': inReplyTo.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          decoded is Map<String, dynamic>) {
        final emailMap = decoded['email'] is Map
            ? Map<String, dynamic>.from(decoded['email'] as Map)
            : null;
        return (ok: true, error: null, email: emailMap);
      }
      final errMsg = decoded is Map<String, dynamic>
          ? (decoded['error'] as String?) ?? 'Could not send email.'
          : 'Could not send email.';
      return (ok: false, error: errMsg, email: null);
    } catch (_) {
      return (
        ok: false,
        error: 'Could not reach server. Please check your connection.',
        email: null,
      );
    }
  }

  static Future<bool> setAdminEmailRead(String id, {bool isRead = true}) async {
    try {
      final uri = Uri.parse('$baseUrl/api/admin/mail/$id/read');
      final response = await http
          .patch(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'isRead': isRead}),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteAdminEmail(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/api/admin/mail/$id');
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ---------------------- ACCOUNT-BOUND TICKETS & PROFILE ----------------------

  static Future<List<UserTicket>?> fetchTickets({
    bool allScope = false,
    bool organizerScope = false,
  }) async {
    try {
      final suffix = organizerScope
          ? '?scope=organizer'
          : (allScope ? '?scope=all' : '');
      final uri = Uri.parse('$baseUrl/api/tickets$suffix');
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list
            .map((e) => UserTicket.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  /// Real-time QR-only gate verification against SQLite permanent access token.
  static Future<({
    bool valid,
    String status,
    String message,
    UserTicket? ticket,
    DateTime? checkedInAt,
  })> verifyTicketQr(String qrPayload) async {
    try {
      final uri = Uri.parse('$baseUrl/api/tickets/verify');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'qrPayload': qrPayload}),
          )
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final ticketJson = data['ticket'] as Map<String, dynamic>?;
      final rawChecked = data['checkedInAt'] as String?;
      return (
        valid: data['valid'] == true,
        status: (data['status'] as String?) ?? 'invalid',
        message: (data['message'] as String?) ?? 'Could not verify ticket.',
        ticket: ticketJson != null ? UserTicket.fromJson(ticketJson) : null,
        checkedInAt: rawChecked != null ? DateTime.tryParse(rawChecked) : null,
      );
    } catch (_) {
      return (
        valid: false,
        status: 'network_error',
        message: 'Could not reach verification server. Check your internet connection.',
        ticket: null,
        checkedInAt: null,
      );
    }
  }

  static Future<UserTicket?> createTicket(UserTicket ticket) async {
    try {
      final uri = Uri.parse('$baseUrl/api/tickets');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode(ticket.toJson()),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return UserTicket.fromJson(data);
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> deleteTicket(String ticketId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/tickets/${Uri.encodeComponent(ticketId)}');
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> checkInTicket(String ticketId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/tickets/${Uri.encodeComponent(ticketId)}/checkin');
      final response = await http
          .post(uri, headers: _headers())
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> fetchVisitorProfile() async {
    try {
      final uri = Uri.parse('$baseUrl/api/visitors/profile');
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          return data;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<({bool ok, bool needsConsent, String? token, String? email, String? name, String? username, String? avatarBase64, String? moodIcon, String? moodLabel, String? error})>
      authGoogleLogin({
    String? idToken,
    String? accessToken,
    bool expectOrganizer = false,
    bool acceptedConsent = false,
    String? acceptedPrivacyVersion,
    String? acceptedTermsVersion,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/google');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
              if (accessToken != null && accessToken.isNotEmpty) 'accessToken': accessToken,
              'expectOrganizer': expectOrganizer,
              if (acceptedConsent) 'acceptedConsent': true,
              'acceptedPrivacyVersion': ?acceptedPrivacyVersion,
              'acceptedTermsVersion': ?acceptedTermsVersion,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        if (data['needsConsent'] == true) {
          return (
            ok: false,
            needsConsent: true,
            token: null,
            email: data['email'] as String?,
            name: data['name'] as String?,
            username: null,
            avatarBase64: null,
            moodIcon: null,
            moodLabel: null,
            error: null,
          );
        }
        final u = data['user'] as Map<String, dynamic>? ?? const {};
        return (
          ok: true,
          needsConsent: false,
          token: data['token'] as String?,
          email: u['email'] as String?,
          name: u['name'] as String?,
          username: u['username'] as String?,
          avatarBase64: u['avatarBase64'] as String?,
          moodIcon: u['moodIcon'] as String?,
          moodLabel: u['moodLabel'] as String?,
          error: null,
        );
      }
      final err = data is Map<String, dynamic> ? data['error'] as String? : null;
      return (
        ok: false,
        needsConsent: false,
        token: null,
        email: null,
        name: null,
        username: null,
        avatarBase64: null,
        moodIcon: null,
        moodLabel: null,
        error: err ?? 'Google sign-in failed.',
      );
    } catch (_) {
      return (
        ok: false,
        needsConsent: false,
        token: null,
        email: null,
        name: null,
        username: null,
        avatarBase64: null,
        moodIcon: null,
        moodLabel: null,
        error: 'Could not reach server for Google sign-in.',
      );
    }
  }

  static Future<bool> updateVisitorProfile({
    String? name,
    String? phone,
    String? address,
    bool includeAvatar = false,
    String? avatarBase64,
    String? moodIcon,
    String? moodLabel,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/visitors/profile');
      final payload = <String, dynamic>{
        'name': ?name,
        'phone': ?phone,
        'address': ?address,
        if (includeAvatar) 'avatarBase64': avatarBase64,
        'moodIcon': ?moodIcon,
        'moodLabel': ?moodLabel,
      };
      final response = await http
          .put(
            uri,
            headers: _headers(json: true),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ---------------------- SOCIAL, QR FRIENDS, CHAT & LIVE LOCATION ----------------------

  static Future<({bool ok, String? qrPayload, DateTime? expiresAt, String? error})>
      generateFriendQrToken() async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/qr-token');
      final response = await http
          .post(uri, headers: _headers(json: true))
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data is Map<String, dynamic>) {
        return (
          ok: true,
          qrPayload: data['qrPayload'] as String?,
          expiresAt: data['expiresAt'] != null
              ? DateTime.tryParse(data['expiresAt'] as String)
              : null,
          error: null,
        );
      }
      final err = data is Map<String, dynamic> ? data['error'] as String? : null;
      return (ok: false, qrPayload: null, expiresAt: null, error: err ?? 'Could not generate QR code.');
    } catch (_) {
      return (ok: false, qrPayload: null, expiresAt: null, error: 'Could not reach server.');
    }
  }

  static Future<({bool ok, BuddyFriend? friend, String? error})>
      connectFriendByQr(String qrPayload) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/friends/connect-qr');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'qrPayload': qrPayload.trim()}),
          )
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data is Map<String, dynamic> &&
          data['friend'] is Map<String, dynamic>) {
        return (
          ok: true,
          friend: BuddyFriend.fromJson(data['friend'] as Map<String, dynamic>),
          error: null,
        );
      }
      final err = data is Map<String, dynamic> ? data['error'] as String? : null;
      return (ok: false, friend: null, error: err ?? 'Could not connect with this QR code.');
    } catch (_) {
      return (ok: false, friend: null, error: 'Could not reach server.');
    }
  }

  static Future<List<BuddyFriend>?> fetchFriends() async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/friends');
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list
            .map((e) => BuddyFriend.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> removeFriend(String friendEmail) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/friends/${Uri.encodeComponent(friendEmail)}');
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<FriendGroup>?> fetchChatGroups({
    Map<String, List<ChatMessage>> existingMessagesByGroup = const {},
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/groups');
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list.map((e) {
          final map = e as Map<String, dynamic>;
          final id = map['id'] as String;
          return FriendGroup.fromJson(
            map,
            existingMessages: existingMessagesByGroup[id] ?? const [],
          );
        }).toList();
      }
    } catch (_) {}
    return null;
  }

  static Future<FriendGroup?> openDirectChat(String friendEmail) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/groups');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'isDirect': true, 'friendEmail': friendEmail}),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return FriendGroup.fromJson(data);
      }
    } catch (_) {}
    return null;
  }

  static Future<FriendGroup?> createChatGroup({
    required String name,
    required List<String> memberEmails,
    bool allowMembersToAdd = true,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/groups');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'name': name,
              'memberEmails': memberEmails,
              'allowMembersToAdd': allowMembersToAdd,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return FriendGroup.fromJson(data);
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> updateChatGroupSettings({
    required String groupId,
    required bool allowMembersToAdd,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/settings',
      );
      final response = await http
          .patch(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'allowMembersToAdd': allowMembersToAdd}),
          )
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<String>?> addChatGroupMembers({
    required String groupId,
    required List<String> memberEmails,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/members',
      );
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'memberEmails': memberEmails}),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['memberIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList();
      }
    } catch (_) {}
    return null;
  }

  static Future<List<String>?> removeChatGroupMember({
    required String groupId,
    required String memberEmail,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/members/${Uri.encodeComponent(memberEmail)}',
      );
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['memberIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList();
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> markGroupRead(String groupId) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/read',
      );
      final response = await http
          .post(uri, headers: _headers())
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> leaveChatGroup(String groupId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/leave');
      final response = await http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<ChatMessage>?> fetchGroupMessages(String groupId) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/messages');
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body) as List<dynamic>;
        return list
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  static Future<ChatMessage?> sendSocialMessage(
    String groupId, {
    required String text,
    String? sharedLocationLabel,
    double? latitude,
    double? longitude,
    bool isLiveLocation = false,
    int? durationMinutes,
    String? liveDurationLabel,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/messages');
      final response = await http
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'text': text,
              'sharedLocationLabel': ?sharedLocationLabel,
              'latitude': ?latitude,
              'longitude': ?longitude,
              if (isLiveLocation) 'isLiveLocation': true,
              'durationMinutes': ?durationMinutes,
              'liveDurationLabel': ?liveDurationLabel,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return ChatMessage.fromJson(data);
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> updateMessageLiveLocation({
    required String groupId,
    required String messageId,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/messages/${Uri.encodeComponent(messageId)}/location',
      );
      final response = await http
          .put(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({'latitude': latitude, 'longitude': longitude}),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> stopMessageLiveLocation({
    required String groupId,
    required String messageId,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/social/groups/${Uri.encodeComponent(groupId)}/messages/${Uri.encodeComponent(messageId)}/stop-live',
      );
      final response = await http
          .post(uri, headers: _headers())
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<({bool ok, DateTime? expiresAt})> updateLiveLocation({
    required bool isSharing,
    double? latitude,
    double? longitude,
    int? durationMinutes,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/social/location');
      final response = await http
          .put(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'isSharing': isSharing,
              'latitude': ?latitude,
              'longitude': ?longitude,
              'durationMinutes': durationMinutes,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (
          ok: true,
          expiresAt: data['expiresAt'] != null
              ? DateTime.tryParse(data['expiresAt'] as String)
              : null,
        );
      }
    } catch (_) {}
    return (ok: false, expiresAt: null);
  }
}
