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

  /// Sends a user question to the Festival Buddy AI endpoint.
  static Future<String> sendChatMessage(
    String message, {
    String userRole = 'guest',
    String? userName,
  }) async {
    // The backend owns Gemini credentials; Flutter only calls this endpoint.
    try {
      final uri = Uri.parse('$baseUrl/api/chat');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'message': message,
              'role': userRole,
              'userName': userName,
            }),
          )
          .timeout(const Duration(seconds: 12));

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
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/send-verification-code');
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
}
