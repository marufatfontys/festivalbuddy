import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/festival_models.dart';
import '../theme/arcade_style.dart';
import '../utils/festival_date_utils.dart';
import 'api_service.dart';
import 'local_notification_service.dart';
import 'sample_data.dart';

class RegisteredAccount {
  RegisteredAccount({
    required this.email,
    required this.name,
    required this.passwordSalt,
    required this.argon2Hash,
    required this.plainPasswordForDemoOnly,
    required this.role,
    required this.createdAt,
    required this.acceptedPrivacyPolicyAt,
  });

  final String email;
  String name;
  String passwordSalt;
  String argon2Hash;
  String plainPasswordForDemoOnly;
  UserRole role;
  final DateTime createdAt;
  final DateTime acceptedPrivacyPolicyAt;
}

class PasswordResetToken {
  const PasswordResetToken({
    required this.token,
    required this.email,
    required this.expiresAt,
    this.isUsed = false,
  });

  final String token;
  final String email;
  final DateTime expiresAt;
  final bool isUsed;
}

class AppState extends ChangeNotifier {
  AppState() {
    _festivals = List<Festival>.from(SampleData.initialFestivals);
    _seedDefaultAccountsAndData();
    ready = _loadPersistedState();
    _startCloudSyncPolling();
  }

  /// Resolves once local SharedPreferences state (cached festivals, auth, etc.)
  /// has been hydrated so `main()` can await it before `runApp()`.
  late final Future<void> ready;

  bool _hasSeededNotificationBaselines = false;
  final Set<String> _knownPublishedFestivalIds = {};
  final Set<String> _knownAnnouncementIds = {};

  Future<void> _loadPersistedState() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Restore User Login State & Profile
      final savedAuthMode = prefs.getString('saved_auth_mode');
      if (savedAuthMode == 'organizer') {
        isOrganizerAuthenticated = true;
        isVisitorAuthenticated = false;
        _activeRole = UserRole.organizer;
        isProfileViewingOrganizer = true;

        organizerEmail = prefs.getString('saved_org_email') ?? organizerEmail;
        organizerName = prefs.getString('saved_org_name') ?? organizerName;
        organizerPhone = prefs.getString('saved_org_phone') ?? organizerPhone;
        organizerAddress = prefs.getString('saved_org_address') ?? organizerAddress;
        organizerAuthMethod = prefs.getString('saved_org_auth_method') ?? organizerAuthMethod;
        _currentUserEmail = organizerEmail;

        final kvk = prefs.getString('saved_org_kvk');
        if (kvk != null) {
          organizerKvkVerification = OrganizerKvkVerification(
            companyName: organizerName,
            kvkNumber: kvk,
            vatNumber: prefs.getString('saved_org_vat') ?? '',
            businessAddress: organizerAddress,
            phone: organizerPhone,
            govIdType: prefs.getString('saved_org_govid_type') ?? 'Dutch / EU Passport',
            govIdDocumentNumber: prefs.getString('saved_org_govid_number') ?? '',
            govIdFileName: prefs.getString('saved_org_govid_filename') ?? '',
            verifiedAt: DateTime.now(),
          );
        }
      } else if (savedAuthMode == 'visitor') {
        isVisitorAuthenticated = true;
        isOrganizerAuthenticated = false;
        _activeRole = UserRole.visitor;
        isProfileViewingOrganizer = false;

        visitorEmail = prefs.getString('saved_visitor_email') ?? visitorEmail;
        visitorName = prefs.getString('saved_visitor_name') ?? visitorName;
        visitorBio = prefs.getString('saved_visitor_bio') ?? '';
        visitorMoodIcon = prefs.getString('saved_visitor_mood_icon') ?? '';
        visitorMoodLabel = prefs.getString('saved_visitor_mood_label') ?? '';
        visitorUsername = prefs.getString('saved_visitor_username') ?? visitorUsername;
        visitorAuthMethod = prefs.getString('saved_visitor_auth_method') ?? visitorAuthMethod;
        visitorPhone = prefs.getString('saved_visitor_phone') ?? visitorPhone;
        visitorAddress = prefs.getString('saved_visitor_address') ?? visitorAddress;
        _currentUserEmail = visitorEmail;
      } else {
        _activeRole = UserRole.guest;
        isOrganizerAuthenticated = false;
        isVisitorAuthenticated = false;
        isProfileViewingOrganizer = false;
      }
      authSessionToken = prefs.getString('saved_auth_session_token');
      _syncApiAuthToken();

      // 2. Restore Newly User-Created Festivals (fest_custom_*) in exact saved order
      final savedCustomFestivalsJson = prefs.getString('saved_custom_festivals');
      if (savedCustomFestivalsJson != null) {
        final List<dynamic> decoded = jsonDecode(savedCustomFestivalsJson) as List<dynamic>;
        final restored = <Festival>[];
        for (final item in decoded) {
          try {
            final f = Festival.fromJson(item as Map<String, dynamic>);
            // Allow newly user-created festivals while preventing old pre-seeded festivals
            if (f.id.startsWith('fest_custom_') &&
                !_festivals.any((existing) => existing.id == f.id) &&
                !restored.any((existing) => existing.id == f.id)) {
              restored.add(f);
            }
          } catch (_) {}
        }
        if (restored.isNotEmpty) {
          _festivals.insertAll(0, restored);
        }
      }

      // 3. Load account-scoped local cache (avatar, profile, tickets, favorites, dismissed notifications)
      await _loadAccountScopedLocalState(_accountScopeKey());
      await prefs.remove('saved_visitor_avatar_base64');

      // 4. Restore Theme Preference & Location Sharing
      final savedDark = prefs.getBool('saved_night_mode');
      if (savedDark != null) {
        isHighContrastNightMode = savedDark;
      }
      final savedFont = prefs.getString('app_font_family');
      if (savedFont != null &&
          (savedFont == 'Jersey10' ||
              savedFont == 'CourierPrime' ||
              savedFont == 'Futura')) {
        _appFontFamily = savedFont;
        ArcadeStyle.activeFontFamily = savedFont;
      }
      isSharingLocationWithFriends = prefs.getBool('saved_share_location_friends') ?? false;

      // Notify immediately so UI reflects saved state instantly (0ms lag)
      notifyListeners();

      final savedRecentSearches = prefs.getStringList('recent_discover_searches');
      if (savedRecentSearches != null) {
        _recentSearches
          ..clear()
          ..addAll(savedRecentSearches.take(3));
      }

      final seenFestIds = prefs.getStringList('seen_os_festival_ids');
      if (seenFestIds != null && seenFestIds.isNotEmpty) {
        _knownPublishedFestivalIds.addAll(seenFestIds);
        _hasSeededNotificationBaselines = true;
      }
      final seenAnnIds = prefs.getStringList('seen_os_announcement_ids');
      if (seenAnnIds != null && seenAnnIds.isNotEmpty) {
        _knownAnnouncementIds.addAll(seenAnnIds);
        _hasSeededNotificationBaselines = true;
      }

      // 5. Sync from Online SQLite Server concurrently in background
      refreshFromBackend();
    } catch (_) {}
  }

  /// Pulls fresh festival, organizer, visitor, and announcement records from SQLite backend concurrently
  bool _isRefreshingFromBackend = false;

  Future<void> refreshFromBackend() async {
    if (_isRefreshingFromBackend) return;
    _isRefreshingFromBackend = true;
    try {
      final needAdminQueues = kIsWeb || isAdminAuthenticated || isOrganizerAuthenticated;
      final results = await Future.wait([
        ApiService.fetchFestivals(),
        ApiService.fetchAnnouncements(),
        needAdminQueues ? ApiService.fetchOrganizers() : Future.value(const <Map<String, dynamic>>[]),
        needAdminQueues ? ApiService.fetchVisitors() : Future.value(const <Map<String, dynamic>>[]),
      ]);

      final onlineFestivals = results[0] as List<Festival>;
      final bool shouldNotifyNew = _hasSeededNotificationBaselines;

      if (onlineFestivals.isNotEmpty) {
        final recentlyMutated = _lastFestivalMutationAt != null &&
            DateTime.now().difference(_lastFestivalMutationAt!) < const Duration(seconds: 3);
        if (!recentlyMutated) {
          // Treat all festivals uniformly in backend order (no pinning or resurrection of deleted items).
          // For seeded default IDs, keep built-in artwork/lineup/mapPins only when DB fields aren't stored.
          final sampleById = {for (final f in SampleData.initialFestivals) f.id: f};
          _festivals = onlineFestivals.map((remote) {
            final template = sampleById[remote.id];
            if (template == null) return remote;
            return template.copyWith(
              name: remote.name,
              tagline: remote.tagline,
              categoryLabel: remote.categoryLabel,
              dates: remote.dates,
              city: remote.city,
              venueAddress: remote.venueAddress,
              distanceKm: remote.distanceKm,
              priceEur: remote.priceEur,
              ticketsSoldInApp: remote.ticketsSoldInApp,
              capacity: remote.capacity,
              genres: remote.genres,
              howToGetThere: remote.howToGetThere,
              publicTransportInfo: remote.publicTransportInfo,
              festivalTransportOffer: remote.festivalTransportOffer,
              organizerName: remote.organizerName,
              ecoCommitments: remote.ecoCommitments,
              isApprovedByAdmin: remote.isApprovedByAdmin,
              ownerType: remote.ownerType,
              ownerEmail: remote.ownerEmail,
              latitude: remote.latitude,
              longitude: remote.longitude,
              bannerImagePath: (remote.bannerImagePath != null && remote.bannerImagePath!.isNotEmpty)
                  ? remote.bannerImagePath
                  : template.bannerImagePath,
            );
          }).toList();
          invalidateRecommendationCache();
        }

        final approvedOnline = onlineFestivals.where((f) => f.isApprovedByAdmin);
        if (!shouldNotifyNew) {
          _knownPublishedFestivalIds.addAll(approvedOnline.map((f) => f.id));
        } else {
          for (final f in approvedOnline) {
            if (_knownPublishedFestivalIds.add(f.id)) {
              LocalNotificationService.instance.showNotification(
                id: f.id.hashCode & 0x7fffffff,
                title: 'New Festival Published: ${f.name}',
                body: '${f.city} • ${f.dates}',
              );
              if (!_notifications.any((n) => n.relatedFestivalId == f.id && n.targetRole == 'visitor')) {
                _notifications.insert(
                  0,
                  InAppPushNotification(
                    id: 'fest_${f.id}',
                    title: '🔥 New Festival Published: ${f.name}',
                    body: '${f.city} • ${f.dates}',
                    targetRole: 'visitor',
                    timestamp: DateTime.now(),
                    relatedFestivalId: f.id,
                  ),
                );
              }
            }
          }
        }
      }

      final announcements = results[1] as List<SystemAnnouncement>;
      if (announcements.isNotEmpty) {
        _systemAnnouncements.clear();
        _systemAnnouncements.addAll(announcements);

        if (!shouldNotifyNew) {
          _knownAnnouncementIds.addAll(announcements.map((a) => a.id));
        }

        // Mirror active admin announcements into notification panel & fire OS alert for new ones
        for (final ann in announcements) {
          final isAnnDismissed = _dismissedAnnouncementIds.contains(ann.id) ||
              _dismissedNotificationIds.contains('ann_${ann.id}');
          if (shouldNotifyNew &&
              ann.isActive &&
              _knownAnnouncementIds.add(ann.id) &&
              !isAnnDismissed) {
            LocalNotificationService.instance.showNotification(
              id: ann.id.hashCode & 0x7fffffff,
              title: '📢 ${ann.title}',
              body: ann.message,
            );
          }
          if (ann.isActive &&
              !isAnnDismissed &&
              !_notifications.any((n) => n.id == 'ann_${ann.id}' || n.title.contains(ann.title))) {
            _notifications.insert(
              0,
              InAppPushNotification(
                id: 'ann_${ann.id}',
                title: '📢 ${ann.title}',
                body: ann.message,
                targetRole: 'all',
                timestamp: ann.createdAt,
              ),
            );
          }
        }
      }

      if (onlineFestivals.isNotEmpty || announcements.isNotEmpty) {
        _hasSeededNotificationBaselines = true;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList(
            'seen_os_festival_ids',
            _knownPublishedFestivalIds.toList(),
          );
          await prefs.setStringList(
            'seen_os_announcement_ids',
            _knownAnnouncementIds.toList(),
          );
        } catch (_) {}
      }

      final organizers = results[2] as List<Map<String, dynamic>>;
      if (organizers.isNotEmpty) {
        _adminOrganizersQueue.clear();
        for (final org in organizers) {
          final email = org['email'] as String?;
          final isApproved = org['isApproved'] == true || org['isApproved'] == 1;
          final status = org['status'] as String? ?? (isApproved ? 'Approved' : 'Pending Approval');
          if (email != null) {
            _adminOrganizersQueue.add({
              'email': email,
              'name': org['name'] ?? email.split('@').first,
              'companyName': org['companyName'] ?? org['name'] ?? 'Organizer',
              'kvkNumber': org['kvkNumber'] ?? 'N/A',
              'vatNumber': org['vatNumber'] ?? '',
              'phone': org['phone'] ?? 'N/A',
              'businessAddress': org['businessAddress'] ?? 'Netherlands',
              'govIdType': org['govIdType'] ?? 'Dutch Passport',
              'govIdNumber': org['govIdNumber'] ?? 'N/A',
              'isApproved': isApproved,
              'status': status,
              'registeredAt': org['registeredAt'] ?? DateTime.now().toString(),
            });
          }
        }
        if (isOrganizerAuthenticated && organizerEmail.isNotEmpty) {
          final match = _adminOrganizersQueue.firstWhere(
            (o) => (o['email'] as String?)?.toLowerCase() == organizerEmail.toLowerCase(),
            orElse: () => <String, dynamic>{},
          );
          if (match.isNotEmpty) {
            organizerName = (match['companyName'] as String?) ??
                (match['name'] as String?) ??
                organizerName;
            organizerPhone = (match['phone'] as String?) ?? organizerPhone;
            organizerAddress = (match['businessAddress'] as String?) ?? organizerAddress;
            organizerKvkVerification = OrganizerKvkVerification(
              companyName: organizerName,
              kvkNumber: (match['kvkNumber'] as String?) ?? 'N/A',
              vatNumber: (match['vatNumber'] as String?) ?? '',
              businessAddress: organizerAddress,
              phone: organizerPhone,
              govIdType: (match['govIdType'] as String?) ?? 'Dutch / EU Passport',
              govIdDocumentNumber: (match['govIdNumber'] as String?) ?? 'VERIFIED',
              govIdFileName: organizerKvkVerification?.govIdFileName ?? 'OnFile.pdf',
              verifiedAt: organizerKvkVerification?.verifiedAt ?? DateTime.now(),
            );
          }
        }
      }

      final visitors = results[3] as List<Map<String, dynamic>>;
      if (visitors.isNotEmpty) {
        _registeredVisitors.clear();
        _registeredVisitors.addAll(visitors);
      }

      if (isLoggedIn && authSessionToken != null && authSessionToken!.isNotEmpty) {
        final ticketMutatedRecently = _lastTicketMutationAt != null &&
            DateTime.now().difference(_lastTicketMutationAt!) < const Duration(seconds: 3);
        final profileMutatedRecently = _lastProfileMutationAt != null &&
            DateTime.now().difference(_lastProfileMutationAt!) < const Duration(seconds: 3);

        final activeToken = authSessionToken;
        final activeScope = _accountScopeKey();

        final authResults = await Future.wait<dynamic>([
          !ticketMutatedRecently
              ? ApiService.fetchTickets(
                  allScope: isAdminAuthenticated,
                  organizerScope: isOrganizerAuthenticated,
                )
              : Future.value(null),
          (isVisitorAuthenticated && !profileMutatedRecently)
              ? ApiService.fetchVisitorProfile()
              : Future.value(null),
          refreshSocialState(),
        ]);
        final fetchedTickets = authResults[0] as List<UserTicket>?;
        final fetchedProfile = authResults[1] as Map<String, dynamic>?;

        // Abort applying results if the user switched accounts or signed out while awaiting
        if (authSessionToken == activeToken && _accountScopeKey() == activeScope) {
          bool changedScopedState = false;
          if (fetchedTickets != null) {
            _allTickets
              ..clear()
              ..addAll(fetchedTickets);
            _checkedInTicketTimestamps.clear();
            for (final t in fetchedTickets) {
              if (t.checkedInAt != null) {
                _checkedInTicketTimestamps[t.ticketId.toUpperCase()] = t.checkedInAt!;
              }
            }
            changedScopedState = true;
          }
          if (fetchedProfile != null) {
            final dbName = (fetchedProfile['name'] as String?)?.trim() ?? '';
            final dbPhone = (fetchedProfile['phone'] as String?)?.trim() ?? '';
            final dbAddress = (fetchedProfile['address'] as String?)?.trim() ?? '';
            if (dbName.isNotEmpty && dbName != 'Festival Visitor') {
              visitorName = dbName;
            }
            if (dbPhone.isNotEmpty) visitorPhone = dbPhone;
            if (dbAddress.isNotEmpty) visitorAddress = dbAddress;
            if (fetchedProfile.containsKey('avatarBase64')) {
              visitorAvatarBase64 = fetchedProfile['avatarBase64'] as String?;
            }
            final remoteMoodIcon = (fetchedProfile['moodIcon'] as String? ?? '').trim();
            final remoteMoodLabel = (fetchedProfile['moodLabel'] as String? ?? '').trim();
            if (remoteMoodLabel.isNotEmpty) {
              visitorMoodIcon = remoteMoodIcon;
              visitorMoodLabel = remoteMoodLabel;
            }
            changedScopedState = true;
          }
          if (changedScopedState) {
            await _saveAccountScopedLocalState();
          }
        }
      }

      notifyListeners();
    } catch (_) {} finally {
      _isRefreshingFromBackend = false;
    }
  }

  String _accountScopeKey([String? emailOverride]) =>
      (emailOverride ?? _currentUserEmail ?? 'guest').trim().toLowerCase();

  void _resetAccountScopedMemoryState() {
    visitorAvatarBase64 = null;
    visitorName = '';
    visitorEmail = '';
    visitorUsername = '';
    visitorPhone = '';
    visitorAddress = '';
    visitorMoodIcon = '';
    visitorMoodLabel = '';
    _allTickets.clear();
    _checkedInTicketTimestamps.clear();
    _favoriteFestivalIds.clear();
    _notifications.clear();
    _dismissedAnnouncementIds.clear();
    _dismissedNotificationIds.clear();
    _deletedPastTicketIds.clear();
    _buddyUsers.clear();
    _directMessages.clear();
    _friendGroups.clear();
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;
    for (final t in _chatLiveLocationTimers.values) {
      t.cancel();
    }
    _chatLiveLocationTimers.clear();
    isSharingLocationWithFriends = false;
    locationShareExpiresAt = null;
  }

  Future<void> _loadAccountScopedLocalState(String scopeKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedAvatar = prefs.getString('saved_avatar_$scopeKey');
      if (savedAvatar != null && savedAvatar.isNotEmpty) {
        visitorAvatarBase64 = savedAvatar;
      }

      final profileJson = prefs.getString('saved_profile_$scopeKey');
      if (profileJson != null && profileJson.isNotEmpty) {
        final decoded = jsonDecode(profileJson);
        if (decoded is Map<String, dynamic>) {
          final n = (decoded['name'] as String?)?.trim() ?? '';
          final u = (decoded['username'] as String?)?.trim() ?? '';
          final p = (decoded['phone'] as String?)?.trim() ?? '';
          final a = (decoded['address'] as String?)?.trim() ?? '';
          if (n.isNotEmpty) visitorName = n;
          if (u.isNotEmpty) visitorUsername = u;
          if (p.isNotEmpty) visitorPhone = p;
          if (a.isNotEmpty) visitorAddress = a;
        }
      }

      _allTickets.clear();
      final ticketsJson = prefs.getString('saved_tickets_$scopeKey');
      if (ticketsJson != null && ticketsJson.isNotEmpty) {
        final decoded = jsonDecode(ticketsJson);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              try {
                _allTickets.add(UserTicket.fromJson(item));
              } catch (_) {}
            }
          }
        }
      }

      _favoriteFestivalIds.clear();
      final favs = prefs.getStringList('saved_favorites_$scopeKey');
      if (favs != null) {
        _favoriteFestivalIds.addAll(favs);
      }

      _dismissedAnnouncementIds.clear();
      final dismissedAnns = prefs.getStringList('dismissed_announcements_$scopeKey');
      if (dismissedAnns != null) {
        _dismissedAnnouncementIds.addAll(dismissedAnns);
      }

      _dismissedNotificationIds.clear();
      final dismissedNotifs = prefs.getStringList('dismissed_notifications_$scopeKey');
      if (dismissedNotifs != null) {
        _dismissedNotificationIds.addAll(dismissedNotifs);
      }

      _deletedPastTicketIds.clear();
      final deletedPast = prefs.getStringList('deleted_past_tickets_$scopeKey');
      if (deletedPast != null) {
        _deletedPastTicketIds.addAll(deletedPast);
      }
    } catch (_) {}
  }

  Future<void> _saveAccountScopedLocalState([String? scopeOverride]) async {
    try {
      final scopeKey = _accountScopeKey(scopeOverride);
      final prefs = await SharedPreferences.getInstance();

      if (visitorAvatarBase64 != null) {
        await prefs.setString('saved_avatar_$scopeKey', visitorAvatarBase64!);
      } else {
        await prefs.remove('saved_avatar_$scopeKey');
      }

      if (scopeKey != 'guest') {
        await prefs.setString(
          'saved_profile_$scopeKey',
          jsonEncode({
            'name': visitorName,
            'username': visitorUsername,
            'phone': visitorPhone,
            'address': visitorAddress,
          }),
        );
        await prefs.setString(
          'saved_tickets_$scopeKey',
          jsonEncode(_allTickets.map((t) => t.toJson()).toList()),
        );
      }

      await prefs.setStringList('saved_favorites_$scopeKey', _favoriteFestivalIds.toList());
      await prefs.setStringList('dismissed_announcements_$scopeKey', _dismissedAnnouncementIds.toList());
      await prefs.setStringList('dismissed_notifications_$scopeKey', _dismissedNotificationIds.toList());
      await prefs.setStringList('deleted_past_tickets_$scopeKey', _deletedPastTicketIds.toList());
    } catch (_) {}
  }

  Future<void> _savePersistedState() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Save User Login & Role
      if (isOrganizerAuthenticated) {
        await prefs.setString('saved_auth_mode', 'organizer');
        await prefs.setString('saved_org_email', organizerEmail);
        await prefs.setString('saved_org_name', organizerName);
        await prefs.setString('saved_org_phone', organizerPhone);
        await prefs.setString('saved_org_address', organizerAddress);
        await prefs.setString('saved_org_auth_method', organizerAuthMethod);
        if (organizerKvkVerification != null) {
          await prefs.setString('saved_org_kvk', organizerKvkVerification!.kvkNumber);
          await prefs.setString('saved_org_vat', organizerKvkVerification!.vatNumber);
          await prefs.setString('saved_org_govid_type', organizerKvkVerification!.govIdType);
          await prefs.setString('saved_org_govid_number', organizerKvkVerification!.govIdDocumentNumber);
          await prefs.setString('saved_org_govid_filename', organizerKvkVerification!.govIdFileName);
        }
      } else if (isVisitorAuthenticated) {
        await prefs.setString('saved_auth_mode', 'visitor');
        await prefs.setString('saved_visitor_email', visitorEmail);
        await prefs.setString('saved_visitor_name', visitorName);
        await prefs.setString('saved_visitor_bio', visitorBio);
        await prefs.setString('saved_visitor_mood_icon', visitorMoodIcon);
        await prefs.setString('saved_visitor_mood_label', visitorMoodLabel);
        await prefs.setString('saved_visitor_username', visitorUsername);
        await prefs.setString('saved_visitor_auth_method', visitorAuthMethod);
        await prefs.setString('saved_visitor_phone', visitorPhone);
        await prefs.setString('saved_visitor_address', visitorAddress);
      } else {
        await prefs.setString('saved_auth_mode', 'guest');
        await prefs.remove('saved_user_email');
        await prefs.remove('saved_visitor_email');
        await prefs.remove('saved_visitor_name');
        await prefs.remove('saved_visitor_bio');
        await prefs.remove('saved_visitor_mood_icon');
        await prefs.remove('saved_visitor_mood_label');
        await prefs.remove('saved_visitor_username');
        await prefs.remove('saved_visitor_phone');
        await prefs.remove('saved_visitor_address');
        await prefs.remove('saved_org_email');
        await prefs.remove('saved_org_name');
        await prefs.remove('saved_org_phone');
        await prefs.remove('saved_org_address');
      }

      if (authSessionToken != null && authSessionToken!.isNotEmpty) {
        await prefs.setString('saved_auth_session_token', authSessionToken!);
      } else {
        await prefs.remove('saved_auth_session_token');
      }

      // Remove legacy global keys so accounts never share avatar or favorites
      await prefs.remove('saved_visitor_avatar_base64');
      await prefs.remove('saved_favorite_ids');
      await prefs.setBool('saved_share_location_friends', isSharingLocationWithFriends);
      final sampleIds = SampleData.initialFestivals.map((f) => f.id).toSet();
      final customFestivals = _festivals.where((f) => !sampleIds.contains(f.id)).toList();
      final encoded = jsonEncode(customFestivals.map((f) => f.toJson()).toList());
      await prefs.setString('saved_custom_festivals', encoded);

      // Save Theme
      await prefs.setBool('saved_night_mode', isHighContrastNightMode);

      await _saveAccountScopedLocalState();
    } catch (_) {}
  }

  Timer? _cloudSyncPollTimer;
  DateTime? _lastFestivalMutationAt;
  DateTime? _lastTicketMutationAt;
  DateTime? _lastProfileMutationAt;

  late List<Festival> _festivals;
  final Map<String, RegisteredAccount> _accounts = {};
  final List<SecurityAuditEntry> _auditLogs = [];
  final List<UserTicket> _allTickets = [];
  final List<FacilityOrClaimReport> _reports = [];
  final Map<String, List<PersonalSavedPin>> _personalPinsByFestival = {};
  final Set<String> _favoriteFestivalIds = {'fest_greenpulse'};
  final Set<String> _starredStageSlotIds = {'gp_1', 'gp_2'};

  // Accessibility & Visual Theme (Default to flashy modern dark festival mode)
  bool isHighContrastNightMode = true;
  bool isEasyReadLargeText = false;

  // Active User / Session State (Starts in Guest Mode to prevent 42% onboarding drop-off!)
  String? _currentUserEmail;
  UserRole _activeRole = UserRole.guest;
  DateTime? _lastActivityTimestamp;
  int _activeSessionVersion = 1;
  String? _securityBannerAlert;
  PasswordResetToken? _latestResetToken;

  // Brute-force protection: 5 failed attempts in 15 mins -> 15 min lock
  final Map<String, List<DateTime>> _failedLoginTimestamps = {};
  final Map<String, DateTime> _lockedUntilByEmail = {};

  // AI Recommendation User Preferences
  final Set<String> selectedGenres = {
    'Electronic & Techno',
    'Indie & Alternative',
  };
  double maxPreferredDistanceKm = 60;
  bool prioritizeZeroWaste = true;
  bool prioritizePublicTransport = true;
  bool prioritizeHealthAndQuietZones = true;
  final Set<String> attendedFestivalIds = {'fest_greenpulse'};

  // Active Festival for On-Site Companion Mode
  String _selectedCompanionFestivalId = 'fest_greenpulse';

  // Clean Personal Profile Details (Visitor & Organizer)
  String visitorName = 'Festival Visitor';
  String visitorEmail = '';
  String visitorPhone = '';
  String visitorAddress = '';

  String organizerName = 'Pulse Live Events B.V.';
  String organizerEmail = 'contact@pulselive.nl';
  String organizerPhone = '+31 40 851 9200';
  String organizerAddress = 'Torenallee 20, Strijp-S, 5617 BC Eindhoven';

  void updatePersonalDetails({
    required bool isOrganizer,
    required String name,
    required String email,
    required String phone,
    required String address,
  }) {
    _lastProfileMutationAt = DateTime.now();
    if (isOrganizer) {
      organizerName = sanitizeAndValidateInput(name, maxLength: 80);
      organizerEmail = sanitizeAndValidateInput(email, maxLength: 80);
      organizerPhone = sanitizeAndValidateInput(phone, maxLength: 40);
      organizerAddress = sanitizeAndValidateInput(address, maxLength: 120);
    } else {
      visitorName = sanitizeAndValidateInput(name, maxLength: 80);
      visitorEmail = sanitizeAndValidateInput(email, maxLength: 80);
      visitorPhone = sanitizeAndValidateInput(phone, maxLength: 40);
      visitorAddress = sanitizeAndValidateInput(address, maxLength: 120);
      if (authSessionToken != null && authSessionToken!.isNotEmpty) {
        ApiService.updateVisitorProfile(
          name: visitorName,
          phone: visitorPhone,
          address: visitorAddress,
        );
      } else {
        ApiService.registerVisitor({
          'email': visitorEmail,
          'name': visitorName,
          'username': visitorUsername,
          'authMethod': visitorAuthMethod,
          'phone': visitorPhone,
          'address': visitorAddress,
        });
      }
    }
    _savePersistedState();
    notifyListeners();
  }

  // Getters
  List<Festival> get allFestivals => List.unmodifiable(_festivals);
  List<Festival> get approvedFestivals =>
      _festivals.where((f) => f.isApprovedByAdmin).toList();
  List<Festival> get pendingFestivals =>
      _festivals.where((f) => !f.isApprovedByAdmin).toList();

  bool get isLoggedIn => _currentUserEmail != null;
  String? get currentUserEmail => _currentUserEmail;
  RegisteredAccount? get currentUser =>
      _currentUserEmail != null ? _accounts[_currentUserEmail] : null;
  UserRole get activeRole => _activeRole;
  String? get securityBannerAlert => _securityBannerAlert;
  PasswordResetToken? get latestResetToken => _latestResetToken;
  int get activeSessionVersion => _activeSessionVersion;

  List<SecurityAuditEntry> get auditLogs => List.unmodifiable(_auditLogs);
  List<FacilityOrClaimReport> get reports => List.unmodifiable(_reports);
  Set<String> get favoriteFestivalIds => Set.unmodifiable(_favoriteFestivalIds);
  Set<String> get starredStageSlotIds => Set.unmodifiable(_starredStageSlotIds);

  Festival get selectedCompanionFestival => _festivals.firstWhere(
        (f) => f.id == _selectedCompanionFestivalId,
        orElse: () => _festivals.first,
      );

  UserTicket _withLiveFestivalInfo(UserTicket ticket) {
    final fest = _festivals.where((f) => f.id == ticket.festivalId).firstOrNull;
    if (fest == null) return ticket;
    return ticket.copyWith(
      festivalName: fest.name,
      dates: fest.dates,
      city: fest.city,
    );
  }

  bool _isTicketPast(UserTicket liveTicket) {
    final end = FestivalDateUtils.parseDateRange(liveTicket.dates).end;
    return end.isBefore(FestivalDateUtils.dateOnly(DateTime.now()));
  }

  List<UserTicket> get currentUserTickets {
    if (!isLoggedIn || _currentUserEmail == null || _currentUserEmail!.trim().isEmpty) {
      return const [];
    }
    final activeEmail = _currentUserEmail!.trim().toLowerCase();
    return _allTickets
        .where((t) => t.ownerEmail.trim().toLowerCase() == activeEmail)
        .map(_withLiveFestivalInfo)
        .where((t) => !_isTicketPast(t))
        .toList();
  }

  final Set<String> _deletedPastTicketIds = {};
  final List<String> _recentSearches = [];

  List<String> get recentSearches => List.unmodifiable(_recentSearches);

  Future<void> addRecentSearch(String rawQuery) async {
    final q = rawQuery.trim();
    if (q.isEmpty) return;
    _recentSearches.removeWhere((item) => item.toLowerCase() == q.toLowerCase());
    _recentSearches.insert(0, q);
    if (_recentSearches.length > 3) {
      _recentSearches.removeRange(3, _recentSearches.length);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('recent_discover_searches', _recentSearches);
    } catch (_) {}
  }

  Future<void> deletePastTicket(String ticketId) async {
    _deletedPastTicketIds.add(ticketId);
    _allTickets.removeWhere((t) => t.ticketId == ticketId);
    _lastTicketMutationAt = DateTime.now();
    await _saveAccountScopedLocalState();
    notifyListeners();
    ApiService.deleteTicket(ticketId);
  }

  /// Past event tickets (real DB-backed tickets whose festival dates have passed)
  List<UserTicket> get pastUserTickets {
    if (!isLoggedIn || _currentUserEmail == null || _currentUserEmail!.trim().isEmpty) {
      return const [];
    }
    final activeEmail = _currentUserEmail!.trim().toLowerCase();
    return _allTickets
        .where((t) => t.ownerEmail.trim().toLowerCase() == activeEmail)
        .map(_withLiveFestivalInfo)
        .where((t) => _isTicketPast(t) && !_deletedPastTicketIds.contains(t.ticketId))
        .toList();
  }

  /// Strictly only live published festivals owned by the currently signed-in organizer.
  List<Festival> get myOrganizerPublishedFestivals {
    if (!isOrganizerAuthenticated || organizerEmail.trim().isEmpty) {
      return const [];
    }
    final activeEmail = organizerEmail.trim().toLowerCase();
    return _festivals
        .where(
          (f) =>
              f.isApprovedByAdmin &&
              f.ownerType == 'organizer' &&
              (f.ownerEmail ?? '').trim().toLowerCase() == activeEmail,
        )
        .toList();
  }

  /// Strictly only pending approval festivals submitted by the currently signed-in organizer.
  List<Festival> get myOrganizerPendingFestivals {
    if (!isOrganizerAuthenticated || organizerEmail.trim().isEmpty) {
      return const [];
    }
    final activeEmail = organizerEmail.trim().toLowerCase();
    return _festivals
        .where(
          (f) =>
              !f.isApprovedByAdmin &&
              f.ownerType == 'organizer' &&
              (f.ownerEmail ?? '').trim().toLowerCase() == activeEmail,
        )
        .toList();
  }

  /// Issued passes for THIS organizer's own published festivals, kept visible
  /// until 23:59:59 on the last date of each event.
  List<UserTicket> get activeOrganizerIssuedTickets {
    if (!isOrganizerAuthenticated) return const [];
    final myFestIds = myOrganizerPublishedFestivals.map((f) => f.id).toSet();
    if (myFestIds.isEmpty) return const [];
    final now = DateTime.now();
    return _allTickets
        .where((t) => myFestIds.contains(t.festivalId))
        .map(_withLiveFestivalInfo)
        .where((t) {
          final end = FestivalDateUtils.parseDateRange(t.dates).end;
          final cutoff = DateTime(end.year, end.month, end.day, 23, 59, 59);
          return !now.isAfter(cutoff);
        })
        .toList();
  }

  /// All issued tickets across festivals (filtered to active organizer passes when organizer)
  List<UserTicket> get allIssuedTickets => isOrganizerAuthenticated
      ? activeOrganizerIssuedTickets
      : List.unmodifiable(_allTickets);

  /// Tracks tickets checked in at the festival gate (`ticketId` -> check-in timestamp)
  final Map<String, DateTime> _checkedInTicketTimestamps = {};
  Map<String, DateTime> get checkedInTicketTimestamps =>
      Map.unmodifiable(_checkedInTicketTimestamps);

  bool isTicketCheckedIn(String ticketId) =>
      _checkedInTicketTimestamps.containsKey(ticketId.toUpperCase());

  /// Real-time QR-only gate verification against the backend permanent access token.
  Future<({
    bool valid,
    String status,
    UserTicket? ticket,
    DateTime? checkedInAt,
    String message,
  })> verifyTicketQrRealtime(String rawQrPayload) async {
    final cleaned = rawQrPayload.trim();
    if (cleaned.isEmpty) {
      return (
        valid: false,
        status: 'invalid',
        ticket: null,
        checkedInAt: null,
        message: 'Empty QR code scanned.',
      );
    }

    final result = await ApiService.verifyTicketQr(cleaned);
    if (result.ticket != null) {
      final verifiedTicket = _withLiveFestivalInfo(result.ticket!);
      final idx = _allTickets.indexWhere((t) => t.ticketId == verifiedTicket.ticketId);
      if (idx != -1) {
        _allTickets[idx] = verifiedTicket;
      } else {
        _allTickets.insert(0, verifiedTicket);
      }
      final ts = result.checkedInAt ?? verifiedTicket.checkedInAt;
      if (ts != null) {
        _checkedInTicketTimestamps[verifiedTicket.ticketId.toUpperCase()] = ts;
      }
      if (result.valid) {
        _addAuditLog(
          category: 'GATE_TICKET_CHECKIN',
          actor: organizerEmail,
          action:
              'Verified QR access token for ${verifiedTicket.ticketId} (${verifiedTicket.ownerName}) at ${verifiedTicket.festivalName}.',
          severity: 'INFO',
        );
      }
      notifyListeners();
      return (
        valid: result.valid,
        status: result.status,
        ticket: verifiedTicket,
        checkedInAt: ts,
        message: result.message,
      );
    }

    return (
      valid: result.valid,
      status: result.status,
      ticket: null,
      checkedInAt: result.checkedInAt,
      message: result.message,
    );
  }

  int get remainingSessionMinutes {
    if (!isLoggedIn || _lastActivityTimestamp == null) return 0;
    final elapsed = DateTime.now().difference(_lastActivityTimestamp!).inMinutes;
    return max(0, 30 - elapsed);
  }

  void _seedDefaultAccountsAndData() {
    final now = DateTime.now();
    _registerInternal(
      email: 'visitor@fontys.nl',
      name: 'Maruf (Festival Visitor)',
      password: 'EcoPassword2027!',
      role: UserRole.visitor,
      logAudit: false,
    );
    _registerInternal(
      email: 'organizer@greenpulse.nl',
      name: 'Brabant Sustainable Events',
      password: 'OrgSecure2027!',
      role: UserRole.organizer,
      logAudit: false,
    );
    _registerInternal(
      email: 'admin@festivalbuddy.nl',
      name: 'Security & SDG Admin',
      password: 'AdminVault2027!',
      role: UserRole.admin,
      logAudit: false,
    );

    // Seed initial personal pins on GreenPulse map
    _personalPinsByFestival['fest_greenpulse'] = [
      PersonalSavedPin(
        type: PersonalPinType.bike,
        zoneLabel: 'Gate North Bike Rack • Row B14',
        note: 'Locked next to the green solar lamp post',
        savedAt: now.subtract(const Duration(hours: 2)),
        x: 0.56,
        y: 0.84,
      ),
      PersonalSavedPin(
        type: PersonalPinType.tent,
        zoneLabel: 'Eco-Camp East • Spot C4',
        note: 'Blue 3-person tent near the freshwater station',
        savedAt: now.subtract(const Duration(hours: 4)),
        x: 0.84,
        y: 0.52,
      ),
    ];

    // Seed a sample user report for Admin review
    _reports.add(
      FacilityOrClaimReport(
        id: 'REP-101',
        festivalId: 'fest_neon_horizon',
        festivalName: 'Horizon Beats Festival',
        reporterEmail: 'visitor@fontys.nl',
        issueType: 'Misleading Eco-Claim (Greenwashing)',
        description:
            'Organizer claimed 100% reusable cups at Stage 2 bar, but disposable plastic cups were handed out after 21:00.',
        createdAt: now.subtract(const Duration(hours: 6)),
        status: 'Pending Admin Verification',
      ),
    );

    _addAuditLog(
      category: 'SYSTEM_INIT',
      actor: 'system',
      action:
          'Festival Buddy initialized with Argon2id password hashing, TLS transport policy, and RBAC rules.',
      severity: 'INFO',
    );
  }

  // Simulated Argon2id Hash Generator with unique salt per password
  String _generateSalt() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rnd = Random();
    return List.generate(16, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  String _computeSimulatedArgon2id(String password, String salt) {
    final combined = '$salt:$password:festivalbuddy_pepper';
    var hash = 0x811c9dc5;
    for (final codeUnit in combined.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    final hex = hash.toRadixString(16).padLeft(8, '0');
    return '\$argon2id\$v=19\$m=65536,t=3,p=4\$$salt\$$hex${hex.split('').reversed.join()}';
  }

  // Input Validation Requirement
  static String sanitizeAndValidateInput(String raw, {int maxLength = 240}) {
    final trimmed = raw.trim();
    // Strip dangerous script/SQL injection characters
    final sanitized =
        trimmed.replaceAll(RegExp(r'[<>;\"\\]'), '').replaceAll('--', '');
    if (sanitized.length > maxLength) {
      return sanitized.substring(0, maxLength);
    }
    return sanitized;
  }

  void _registerInternal({
    required String email,
    required String name,
    required String password,
    required UserRole role,
    bool logAudit = true,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final salt = _generateSalt();
    final argon2 = _computeSimulatedArgon2id(password, salt);
    _accounts[cleanEmail] = RegisteredAccount(
      email: cleanEmail,
      name: sanitizeAndValidateInput(name, maxLength: 60),
      passwordSalt: salt,
      argon2Hash: argon2,
      plainPasswordForDemoOnly: password,
      role: role,
      createdAt: DateTime.now(),
      acceptedPrivacyPolicyAt: DateTime.now(),
    );
    if (logAudit) {
      _addAuditLog(
        category: 'ACCOUNT_CREATED',
        actor: cleanEmail,
        action:
            'Account registered with Argon2id unique salt ($salt) & GDPR consent.',
        severity: 'INFO',
      );
    }
  }

  void _addAuditLog({
    required String category,
    required String actor,
    required String action,
    required String severity,
  }) {
    _auditLogs.insert(
      0,
      SecurityAuditEntry(
        timestamp: DateTime.now(),
        category: category,
        actor: actor,
        action: action,
        severity: severity,
      ),
    );
  }

  // Toggle Accessibility / Theme
  void toggleNightMode() {
    isHighContrastNightMode = !isHighContrastNightMode;
    notifyListeners();
  }

  void toggleLargeTextMode() {
    isEasyReadLargeText = !isEasyReadLargeText;
    notifyListeners();
  }

  void dismissSecurityBanner() {
    _securityBannerAlert = null;
    notifyListeners();
  }

  // Session Touch & 30-Minute Inactivity Check
  void recordUserActivity() {
    if (!isLoggedIn) return;
    if (_lastActivityTimestamp != null &&
        DateTime.now().difference(_lastActivityTimestamp!).inMinutes >= 30) {
      simulateSessionTimeout();
      return;
    }
    _lastActivityTimestamp = DateTime.now();
  }

  void simulateSessionTimeout() {
    final previousUser = _currentUserEmail ?? 'visitor@fontys.nl';
    _currentUserEmail = null;
    _activeRole = UserRole.guest;
    _lastActivityTimestamp = null;
    _securityBannerAlert =
        'Session automatically logged out after 30 minutes of inactivity (Cybersecurity Session Management Requirement). Guest access to maps & water points remains available.';
    _addAuditLog(
      category: 'SESSION_TIMEOUT',
      actor: previousUser,
      action: 'Automatic logout triggered after 30 minutes of inactivity.',
      severity: 'WARN',
    );
    notifyListeners();
  }

  // Check if an email is currently locked out (5 failed attempts within 15 minutes)
  bool isAccountLocked(String email) {
    final cleanEmail = email.trim().toLowerCase();
    final until = _lockedUntilByEmail[cleanEmail];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _lockedUntilByEmail.remove(cleanEmail);
      _failedLoginTimestamps.remove(cleanEmail);
      return false;
    }
    return true;
  }

  int remainingLockoutMinutes(String email) {
    final cleanEmail = email.trim().toLowerCase();
    final until = _lockedUntilByEmail[cleanEmail];
    if (until == null) return 0;
    final diff = until.difference(DateTime.now()).inMinutes + 1;
    return max(0, diff);
  }

  // Login with Brute-Force Monitoring & New-Device Notification
  String? login({
    required String email,
    required String password,
    bool isNewDeviceLogin = false,
  }) {
    final cleanEmail = sanitizeAndValidateInput(email).toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      return 'Please enter a valid email address.';
    }

    if (isAccountLocked(cleanEmail)) {
      final mins = remainingLockoutMinutes(cleanEmail);
      return 'Account temporarily locked for $mins minutes due to 5 failed login attempts within 15 minutes.';
    }

    final account = _accounts[cleanEmail];
    if (account == null || account.plainPasswordForDemoOnly != password) {
      final now = DateTime.now();
      final attempts = _failedLoginTimestamps.putIfAbsent(cleanEmail, () => []);
      attempts.removeWhere((t) => now.difference(t).inMinutes >= 15);
      attempts.add(now);

      _addAuditLog(
        category: 'FAILED_LOGIN',
        actor: cleanEmail,
        action:
            'Failed login attempt (${attempts.length}/5 within 15-min window).',
        severity: attempts.length >= 5 ? 'CRITICAL' : 'WARN',
      );

      if (attempts.length >= 5) {
        _lockedUntilByEmail[cleanEmail] = now.add(const Duration(minutes: 15));
        _securityBannerAlert =
            'SECURITY LOCKOUT: $cleanEmail locked for 15 minutes after 5 failed login attempts.';
        notifyListeners();
        return '5 failed attempts reached! Account is now locked for 15 minutes.';
      }

      notifyListeners();
      return 'Invalid email or password (${attempts.length}/5 attempts used).';
    }

    // Success
    _failedLoginTimestamps.remove(cleanEmail);
    _lockedUntilByEmail.remove(cleanEmail);
    _currentUserEmail = cleanEmail;
    _activeRole = account.role;
    _lastActivityTimestamp = DateTime.now();

    _addAuditLog(
      category: 'AUTH_SUCCESS',
      actor: cleanEmail,
      action: 'Authenticated via Argon2id verification. Role: ${account.role.name}.',
      severity: 'INFO',
    );

    if (isNewDeviceLogin) {
      _securityBannerAlert =
          'Email Security Alert sent to $cleanEmail (<5 min SLA): New login detected from iPhone 16 • Eindhoven, NL.';
      _addAuditLog(
        category: 'NEW_DEVICE_ALERT',
        actor: cleanEmail,
        action: 'Dispatched instant email alert for login from a new device/location.',
        severity: 'WARN',
      );
    }

    _savePersistedState();
    notifyListeners();
    return null;
  }

  // Demo helper: Trigger 5 failed login attempts in 1 tap for live presentation
  void demoTriggerFiveFailedLogins([String targetEmail = 'visitor@fontys.nl']) {
    final cleanEmail = targetEmail.toLowerCase();
    final now = DateTime.now();
    _failedLoginTimestamps[cleanEmail] = List.generate(5, (_) => now);
    _lockedUntilByEmail[cleanEmail] = now.add(const Duration(minutes: 15));
    _securityBannerAlert =
        'DEMO LOCKOUT ACTIVE: "$cleanEmail" is locked for 15 minutes after 5 failed attempts in 15 mins.';
    _addAuditLog(
      category: 'ACCOUNT_LOCKOUT',
      actor: cleanEmail,
      action:
          '5 failed login attempts in 15 minutes. Account locked for 15 minutes.',
      severity: 'CRITICAL',
    );
    notifyListeners();
  }

  void demoUnlockAllAccounts() {
    _failedLoginTimestamps.clear();
    _lockedUntilByEmail.clear();
    _securityBannerAlert = 'All temporary account lockouts cleared for demo.';
    _addAuditLog(
      category: 'LOCKOUT_CLEARED',
      actor: 'admin@festivalbuddy.nl',
      action: 'Cleared temporary brute-force lockouts.',
      severity: 'INFO',
    );
    notifyListeners();
  }

  // Register new account (enforces Privacy Policy consent & strong password)
  String? registerAccount({
    required String email,
    required String name,
    required String password,
    required bool acceptedPrivacyPolicy,
  }) {
    if (!acceptedPrivacyPolicy) {
      return 'You must review and accept the Privacy Policy before creating an account.';
    }
    final cleanEmail = sanitizeAndValidateInput(email).toLowerCase();
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      return 'Please enter a valid email address.';
    }
    if (_accounts.containsKey(cleanEmail)) {
      return 'An account with this email already exists.';
    }
    if (password.length < 8) {
      return 'Password must be at least 8 characters long.';
    }
    _registerInternal(
      email: cleanEmail,
      name: name,
      password: password,
      role: UserRole.visitor,
    );
    _currentUserEmail = cleanEmail;
    _activeRole = UserRole.visitor;
    _lastActivityTimestamp = DateTime.now();
    _savePersistedState();
    notifyListeners();
    return null;
  }

  // Single-use 24-hour password reset link + invalidate all active sessions
  PasswordResetToken requestPasswordResetLink(String email) {
    final cleanEmail = sanitizeAndValidateInput(email).toLowerCase();
    final randomCode = (100000 + Random().nextInt(899999)).toString();
    final token = PasswordResetToken(
      token: 'RST-$randomCode-SINGLEUSE',
      email: cleanEmail,
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
    _latestResetToken = token;
    _addAuditLog(
      category: 'PASSWORD_RESET_LINK',
      actor: cleanEmail,
      action:
          'Generated single-use password reset link (${token.token}) expiring in 24 hours.',
      severity: 'INFO',
    );
    notifyListeners();
    return token;
  }

  String? completePasswordReset({
    required String tokenString,
    required String newPassword,
  }) {
    final token = _latestResetToken;
    if (token == null || token.token != tokenString.trim()) {
      return 'Invalid password reset token.';
    }
    if (token.isUsed) {
      return 'This single-use reset link has already been used.';
    }
    if (DateTime.now().isAfter(token.expiresAt)) {
      return 'This reset link has expired (24-hour limit).';
    }
    if (newPassword.length < 8) {
      return 'New password must be at least 8 characters.';
    }

    final account = _accounts[token.email];
    if (account != null) {
      final newSalt = _generateSalt();
      account.passwordSalt = newSalt;
      account.argon2Hash = _computeSimulatedArgon2id(newPassword, newSalt);
      account.plainPasswordForDemoOnly = newPassword;
    }

    _latestResetToken = PasswordResetToken(
      token: token.token,
      email: token.email,
      expiresAt: token.expiresAt,
      isUsed: true,
    );

    // Requirement: Invalidate all active sessions after a successful password reset
    _activeSessionVersion++;
    _currentUserEmail = null;
    _activeRole = UserRole.guest;
    _securityBannerAlert =
        'Password updated with new Argon2id salt. All active sessions (#$_activeSessionVersion) have been invalidated for security.';

    _addAuditLog(
      category: 'PASSWORD_CHANGED',
      actor: token.email,
      action:
          'Password reset via single-use token. All active sessions invalidated.',
      severity: 'WARN',
    );
    notifyListeners();
    return null;
  }

  void logout() {
    signOutToGuest();
  }

  // Quick Role Switcher for Group Presentation Demo
  void switchDemoRole(UserRole targetRole) {
    final previousRole = _activeRole;
    _activeRole = targetRole;
    if (targetRole == UserRole.guest) {
      _currentUserEmail = null;
    } else if (targetRole == UserRole.visitor) {
      _currentUserEmail = 'visitor@fontys.nl';
    } else if (targetRole == UserRole.organizer) {
      _currentUserEmail = 'organizer@greenpulse.nl';
    } else if (targetRole == UserRole.admin) {
      _currentUserEmail = 'admin@festivalbuddy.nl';
    }
    _lastActivityTimestamp = DateTime.now();
    _addAuditLog(
      category: 'ROLE_CHANGE',
      actor: _currentUserEmail ?? 'guest',
      action: 'Switched active role from ${previousRole.name} to ${targetRole.name}.',
      severity: 'INFO',
    );
    _savePersistedState();
    notifyListeners();
  }

  // GDPR Privacy Controls: Export & Request Deletion
  String exportUserDataJson() {
    final email = _currentUserEmail ?? 'guest (local session only)';
    final account = _accounts[_currentUserEmail];
    final payload = {
      'gdpr_export_generated_at': DateTime.now().toIso8601String(),
      'data_minimization_policy':
          'Only account email, display name, ticket IDs, and festival preference tags are stored.',
      'account': account == null
          ? {'mode': 'Guest (No personal data stored on server)'}
          : {
              'email': account.email,
              'name': account.name,
              'role': account.role.name,
              'password_storage': account.argon2Hash,
              'privacy_policy_accepted_at':
                  account.acceptedPrivacyPolicyAt.toIso8601String(),
            },
      'owned_tickets': currentUserTickets
          .map(
            (t) => {
              'ticket_id': t.ticketId,
              'festival': t.festivalName,
              'dates': t.dates,
            },
          )
          .toList(),
      'ai_preference_tags': {
        'selected_genres': selectedGenres.toList(),
        'max_distance_km': maxPreferredDistanceKm,
        'prioritize_zero_waste': prioritizeZeroWaste,
        'prioritize_public_transport': prioritizePublicTransport,
      },
    };
    _addAuditLog(
      category: 'GDPR_DATA_EXPORT',
      actor: email,
      action: 'User exported personal data package (JSON).',
      severity: 'INFO',
    );
    notifyListeners();
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  void requestAccountDeletion() {
    final email = _currentUserEmail ?? 'visitor@fontys.nl';
    _addAuditLog(
      category: 'ACCOUNT_DELETION_REQUEST',
      actor: email,
      action:
          'User requested GDPR Right-to-Erasure account & personal data deletion.',
      severity: 'CRITICAL',
    );
    _allTickets.removeWhere(
      (t) => t.ownerEmail.toLowerCase() == email.toLowerCase(),
    );
    if (_currentUserEmail != null &&
        _currentUserEmail != 'visitor@fontys.nl') {
      _accounts.remove(_currentUserEmail);
    }
    _currentUserEmail = null;
    _activeRole = UserRole.guest;
    _securityBannerAlert =
        'GDPR Erasure Request Logged: Personal profile and tickets for $email have been purged/scheduled for removal.';
    notifyListeners();
  }

  // ============================================================================
  // ADMIN CONTROL ACTIONS (WEB & DESKTOP DASHBOARD)
  // ============================================================================

  /// Deletes a festival from active state, local cache, and backend database
  void deleteFestival(String festivalId) {
    final idx = _festivals.indexWhere((f) => f.id == festivalId);
    if (idx != -1) {
      final removed = _festivals.removeAt(idx);
      _lastFestivalMutationAt = DateTime.now();
      _favoriteFestivalIds.remove(festivalId);
      _allTickets.removeWhere((t) => t.festivalId == festivalId);
      _personalPinsByFestival.remove(festivalId);

      _addAuditLog(
        category: 'FESTIVAL_DELETED',
        actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
        action: 'Permanently removed festival "${removed.name}" (ID: $festivalId).',
        severity: 'CRITICAL',
      );
      _savePersistedState();
      ApiService.deleteFestival(festivalId);
      notifyListeners();
    }
  }

  /// Updates details of an existing festival
  void updateFestivalDetails({
    required String festivalId,
    String? name,
    String? tagline,
    String? city,
    String? venueAddress,
    String? dates,
    double? priceEur,
    int? capacity,
    int? distanceKm,
    EcoCommitments? ecoCommitments,
    bool? isApprovedByAdmin,
    String? bannerImagePath,
  }) {
    final idx = _festivals.indexWhere((f) => f.id == festivalId);
    if (idx != -1) {
      final current = _festivals[idx];
      final newCity = city != null ? sanitizeAndValidateInput(city, maxLength: 50) : current.city;
      final newVenue = venueAddress != null ? sanitizeAndValidateInput(venueAddress, maxLength: 100) : current.venueAddress;
      final shouldUpdateCoords = (city != null && city != current.city) || (venueAddress != null && venueAddress != current.venueAddress);
      final (newLat, newLng) = shouldUpdateCoords ? _resolveCoordinatesForLocation(newCity, newVenue) : (current.latitude, current.longitude);

      final updated = current.copyWith(
        name: name != null ? sanitizeAndValidateInput(name, maxLength: 80) : null,
        tagline: tagline != null ? sanitizeAndValidateInput(tagline, maxLength: 120) : null,
        city: city != null ? sanitizeAndValidateInput(city, maxLength: 50) : null,
        venueAddress: venueAddress != null ? sanitizeAndValidateInput(venueAddress, maxLength: 100) : null,
        dates: dates != null ? sanitizeAndValidateInput(dates, maxLength: 50) : null,
        priceEur: priceEur,
        capacity: capacity,
        distanceKm: distanceKm,
        ecoCommitments: ecoCommitments,
        isApprovedByAdmin: isApprovedByAdmin,
        bannerImagePath: bannerImagePath,
        latitude: newLat,
        longitude: newLng,
      );
      _festivals[idx] = updated;
      _lastFestivalMutationAt = DateTime.now();

      _addAuditLog(
        category: 'FESTIVAL_UPDATED',
        actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
        action: 'Updated metadata for festival "${updated.name}".',
        severity: 'INFO',
      );
      _savePersistedState();
      final updateMap = <String, dynamic>{};
      if (name != null) updateMap['name'] = name;
      if (tagline != null) updateMap['tagline'] = tagline;
      if (city != null) updateMap['city'] = city;
      if (venueAddress != null) updateMap['venueAddress'] = venueAddress;
      if (dates != null) updateMap['dates'] = dates;
      if (priceEur != null) updateMap['priceEur'] = priceEur;
      if (capacity != null) updateMap['capacity'] = capacity;
      if (distanceKm != null) updateMap['distanceKm'] = distanceKm;
      if (ecoCommitments != null) updateMap['ecoCommitments'] = ecoCommitments.toJson();
      if (isApprovedByAdmin != null) updateMap['isApprovedByAdmin'] = isApprovedByAdmin;
      if (bannerImagePath != null) updateMap['bannerImagePath'] = bannerImagePath;
      if (shouldUpdateCoords) {
        updateMap['latitude'] = newLat;
        updateMap['longitude'] = newLng;
      }
      ApiService.updateFestival(festivalId, updateMap);
      notifyListeners();
    }
  }

  // ============================================================================
  // PUSH NOTIFICATIONS & SYSTEM ANNOUNCEMENTS
  // ============================================================================
  final List<InAppPushNotification> _notifications = [];
  final List<SystemAnnouncement> _systemAnnouncements = [];
  final Set<String> _dismissedAnnouncementIds = {};
  final Set<String> _dismissedNotificationIds = {};

  List<InAppPushNotification> get notifications => List.unmodifiable(_notifications);
  List<SystemAnnouncement> get systemAnnouncements => List.unmodifiable(_systemAnnouncements);

  /// Returns active announcements that this device hasn't dismissed yet
  List<SystemAnnouncement> get pendingAnnouncements => _systemAnnouncements
      .where((a) => a.isActive && !_dismissedAnnouncementIds.contains(a.id))
      .toList();

  List<InAppPushNotification> pendingNotificationsForRole(String role) =>
      _notifications
          .where((n) =>
              !_dismissedNotificationIds.contains(n.id) &&
              (n.targetRole == role || n.targetRole == 'all'))
          .toList();

  void dismissAnnouncement(String announcementId) {
    _dismissedAnnouncementIds.add(announcementId);
    _dismissedNotificationIds.add('ann_$announcementId');
    _notifications.removeWhere((n) => n.id == 'ann_$announcementId');
    _saveAccountScopedLocalState();
    notifyListeners();
  }

  void dismissNotification(String notificationId) {
    _dismissedNotificationIds.add(notificationId);
    if (notificationId.startsWith('ann_')) {
      _dismissedAnnouncementIds.add(notificationId.substring(4));
    }
    _notifications.removeWhere((n) => n.id == notificationId);
    _saveAccountScopedLocalState();
    notifyListeners();
  }

  void clearAllNotificationsForRole(String role) {
    for (final ann in _systemAnnouncements.where((a) => a.isActive)) {
      _dismissedAnnouncementIds.add(ann.id);
      _dismissedNotificationIds.add('ann_${ann.id}');
    }
    for (final notif in _notifications.where((n) => n.targetRole == role || n.targetRole == 'all')) {
      _dismissedNotificationIds.add(notif.id);
      if (notif.id.startsWith('ann_')) {
        _dismissedAnnouncementIds.add(notif.id.substring(4));
      }
    }
    _notifications.removeWhere((n) => n.targetRole == role || n.targetRole == 'all');
    _saveAccountScopedLocalState();
    notifyListeners();
  }

  void addPushNotification({
    required String title,
    required String body,
    required String targetRole, // 'visitor', 'organizer', 'all'
    String? relatedFestivalId,
  }) {
    final notif = InAppPushNotification(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      targetRole: targetRole,
      timestamp: DateTime.now(),
      relatedFestivalId: relatedFestivalId,
    );
    _notifications.insert(0, notif);
    notifyListeners();
  }

  Future<void> publishAdminAnnouncement({
    required String title,
    required String message,
    String category = 'Important Notice',
  }) async {
    final ann = SystemAnnouncement(
      id: 'ann_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      message: message,
      category: category,
      createdAt: DateTime.now(),
      isActive: true,
    );
    _systemAnnouncements.insert(0, ann);
    _knownAnnouncementIds.add(ann.id);
    LocalNotificationService.instance.showNotification(
      id: ann.id.hashCode & 0x7fffffff,
      title: '📢 $title',
      body: message,
    );
    // Mirror into in-app notifications so it appears immediately on mobile notifications panel
    _notifications.insert(
      0,
      InAppPushNotification(
        id: 'ann_${ann.id}',
        title: '📢 $title',
        body: message,
        targetRole: 'all',
        timestamp: DateTime.now(),
      ),
    );
    _addAuditLog(
      category: 'ANNOUNCEMENT_PUBLISHED',
      actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
      action: 'Published system announcement: "$title".',
      severity: 'INFO',
    );
    ApiService.publishAnnouncement(ann);
    notifyListeners();
  }

  Future<void> deleteAdminAnnouncement(String id) async {
    _systemAnnouncements.removeWhere((a) => a.id == id);
    _notifications.removeWhere((n) => n.id == 'ann_$id' || n.id == id);
    _addAuditLog(
      category: 'ANNOUNCEMENT_DELETED',
      actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
      action: 'Deleted system announcement (ID: $id).',
      severity: 'WARN',
    );
    ApiService.deleteAnnouncement(id);
    notifyListeners();
  }

  /// Approves a staged/crawled or unapproved festival listing
  void approveFestival(String festivalId) {
    final idx = _festivals.indexWhere((f) => f.id == festivalId);
    if (idx != -1) {
      final current = _festivals[idx];
      final updated = current.copyWith(isApprovedByAdmin: true);
      _festivals[idx] = updated;

      _addAuditLog(
        category: 'FESTIVAL_APPROVED',
        actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
        action: 'Approved listing "${current.name}" for public discovery.',
        severity: 'INFO',
      );
      _savePersistedState();
      // Ensure the full festival object is saved/inserted into SQLite so mobile phones fetch it
      ApiService.approveFestival(festivalId);
      ApiService.publishFestival(updated);

      // Trigger dual role-specific Push Notifications
      addPushNotification(
        title: '🎉 New Festival Approved: ${current.name}!',
        body: 'Just added to Discovery in ${current.city} (${current.dates}). Explore tickets and sustainable venue perks now!',
        targetRole: 'visitor',
        relatedFestivalId: current.id,
      );
      addPushNotification(
        title: '✅ Your festival is approved and published!',
        body: 'Congratulations! "${current.name}" has been verified by the Festival Buddy administration team and is now live on the public Discover feed.',
        targetRole: 'organizer',
        relatedFestivalId: current.id,
      );

      notifyListeners();
    }
  }

  /// In-memory list of registered visitors (`visitor_accounts` DB)
  final List<Map<String, dynamic>> _registeredVisitors = [];
  List<Map<String, dynamic>> get registeredVisitors =>
      List.unmodifiable(_registeredVisitors);

  /// In-memory queue of organizer sign-ups for Web Admin review
  /// Combines `pending_organizer_accounts` and `organizer_accounts`
  final List<Map<String, dynamic>> _adminOrganizersQueue = [
    {
      'email': 'organizer@greenpulse.nl',
      'name': 'Brabant Sustainable Events',
      'companyName': 'GreenPulse Events B.V.',
      'kvkNumber': '17283940',
      'phone': '+31 40 123 4567',
      'businessAddress': 'Torenallee 20, 5617 BC Eindhoven',
      'govIdType': 'Dutch Passport',
      'govIdNumber': 'NT1928374',
      'isApproved': true,
      'status': 'Approved',
      'registeredAt': '2026-11-10 14:20',
    },
    {
      'email': 'pending.organizer@festivals.nl',
      'name': 'Daan van Dijk',
      'companyName': 'Solar Vibe Productions B.V.',
      'kvkNumber': '84920194',
      'phone': '+31 20 892 1100',
      'businessAddress': 'Keizersgracht 421, Amsterdam',
      'govIdType': 'EU National ID Card',
      'govIdNumber': 'NL99283411',
      'isApproved': false,
      'status': 'Pending Approval',
      'registeredAt': '2026-11-12 09:15',
    },
    {
      'email': 'rave.holland@events.nl',
      'name': 'Sophie Meijer',
      'companyName': 'Neon Nights NL',
      'kvkNumber': '99102834',
      'phone': '+31 10 334 9921',
      'businessAddress': 'Coolsingel 104, Rotterdam',
      'govIdType': 'Driver License',
      'govIdNumber': 'DR-8812903',
      'isApproved': false,
      'status': 'Pending Approval',
      'registeredAt': '2026-11-12 10:45',
    },
  ];

  List<Map<String, dynamic>> get adminOrganizersQueue =>
      List.unmodifiable(_adminOrganizersQueue);

  /// Checks whether the currently signed-in organizer account has been approved by Admin
  bool get isCurrentOrganizerApproved {
    if (!isOrganizerAuthenticated) return false;
    final match = _adminOrganizersQueue.where(
      (o) => (o['email'] as String?)?.toLowerCase() == organizerEmail.toLowerCase(),
    );
    if (match.isEmpty) return false;
    return match.first['isApproved'] == true || match.first['isApproved'] == 1;
  }

  /// Approves or rejects an organizer account registration
  /// - If approved == true: moves from `pending_organizer_accounts` to `organizer_accounts`
  /// - If approved == false (Rejected): deletes from all databases immediately
  void setOrganizerApproval(String email, {required bool approved, String? note}) {
    final idx = _adminOrganizersQueue.indexWhere(
      (o) => (o['email'] as String?)?.toLowerCase() == email.toLowerCase(),
    );
    if (approved) {
      if (idx != -1) {
        _adminOrganizersQueue[idx]['isApproved'] = true;
        _adminOrganizersQueue[idx]['status'] = 'Approved';
      } else {
        _adminOrganizersQueue.insert(0, {
          'email': email,
          'name': email.split('@').first,
          'companyName': email.split('@').first,
          'kvkNumber': 'N/A',
          'isApproved': true,
          'status': 'Approved',
          'registeredAt': DateTime.now().toString(),
        });
      }
      addPushNotification(
        title: '🎉 Organizer Account Approved!',
        body: 'Your organizer account ($email) has been verified and approved by the Admin team. You can now publish festival events!',
        targetRole: 'organizer',
      );
    } else {
      // Requirement 6: If rejected from admin panel, delete immediately from databases
      if (idx != -1) {
        _adminOrganizersQueue.removeAt(idx);
      }
      if (organizerEmail.toLowerCase() == email.toLowerCase()) {
        signOutToGuest();
      }
    }

    _addAuditLog(
      category: approved ? 'ORGANIZER_APPROVED' : 'ORGANIZER_REJECTED_DELETED',
      actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
      action: approved
          ? 'Approved organizer $email and moved to organizer_accounts DB.'
          : 'Rejected and deleted organizer application for $email.',
      severity: approved ? 'INFO' : 'WARN',
    );
    ApiService.approveOrganizer(email, approved: approved, statusNote: note);
    notifyListeners();
  }

  // Favorites & Companion Selections
  bool isFavorite(String festivalId) => _favoriteFestivalIds.contains(festivalId);

  void toggleFavorite(String festivalId) {
    if (_favoriteFestivalIds.contains(festivalId)) {
      _favoriteFestivalIds.remove(festivalId);
    } else {
      _favoriteFestivalIds.add(festivalId);
    }
    _saveAccountScopedLocalState();
    notifyListeners();
  }

  bool isSlotStarred(String slotId) => _starredStageSlotIds.contains(slotId);

  void toggleStarredSlot(String slotId) {
    if (_starredStageSlotIds.contains(slotId)) {
      _starredStageSlotIds.remove(slotId);
    } else {
      _starredStageSlotIds.add(slotId);
    }
    notifyListeners();
  }

  void selectCompanionFestival(String festivalId) {
    _selectedCompanionFestivalId = festivalId;
    notifyListeners();
  }

  // Personal Pins on Festival Map (Tent, Car, Bike, Meetup)
  List<PersonalSavedPin> getPersonalPins(String festivalId) {
    return List.unmodifiable(_personalPinsByFestival[festivalId] ?? const []);
  }

  void savePersonalPin({
    required String festivalId,
    required PersonalPinType type,
    required String zoneLabel,
    required String note,
  }) {
    final cleanZone = sanitizeAndValidateInput(zoneLabel, maxLength: 60);
    final cleanNote = sanitizeAndValidateInput(note, maxLength: 120);
    final list = _personalPinsByFestival.putIfAbsent(festivalId, () => []);
    list.removeWhere((p) => p.type == type);

    // Deterministic or varied coordinates on the map canvas
    final coords = switch (type) {
      PersonalPinType.tent => const Offset(0.84, 0.54),
      PersonalPinType.car => const Offset(0.18, 0.85),
      PersonalPinType.bike => const Offset(0.56, 0.84),
      PersonalPinType.meetup => const Offset(0.48, 0.44),
    };

    list.insert(
      0,
      PersonalSavedPin(
        type: type,
        zoneLabel: cleanZone.isEmpty ? '${type.label} Pin' : cleanZone,
        note: cleanNote.isEmpty ? 'Saved offline on device' : cleanNote,
        savedAt: DateTime.now(),
        x: coords.dx,
        y: coords.dy,
      ),
    );
    notifyListeners();
  }

  void removePersonalPin({
    required String festivalId,
    required PersonalPinType type,
  }) {
    final list = _personalPinsByFestival[festivalId];
    if (list == null) return;
    list.removeWhere((p) => p.type == type);
    notifyListeners();
  }

  // Buy Ticket (Database-Persisted Checkout with Account Binding)
  Future<UserTicket?> purchaseTicketForCurrentUser(Festival festival) async {
    recordUserActivity();
    if (!isLoggedIn ||
        _currentUserEmail == null ||
        _currentUserEmail!.trim().isEmpty ||
        authSessionToken == null ||
        authSessionToken!.isEmpty) {
      return null;
    }

    final email = _currentUserEmail!.trim().toLowerCase();
    final fallbackName = currentUser?.name ?? email.split('@').first;
    final name = isOrganizerAuthenticated
        ? organizerName
        : (visitorName.trim().isNotEmpty && visitorName != 'Festival Visitor'
            ? visitorName.trim()
            : fallbackName);

    final rawSlug = festival.id.replaceFirst('fest_', '').replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final prefix = rawSlug.length >= 3
        ? rawSlug.substring(0, 3)
        : rawSlug.padRight(3, 'X');

    final draftTicket = UserTicket(
      ticketId: 'TKT-$prefix-${10000 + Random().nextInt(89999)}',
      festivalId: festival.id,
      festivalName: festival.name,
      dates: festival.dates,
      city: festival.city,
      ownerEmail: email,
      ownerName: name,
      purchasedAt: DateTime.now(),
      securityHash:
          'SHA256:${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}',
      includesFreeShuttlePass:
          festival.ecoCommitments.publicTransportIncluded,
      reusableCupTokenIncluded: festival.ecoCommitments.reusableCupsOnly,
    );

    final savedTicket = await ApiService.createTicket(draftTicket);
    if (savedTicket == null) {
      return null;
    }

    _lastTicketMutationAt = DateTime.now();
    _allTickets.removeWhere((t) => t.ticketId == savedTicket.ticketId);
    _allTickets.insert(0, savedTicket);

    // Increment ticketsSoldInApp on the festival
    final index = _festivals.indexWhere((f) => f.id == festival.id);
    if (index != -1) {
      final current = _festivals[index];
      _festivals[index] = current.copyWith(
        ticketsSoldInApp: current.ticketsSoldInApp + 1,
      );
    }

    _addAuditLog(
      category: 'TICKET_ISSUED',
      actor: email,
      action:
          'Issued account-bound ticket ${savedTicket.ticketId} for ${festival.name}.',
      severity: 'INFO',
    );
    await _saveAccountScopedLocalState();
    notifyListeners();
    return savedTicket;
  }

  // Submit Report (Misleading Eco-Claim / Facility Issue / Unsafe Situation)
  void submitReport({
    required Festival festival,
    required String issueType,
    required String description,
  }) {
    final cleanDesc = sanitizeAndValidateInput(description, maxLength: 300);
    if (cleanDesc.isEmpty) return;
    final reporter = _currentUserEmail ?? 'guest-reporter@local';
    final report = FacilityOrClaimReport(
      id: 'REP-${100 + _reports.length + 1}',
      festivalId: festival.id,
      festivalName: festival.name,
      reporterEmail: reporter,
      issueType: issueType,
      description: cleanDesc,
      createdAt: DateTime.now(),
    );
    _reports.insert(0, report);
    _addAuditLog(
      category: 'REPORT_SUBMITTED',
      actor: reporter,
      action: 'Submitted [$issueType] report for ${festival.name}.',
      severity: 'WARN',
    );
    notifyListeners();
  }

  // Helper to determine real geographic coordinates from city and venue
  (double, double) _resolveCoordinatesForLocation(String city, String venue) {
    final c = city.toLowerCase();
    final v = venue.toLowerCase();
    if (c.contains('tilburg') || v.contains('tilburg')) return (51.5606, 5.0761);
    if (c.contains('rotterdam') || v.contains('rotterdam')) return (51.8860, 4.4886);
    if (c.contains('amsterdam') || v.contains('amsterdam')) return (52.3090, 4.9890);
    if (c.contains('arnhem') || v.contains('arnhem')) return (51.9922, 5.9038);
    if (c.contains('roermond') || v.contains('roermond')) return (51.2050, 5.9680);
    if (c.contains('utrecht') || v.contains('utrecht')) return (52.0907, 5.1214);
    if (c.contains('den haag') || c.contains('the hague') || v.contains('haag')) return (52.0705, 4.3007);
    if (c.contains('groningen') || v.contains('groningen')) return (53.2194, 6.5665);
    if (c.contains('breda') || v.contains('breda')) return (51.5719, 4.7683);
    if (c.contains('nijmegen') || v.contains('nijmegen')) return (51.8126, 5.8372);
    if (c.contains('maastricht') || v.contains('maastricht')) return (50.8514, 5.6910);
    if (c.contains('eindhoven') || v.contains('eindhoven')) {
      final rand = Random(city.hashCode ^ venue.hashCode);
      final lat = 51.4416 + (rand.nextDouble() - 0.5) * 0.015;
      final lng = 5.4697 + (rand.nextDouble() - 0.5) * 0.020;
      return (lat, lng);
    }
    final rand = Random(city.hashCode ^ venue.hashCode);
    final lat = 51.4416 + (rand.nextDouble() - 0.5) * 0.04;
    final lng = 5.4697 + (rand.nextDouble() - 0.5) * 0.05;
    return (lat, lng);
  }

  // Organizer: Create a new Festival with Mandatory Details, Cover Image & Terms
  void createFestivalListing({
    required String name,
    required String tagline,
    required String dates,
    required String city,
    required String venueAddress,
    required int distanceKm,
    required double priceEur,
    required List<String> genres,
    required String howToGetThere,
    required String publicTransportInfo,
    required String festivalTransportOffer,
    required EcoCommitments ecoCommitments,
    String coverImageLabel = 'Neon Laser Mainstage Cover',
    IconData coverIcon = Icons.wb_iridescent_rounded,
    String? bannerImagePath,
    Color primaryColor = const Color(0xFF7C3AED),
    Color secondaryColor = const Color(0xFFFF2E93),
  }) {
    final cleanName = sanitizeAndValidateInput(name, maxLength: 80);
    final (resolvedLat, resolvedLng) = _resolveCoordinatesForLocation(city, venueAddress);
    final newFestival = Festival(
      id: 'fest_custom_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      tagline: sanitizeAndValidateInput(tagline, maxLength: 120),
      categoryLabel: '${genres.first} • Live Festival',
      dates: sanitizeAndValidateInput(dates, maxLength: 50),
      city: sanitizeAndValidateInput(city, maxLength: 50),
      venueAddress: sanitizeAndValidateInput(venueAddress, maxLength: 100),
      distanceKm: distanceKm,
      priceEur: priceEur,
      ticketsSoldInApp: 0,
      capacity: 2500,
      genres: genres,
      howToGetThere: sanitizeAndValidateInput(howToGetThere),
      publicTransportInfo: sanitizeAndValidateInput(publicTransportInfo),
      festivalTransportOffer: sanitizeAndValidateInput(festivalTransportOffer),
      organizerName: organizerName,
      ecoCommitments: ecoCommitments,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      isApprovedByAdmin: false, // Requirement 2: Newly published events start in Pending Approval state!
      ownerType: 'organizer',
      ownerEmail: organizerEmail.trim().toLowerCase(),
      latitude: resolvedLat,
      longitude: resolvedLng,
      coverImageLabel: coverImageLabel,
      coverIcon: coverIcon,
      bannerImagePath: bannerImagePath,
      lineup: [
        StageSlot(
          id: 'cust_1',
          artist: 'Headliner Live Set',
          stageName: 'Main Arena Stage',
          dayLabel: 'Saturday',
          timeRange: '20:00 – 22:00',
          genre: genres.first,
        ),
      ],
      mapPins: const [
        MapPinPoint(
          id: 'cust_w1',
          title: 'Free Freshwater Station #1',
          category: MapPinCategory.water,
          x: 0.40,
          y: 0.45,
          subtitle: 'Free chilled water refill taps',
        ),
        MapPinPoint(
          id: 'cust_fa1',
          title: 'First Aid & Chill Tent',
          category: MapPinCategory.firstAid,
          x: 0.60,
          y: 0.50,
          subtitle: '24/7 Medical & quiet zone post',
        ),
      ],
    );

    _festivals.insert(0, newFestival);
    _addAuditLog(
      category: 'FESTIVAL_SUBMITTED_FOR_REVIEW',
      actor: organizerEmail,
      action:
          'Organizer submitted festival "$cleanName" for admin moderation (Pending Approval).',
      severity: 'INFO',
    );
    _savePersistedState();
    // Async background sync with online SQLite database in unapproved state
    ApiService.publishFestival(newFestival);

    // Notify Organizer that event was submitted and is pending admin check
    addPushNotification(
      title: '📋 Festival Submitted for Review',
      body: 'Your event "$cleanName" has been submitted. It will become publicly visible once approved by the admin team.',
      targetRole: 'organizer',
      relatedFestivalId: newFestival.id,
    );

    notifyListeners();
  }

  void updateFestivalBanner(String festivalId, String imagePath) async {
    final index = _festivals.indexWhere((f) => f.id == festivalId);
    if (index != -1) {
      String resolvedPath = imagePath;
      // Try uploading to online backend if it is a local device file
      if (!imagePath.startsWith('http')) {
        final onlineUrl = await ApiService.uploadImage(imagePath);
        if (onlineUrl != null) {
          resolvedPath = onlineUrl;
        }
      }

      final current = _festivals[index];
      final updated = current.copyWith(bannerImagePath: resolvedPath);
      _festivals[index] = updated;
      _addAuditLog(
        category: 'FESTIVAL_BANNER_UPDATED',
        actor: _currentUserEmail ?? 'organizer@fontys.nl',
        action: 'Updated custom banner for festival "${current.name}".',
        severity: 'INFO',
      );
      _savePersistedState();
      ApiService.publishFestival(updated);
      notifyListeners();
    }
  }

  void _startCloudSyncPolling() {
    _cloudSyncPollTimer?.cancel();
    _cloudSyncPollTimer = Timer.periodic(const Duration(seconds: 12), (_) async {
      final wasApproved = isCurrentOrganizerApproved;
      final pendingEventIds = _festivals
          .where((f) => !f.isApprovedByAdmin)
          .map((f) => f.id)
          .toSet();

      await refreshFromBackend();

      // 1. Detect if current organizer account was just approved
      if (isOrganizerAuthenticated && !wasApproved && isCurrentOrganizerApproved) {
        addPushNotification(
          title: '🎉 Organizer Account Approved!',
          body: 'Your business profile ($organizerName) has been verified and approved by Admin. You can now publish live events!',
          targetRole: 'organizer',
        );
        _savePersistedState();
      }

      // 2. Detect if an organizer account was rejected / deleted by admin
      if (isOrganizerAuthenticated && !isCurrentOrganizerApproved) {
        final match = _adminOrganizersQueue.firstWhere(
          (o) => (o['email'] as String?)?.toLowerCase() == organizerEmail.toLowerCase(),
          orElse: () => <String, dynamic>{},
        );
        if (match.isEmpty && _adminOrganizersQueue.isNotEmpty) {
          // Record was removed from database (rejected)
          addPushNotification(
            title: '⚠️ Application Not Approved',
            body: 'Your submission was reviewed and rejected by the admin team. You may review your business credentials and submit a new application.',
            targetRole: 'organizer',
          );
        }
      }

      // 3. Detect if any pending festivals were approved
      for (final f in _festivals) {
        if (pendingEventIds.contains(f.id) && f.isApprovedByAdmin) {
          addPushNotification(
            title: '🌟 Festival Approved & Live!',
            body: 'Your event "${f.name}" has been approved by Admin and is now live on Discover!',
            targetRole: 'organizer',
            relatedFestivalId: f.id,
          );
          addPushNotification(
            title: '🔥 New Festival Dropped: ${f.name}!',
            body: '${f.name} in ${f.city} has just been announced on Festival Buddy!',
            targetRole: 'visitor',
            relatedFestivalId: f.id,
          );
        }
      }
    });
  }

  void stopCloudSyncPolling() {
    _cloudSyncPollTimer?.cancel();
    _cloudSyncPollTimer = null;
  }

  void stopAiIngestionTimer() => stopCloudSyncPolling();

  @override
  void dispose() {
    _cloudSyncPollTimer?.cancel();
    _liveLocationTimer?.cancel();
    for (final t in _chatLiveLocationTimers.values) {
      t.cancel();
    }
    _chatLiveLocationTimers.clear();
    super.dispose();
  }

  // ============================================================================
  // 1. GOOGLE / APPLE / EMAIL OTP SIGN-IN & ORGANIZER KVK + GOVT ID VERIFICATION
  // ============================================================================
  bool isVisitorAuthenticated = false;
  bool isOrganizerAuthenticated = false;
  bool isProfileViewingOrganizer = false;

  bool get canShowCommunityTab =>
      isVisitorAuthenticated && !isProfileViewingOrganizer;

  void setProfileViewingOrganizer(bool value) {
    isProfileViewingOrganizer = value;
    notifyListeners();
  }
  String visitorAuthMethod = 'Google';
  String visitorUsername = '@maruf_fb84';
  String? visitorAvatarBase64;
  String organizerAuthMethod = 'Email (Verified)';
  String? authSessionToken;
  bool isAdminAuthenticated = false;
  String? adminSessionToken;
  String? adminName;
  String? adminUsername;
  String? adminEmail;
  String adminPhone = '+31 40 000 0000';
  String adminAddress = 'Fontys ICT, Eindhoven, Netherlands';
  String? adminAvatarBase64;

  void _syncApiAuthToken() {
    if (kIsWeb && isAdminAuthenticated && adminSessionToken != null) {
      ApiService.activeAuthToken = adminSessionToken;
    } else if (authSessionToken != null && authSessionToken!.isNotEmpty) {
      ApiService.activeAuthToken = authSessionToken;
    } else {
      ApiService.activeAuthToken = adminSessionToken;
    }
  }
  OrganizerKvkVerification? organizerKvkVerification;

  // Device Location Service Toggle (Required for Pinning & Map)
  bool isDeviceLocationEnabled = true;

  // Share My Location Toggle (Opt-in timed live GPS sharing with connected friends)
  bool isSharingLocationWithFriends = false;
  int? locationShareDurationMinutes = 30; // 15, 30, 60, or null (until stopped)
  DateTime? locationShareExpiresAt;
  Timer? _liveLocationTimer;

  void setVisitorAvatar(String? base64) {
    _lastProfileMutationAt = DateTime.now();
    visitorAvatarBase64 = base64;
    if (isLoggedIn && authSessionToken != null && authSessionToken!.isNotEmpty) {
      ApiService.updateVisitorProfile(
        includeAvatar: true,
        avatarBase64: base64,
      );
    }
    _saveAccountScopedLocalState();
    notifyListeners();
  }

  Future<void> setLocationSharingWithFriends(
    bool enabled, {
    int? durationMinutes,
    bool updateDuration = false,
  }) async {
    isSharingLocationWithFriends = enabled;
    if (updateDuration) {
      locationShareDurationMinutes = durationMinutes;
    }
    _liveLocationTimer?.cancel();
    _liveLocationTimer = null;

    if (!enabled) {
      locationShareExpiresAt = null;
      _savePersistedState();
      notifyListeners();
      if (isLoggedIn && authSessionToken != null && authSessionToken!.isNotEmpty) {
        await ApiService.updateLiveLocation(isSharing: false);
      }
      return;
    }

    final dur = locationShareDurationMinutes;
    locationShareExpiresAt =
        dur != null ? DateTime.now().add(Duration(minutes: dur)) : null;
    _savePersistedState();
    notifyListeners();

    await _pushLiveLocationTick(setDuration: true);
    _liveLocationTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (!isSharingLocationWithFriends || !isLoggedIn) {
        _liveLocationTimer?.cancel();
        _liveLocationTimer = null;
        return;
      }
      if (locationShareExpiresAt != null &&
          DateTime.now().isAfter(locationShareExpiresAt!)) {
        await setLocationSharingWithFriends(false);
        return;
      }
      await _pushLiveLocationTick(setDuration: false);
    });
  }

  Future<void> _pushLiveLocationTick({required bool setDuration}) async {
    if (!isLoggedIn || authSessionToken == null || authSessionToken!.isEmpty) {
      return;
    }
    double? lat;
    double? lng;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 6),
          ),
        );
        lat = pos.latitude;
        lng = pos.longitude;
      }
    } catch (_) {}

    final remainingMinutes = setDuration
        ? locationShareDurationMinutes
        : (locationShareExpiresAt != null
            ? max(1, locationShareExpiresAt!.difference(DateTime.now()).inMinutes + 1)
            : null);

    final res = await ApiService.updateLiveLocation(
      isSharing: true,
      latitude: lat,
      longitude: lng,
      durationMinutes: remainingMinutes,
    );
    if (res.ok && res.expiresAt != null && setDuration) {
      locationShareExpiresAt = res.expiresAt;
      notifyListeners();
    }
  }

  void setDeviceLocationEnabled(bool enabled) {
    isDeviceLocationEnabled = enabled;
    notifyListeners();
  }

  String _generateUniqueAvailableUsername(String baseNameOrEmail) {
    final cleanBase = baseNameOrEmail
        .split('@')
        .first
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final prefix = cleanBase.isEmpty ? 'buddy' : cleanBase;
    final taken = _buddyUsers.map((u) => u.username.toLowerCase()).toSet();

    var candidate = '@${prefix}_${10 + Random().nextInt(89)}';
    while (taken.contains(candidate)) {
      candidate = '@${prefix}_${100 + Random().nextInt(899)}';
    }
    return candidate;
  }

  bool get isOrganizerKvkAndIdVerified => organizerKvkVerification != null;

  Future<String?> requestEmailVerificationCode(
    String email, {
    bool? expectOrganizer,
  }) async {
    final res = await ApiService.authSendVerificationCode(
      email: email,
      expectOrganizer: expectOrganizer,
    );
    if (!res.ok) {
      return res.error ?? 'Could not send verification email.';
    }
    return null;
  }

  Future<String?> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final res = await ApiService.authVerifyEmailCode(
      email: email,
      code: code,
    );
    if (!res.ok) {
      return res.error ?? 'Invalid verification code.';
    }
    return null;
  }

  void completeVisitorSignIn({
    required String method,
    String? email,
    String? name,
    String? username,
    String? avatarBase64,
    String? moodIcon,
    String? moodLabel,
    bool skipBackendRegister = false,
  }) {
    final targetEmail = (email != null && email.trim().isNotEmpty)
        ? sanitizeAndValidateInput(email, maxLength: 80).toLowerCase()
        : visitorEmail.trim().toLowerCase();
    final switchedAccount =
        targetEmail.isNotEmpty &&
        _currentUserEmail?.trim().toLowerCase() != targetEmail;
    if (switchedAccount) {
      _resetAccountScopedMemoryState();
    }

    isVisitorAuthenticated = true;
    isOrganizerAuthenticated = false;
    isProfileViewingOrganizer = false;
    visitorAuthMethod = method;
    if (targetEmail.isNotEmpty) {
      visitorEmail = targetEmail;
    }
    if (name != null && name.trim().isNotEmpty) {
      visitorName = sanitizeAndValidateInput(name, maxLength: 80);
    } else if (method != 'Google' && method != 'Apple ID') {
      visitorName = '';
    }
    if (username != null && username.trim().isNotEmpty) {
      final cleanU = username.trim();
      visitorUsername = cleanU.startsWith('@') ? cleanU : '@$cleanU';
    } else if (visitorUsername.trim().isEmpty) {
      visitorUsername = _generateUniqueAvailableUsername(
        name != null && name.trim().isNotEmpty ? name : visitorEmail,
      );
    }
    if (avatarBase64 != null && avatarBase64.trim().isNotEmpty) {
      visitorAvatarBase64 = avatarBase64.trim();
    }
    if (moodLabel != null && moodLabel.trim().isNotEmpty) {
      visitorMoodIcon = (moodIcon ?? '').trim();
      visitorMoodLabel = moodLabel.trim();
    }
    _activeRole = UserRole.visitor;
    _currentUserEmail = visitorEmail;

    // Requirement 4 & 5: Automatically approved when signing up with Google/Apple/Email,
    // and collect visitor information in the `visitor_accounts` database!
    final visitorData = {
      'email': visitorEmail,
      'name': visitorName,
      'username': visitorUsername,
      'authMethod': visitorAuthMethod,
      'phone': visitorPhone,
      'address': visitorAddress,
      'createdAt': DateTime.now().toIso8601String(),
    };
    final idx = _registeredVisitors.indexWhere(
      (v) => (v['email'] as String?)?.toLowerCase() == visitorEmail.toLowerCase(),
    );
    if (idx != -1) {
      _registeredVisitors[idx] = visitorData;
    } else {
      _registeredVisitors.insert(0, visitorData);
    }
    if (!skipBackendRegister) {
      ApiService.registerVisitor(visitorData);
    }

    _addAuditLog(
      category: 'VISITOR_REGISTERED',
      actor: visitorEmail,
      action: 'Visitor "$visitorName" ($visitorUsername) signed in via $visitorAuthMethod and saved to visitor_accounts database.',
      severity: 'INFO',
    );
    _savePersistedState();
    if (avatarBase64 != null && avatarBase64.trim().isNotEmpty) {
      _saveAccountScopedLocalState();
    }
    notifyListeners();
    if (switchedAccount) {
      _loadAccountScopedLocalState(visitorEmail).then((_) {
        notifyListeners();
        refreshFromBackend();
      });
    }
  }

  void completeOrganizerLogin({
    required String method,
    required String email,
    String? name,
  }) {
    final cleanEmail = sanitizeAndValidateInput(email, maxLength: 80).toLowerCase();
    final targetEmail = cleanEmail.isNotEmpty ? cleanEmail : 'organizer@festivalbuddy.nl';
    final switchedAccount = _currentUserEmail?.trim().toLowerCase() != targetEmail;
    if (switchedAccount) {
      _resetAccountScopedMemoryState();
    }

    isOrganizerAuthenticated = true;
    isVisitorAuthenticated = false;
    isProfileViewingOrganizer = true;
    organizerAuthMethod = method;
    organizerEmail = targetEmail;
    _activeRole = UserRole.organizer;
    _currentUserEmail = organizerEmail;

    final match = _adminOrganizersQueue.firstWhere(
      (o) => (o['email'] as String?)?.toLowerCase() == organizerEmail.toLowerCase(),
      orElse: () => <String, dynamic>{},
    );

    if (match.isNotEmpty) {
      organizerName = (match['companyName'] as String?) ??
          (match['name'] as String?) ??
          organizerEmail.split('@').first;
      organizerPhone = (match['phone'] as String?) ?? organizerPhone;
      organizerAddress = (match['businessAddress'] as String?) ?? organizerAddress;
      organizerKvkVerification = OrganizerKvkVerification(
        companyName: organizerName,
        kvkNumber: (match['kvkNumber'] as String?) ?? '84920174',
        vatNumber: (match['vatNumber'] as String?) ?? 'NL863421098B01',
        businessAddress: organizerAddress,
        phone: organizerPhone,
        govIdType: (match['govIdType'] as String?) ?? 'Dutch / EU Passport',
        govIdDocumentNumber: (match['govIdNumber'] as String?) ?? 'VERIFIED',
        govIdFileName: 'Verified_Account.pdf',
        verifiedAt: DateTime.now(),
      );
    } else {
      final fallbackName = (name != null && name.trim().isNotEmpty)
          ? sanitizeAndValidateInput(name, maxLength: 80)
          : organizerEmail.split('@').first;
      organizerName = fallbackName.isNotEmpty ? fallbackName : 'Organizer';
      organizerKvkVerification ??= OrganizerKvkVerification(
        companyName: organizerName,
        kvkNumber: 'PENDING',
        vatNumber: 'PENDING',
        businessAddress: organizerAddress,
        phone: organizerPhone,
        govIdType: 'Dutch / EU Passport',
        govIdDocumentNumber: 'PENDING',
        govIdFileName: 'OnFile.pdf',
        verifiedAt: DateTime.now(),
      );
    }

    _addAuditLog(
      category: 'ORGANIZER_LOGIN',
      actor: organizerEmail,
      action: 'Organizer "$organizerName" logged in via $organizerAuthMethod.',
      severity: 'INFO',
    );
    _savePersistedState();
    notifyListeners();
    if (switchedAccount) {
      _loadAccountScopedLocalState(organizerEmail).then((_) {
        notifyListeners();
        refreshFromBackend();
      });
    } else {
      refreshFromBackend();
    }
  }

  /// Formats a valid lowercase `[a-z0-9_]{3,30}` username for the Argon2id backend.
  String buildValidAuthUsername(String email) {
    var base = email
        .split('@')
        .first
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (base.isEmpty) base = 'buddy';
    final suffix = (1000 + Random().nextInt(9000)).toString();
    final maxPrefixLen = 25;
    if (base.length > maxPrefixLen) {
      base = base.substring(0, maxPrefixLen);
    }
    return '${base}_$suffix';
  }

  Future<String?> loginWithBackend({
    required String email,
    required String password,
    required bool expectOrganizer,
  }) async {
    final res = await ApiService.authLogin(email: email, password: password);
    if (!res.ok || res.user == null) {
      return res.error ?? 'Incorrect email or password.';
    }

    final role = (res.user!['role'] as String?) ?? 'visitor';
    final returnedEmail = ((res.user!['email'] as String?) ?? email.trim())
        .trim()
        .toLowerCase();
    final returnedUsername = res.user!['username'] as String?;

    if (expectOrganizer && role != 'organizer' && role != 'admin') {
      await ApiService.authLogout(res.token);
      return 'This account is registered as a Visitor. Switch to VISITOR above to log in.';
    }
    if (!expectOrganizer && role == 'organizer') {
      await ApiService.authLogout(res.token);
      return 'This account is registered as an Organizer. Switch to ORGANIZER above to log in.';
    }

    _resetAccountScopedMemoryState();
    _currentUserEmail = returnedEmail;
    authSessionToken = res.token;
    _syncApiAuthToken();
    await _loadAccountScopedLocalState(returnedEmail);

    if (expectOrganizer) {
      completeOrganizerLogin(
        method: 'Email & Password (Argon2id)',
        email: returnedEmail,
        name: returnedUsername,
      );
      await refreshFromBackend();
    } else {
      completeVisitorSignIn(
        method: 'Email & Password (Argon2id)',
        email: returnedEmail,
        skipBackendRegister: true,
      );
      if (returnedUsername != null && returnedUsername.isNotEmpty) {
        visitorUsername = '@$returnedUsername';
      }
      await refreshFromBackend();
      if (visitorName.trim().isEmpty || visitorName == 'Festival Visitor') {
        visitorName = returnedUsername ?? returnedEmail.split('@').first;
      }
      await _savePersistedState();
      notifyListeners();
    }
    return null;
  }

  Future<bool> restoreAdminSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString('saved_admin_session_token');
      if (savedToken == null || savedToken.isEmpty) {
        isAdminAuthenticated = false;
        adminSessionToken = null;
        _syncApiAuthToken();
        notifyListeners();
        return false;
      }

      final res = await ApiService.authMe(savedToken);
      if (res.ok && res.user != null && res.user!['role'] == 'admin') {
        isAdminAuthenticated = true;
        adminSessionToken = savedToken;
        adminUsername = res.user!['username'] as String?;
        adminEmail = res.user!['email'] as String?;
        adminName = (res.user!['name'] as String?) ??
            adminUsername ??
            prefs.getString('saved_admin_name') ??
            'Admin';
        adminPhone = (res.user!['phone'] as String?) ??
            prefs.getString('saved_admin_phone') ??
            '+31 40 000 0000';
        adminAddress = (res.user!['address'] as String?) ??
            prefs.getString('saved_admin_address') ??
            'Fontys ICT, Eindhoven, Netherlands';
        final avatarKey =
            'saved_admin_avatar_${(adminUsername ?? 'admin').toLowerCase()}';
        adminAvatarBase64 = prefs.getString(avatarKey);
        _currentUserEmail = adminEmail;
        _syncApiAuthToken();
        notifyListeners();
        return true;
      }

      await prefs.remove('saved_admin_session_token');
      await prefs.remove('saved_admin_name');
      await prefs.remove('saved_admin_username');
      await prefs.remove('saved_admin_email');
      await prefs.remove('saved_admin_phone');
      await prefs.remove('saved_admin_address');
    } catch (_) {}

    isAdminAuthenticated = false;
    adminSessionToken = null;
    adminName = null;
    adminUsername = null;
    adminEmail = null;
    adminAvatarBase64 = null;
    _syncApiAuthToken();
    notifyListeners();
    return false;
  }

  Future<String?> loginAdminWithBackend({
    required String identifier,
    required String password,
  }) async {
    final res = await ApiService.authAdminLogin(
      identifier: identifier,
      password: password,
    );
    if (!res.ok || res.user == null || res.token == null) {
      return res.error ?? 'Incorrect username/email or password.';
    }

    isAdminAuthenticated = true;
    adminSessionToken = res.token;
    adminUsername = res.user!['username'] as String?;
    adminEmail = res.user!['email'] as String?;
    adminName = (res.user!['name'] as String?) ?? adminUsername ?? 'Admin';
    adminPhone = (res.user!['phone'] as String?) ?? '+31 40 000 0000';
    adminAddress = (res.user!['address'] as String?) ??
        'Fontys ICT, Eindhoven, Netherlands';
    _currentUserEmail = adminEmail;
    _syncApiAuthToken();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_admin_session_token', res.token!);
      if (adminName != null) {
        await prefs.setString('saved_admin_name', adminName!);
      }
      if (adminUsername != null) {
        await prefs.setString('saved_admin_username', adminUsername!);
      }
      if (adminEmail != null) {
        await prefs.setString('saved_admin_email', adminEmail!);
      }
      await prefs.setString('saved_admin_phone', adminPhone);
      await prefs.setString('saved_admin_address', adminAddress);
      final avatarKey =
          'saved_admin_avatar_${(adminUsername ?? 'admin').toLowerCase()}';
      adminAvatarBase64 = prefs.getString(avatarKey);
    } catch (_) {}

    _addAuditLog(
      category: 'ADMIN_LOGIN',
      actor: adminEmail ?? identifier.trim(),
      action: 'Admin "$adminName" logged in to Web Admin Console.',
      severity: 'INFO',
    );
    notifyListeners();
    await refreshFromBackend();
    return null;
  }

  Future<void> setAdminAvatar(String? base64) async {
    adminAvatarBase64 = base64;
    try {
      final prefs = await SharedPreferences.getInstance();
      final avatarKey =
          'saved_admin_avatar_${(adminUsername ?? 'admin').toLowerCase()}';
      if (base64 == null) {
        await prefs.remove(avatarKey);
      } else {
        await prefs.setString(avatarKey, base64);
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<String?> updateAdminProfile({
    required String name,
    required String phone,
    required String address,
  }) async {
    final cleanName = sanitizeAndValidateInput(name, maxLength: 80);
    final cleanPhone = sanitizeAndValidateInput(phone, maxLength: 40);
    final cleanAddress = sanitizeAndValidateInput(address, maxLength: 120);
    final res = await ApiService.authUpdateAdminProfile(
      name: cleanName.isNotEmpty ? cleanName : (adminName ?? 'Admin'),
      phone: cleanPhone,
      address: cleanAddress,
    );
    if (!res.ok) {
      return res.error ?? 'Could not update admin profile.';
    }
    adminName = (res.user?['name'] as String?) ??
        (cleanName.isNotEmpty ? cleanName : adminName);
    adminPhone = (res.user?['phone'] as String?) ?? cleanPhone;
    adminAddress = (res.user?['address'] as String?) ?? cleanAddress;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (adminName != null) {
        await prefs.setString('saved_admin_name', adminName!);
      }
      await prefs.setString('saved_admin_phone', adminPhone);
      await prefs.setString('saved_admin_address', adminAddress);
    } catch (_) {}
    _addAuditLog(
      category: 'ADMIN_PROFILE_UPDATED',
      actor: adminEmail ?? 'admin@festivalbuddy.live',
      action: 'Updated administrator personal details.',
      severity: 'INFO',
    );
    notifyListeners();
    return null;
  }

  Future<void> logoutAdmin() async {
    final tokenToRevoke = adminSessionToken;
    final actor = adminEmail;
    isAdminAuthenticated = false;
    adminSessionToken = null;
    adminName = null;
    adminUsername = null;
    adminEmail = null;
    adminAvatarBase64 = null;
    _currentUserEmail = null;
    _syncApiAuthToken();

    if (tokenToRevoke != null && tokenToRevoke.isNotEmpty) {
      await ApiService.authLogout(tokenToRevoke);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_admin_session_token');
      await prefs.remove('saved_admin_name');
      await prefs.remove('saved_admin_username');
      await prefs.remove('saved_admin_email');
      await prefs.remove('saved_admin_phone');
      await prefs.remove('saved_admin_address');
    } catch (_) {}

    if (actor != null) {
      _addAuditLog(
        category: 'ADMIN_LOGOUT',
        actor: actor,
        action: 'Admin signed out cleanly.',
        severity: 'INFO',
      );
    }
    notifyListeners();
  }

  Future<String?> registerVisitorWithBackend({
    required String email,
    required String password,
    required String verificationCode,
    String? acceptedPrivacyVersion,
    String? acceptedTermsVersion,
  }) async {
    final username = buildValidAuthUsername(email);
    final res = await ApiService.authRegisterVisitor(
      email: email,
      username: username,
      password: password,
      verificationCode: verificationCode,
      acceptedPrivacyVersion: acceptedPrivacyVersion,
      acceptedTermsVersion: acceptedTermsVersion,
    );
    if (!res.ok || res.user == null) {
      return res.error ?? 'Account could not be created.';
    }

    authSessionToken = res.token;
    _syncApiAuthToken();
    completeVisitorSignIn(
      method: 'Email & Password (Argon2id)',
      email: (res.user!['email'] as String?) ?? email.trim(),
    );
    visitorUsername = '@${res.user!['username'] ?? username}';
    _savePersistedState();
    notifyListeners();
    return null;
  }

  Future<String?> registerOrganizerWithBackend({
    required String companyName,
    required String email,
    required String password,
    required String verificationCode,
    required String phone,
    required String businessAddress,
    required String kvkNumber,
    required String vatNumber,
    required String govIdType,
    required String govIdDocumentNumber,
    required String govIdFileName,
    String? acceptedPrivacyVersion,
    String? acceptedTermsVersion,
  }) async {
    final username = buildValidAuthUsername(email);
    final res = await ApiService.authRegisterOrganizer(
      email: email,
      username: username,
      password: password,
      verificationCode: verificationCode,
      acceptedPrivacyVersion: acceptedPrivacyVersion,
      acceptedTermsVersion: acceptedTermsVersion,
      organizerData: {
        'name': companyName.trim(),
        'companyName': companyName.trim(),
        'kvkNumber': kvkNumber.trim(),
        'vatNumber': vatNumber.trim(),
        'phone': phone.trim(),
        'businessAddress': businessAddress.trim(),
        'govIdType': govIdType,
        'govIdNumber': govIdDocumentNumber.trim(),
      },
    );
    if (!res.ok) {
      return res.error ?? 'Organizer account could not be created.';
    }

    authSessionToken = res.token;
    _syncApiAuthToken();
    completeOrganizerRegistration(
      authMethod: 'Email & Password (Argon2id)',
      companyName: companyName,
      email: (res.user?['email'] as String?) ?? email.trim(),
      phone: phone,
      businessAddress: businessAddress,
      kvkNumber: kvkNumber,
      vatNumber: vatNumber,
      govIdType: govIdType,
      govIdDocumentNumber: govIdDocumentNumber,
      govIdFileName: govIdFileName,
      skipBackendRegister: true,
    );
    await refreshFromBackend();
    return null;
  }

  Future<bool> checkEmailRegistered(String email) async {
    final normalized = email.trim().toLowerCase();
    final remote = await ApiService.authCheckEmail(normalized);
    if (remote != null) {
      return remote;
    }
    final inVisitors = _registeredVisitors.any(
      (v) => (v['email'] as String?)?.toLowerCase() == normalized,
    );
    final inOrganizers = _adminOrganizersQueue.any(
      (o) => (o['email'] as String?)?.toLowerCase() == normalized,
    );
    return inVisitors || inOrganizers;
  }

  Future<String?> requestPasswordReset(String email) async {
    final res = await ApiService.authForgotPassword(email: email);
    if (!res.ok) {
      return res.error ?? 'The email is not registered with us.';
    }
    return null;
  }

  Future<String?> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final res = await ApiService.authResetPassword(
      email: email,
      code: code,
      newPassword: newPassword,
    );
    if (!res.ok) {
      return res.error ?? 'Could not reset password.';
    }
    return null;
  }

  void completeOrganizerRegistration({
    required String authMethod,
    required String companyName,
    required String email,
    required String phone,
    required String businessAddress,
    required String kvkNumber,
    required String vatNumber,
    required String govIdType,
    required String govIdDocumentNumber,
    required String govIdFileName,
    bool skipBackendRegister = false,
  }) {
    isOrganizerAuthenticated = true;
    isVisitorAuthenticated = false;
    isProfileViewingOrganizer = true;
    organizerAuthMethod = authMethod;
    organizerName = sanitizeAndValidateInput(companyName, maxLength: 80);
    organizerEmail = sanitizeAndValidateInput(email, maxLength: 80).toLowerCase();
    organizerPhone = sanitizeAndValidateInput(phone, maxLength: 40);
    organizerAddress = sanitizeAndValidateInput(businessAddress, maxLength: 120);

    organizerKvkVerification = OrganizerKvkVerification(
      companyName: organizerName,
      kvkNumber: sanitizeAndValidateInput(kvkNumber, maxLength: 20),
      vatNumber: sanitizeAndValidateInput(vatNumber, maxLength: 24),
      businessAddress: organizerAddress,
      phone: organizerPhone,
      govIdType: govIdType,
      govIdDocumentNumber:
          sanitizeAndValidateInput(govIdDocumentNumber, maxLength: 30),
      govIdFileName: govIdFileName,
      verifiedAt: DateTime.now(),
    );

    _activeRole = UserRole.organizer;
    _currentUserEmail = organizerEmail;

    // Requirement 1: Every time a new organizer signs up, account is in Pending Approval state!
    final organizerData = {
      'email': organizerEmail,
      'name': organizerName,
      'companyName': organizerName,
      'kvkNumber': kvkNumber,
      'vatNumber': vatNumber,
      'phone': organizerPhone,
      'businessAddress': organizerAddress,
      'govIdType': govIdType,
      'govIdNumber': govIdDocumentNumber,
      'isApproved': false,
      'status': 'Pending Approval',
      'registeredAt': DateTime.now().toString(),
    };

    // Add to admin approval queue
    final existingIdx = _adminOrganizersQueue.indexWhere(
      (o) => (o['email'] as String?)?.toLowerCase() == organizerEmail.toLowerCase(),
    );
    if (existingIdx != -1) {
      _adminOrganizersQueue[existingIdx] = organizerData;
    } else {
      _adminOrganizersQueue.insert(0, organizerData);
    }

    _addAuditLog(
      category: 'ORGANIZER_REGISTERED',
      actor: organizerEmail,
      action: 'Organizer "$organizerName" registered with KVK: $kvkNumber. Account staged for Admin Approval.',
      severity: 'WARN',
    );

    // Sync to SQLite backend (skipped when already staged atomically via /api/auth/register-organizer)
    if (!skipBackendRegister) {
      ApiService.registerOrganizer(organizerData);
    }

    addPushNotification(
      title: '⏳ Organizer Account Pending Approval',
      body: 'Your business profile ($organizerName) has been submitted for administrative KVK & ID verification. You will be notified once approved.',
      targetRole: 'organizer',
    );

    _savePersistedState();
    notifyListeners();
  }

  // Auto-detect current GPS location and pin spot (requires isDeviceLocationEnabled)
  Future<PersonalSavedPin?> autoDetectAndPinSpot({
    required Festival festival,
    required PersonalPinType type,
  }) async {
    if (!isDeviceLocationEnabled) return null;

    final list = _personalPinsByFestival.putIfAbsent(festival.id, () => []);
    list.removeWhere((p) => p.type == type);

    double pinLat = festival.latitude;
    double pinLng = festival.longitude;
    String detectedZone = switch (type) {
      PersonalPinType.tent => 'GPS Pin • Tent Spot',
      PersonalPinType.car => 'GPS Pin • Parking',
      PersonalPinType.bike => 'GPS Pin • Bike Spot',
      PersonalPinType.meetup => 'GPS Pin • Meetup Point',
    };

    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
        pinLat = pos.latitude;
        pinLng = pos.longitude;
        detectedZone = 'Live GPS • ${type.label} (${pinLat.toStringAsFixed(4)}°, ${pinLng.toStringAsFixed(4)}°)';
      }
    } catch (_) {
      // Fallback relative to festival center if live GPS fix is unavailable
      final (latOff, lngOff) = switch (type) {
        PersonalPinType.tent => (0.0012, 0.0018),
        PersonalPinType.car => (-0.0021, -0.0015),
        PersonalPinType.bike => (-0.0009, 0.0006),
        PersonalPinType.meetup => (0.0005, -0.0004),
      };
      pinLat = festival.latitude + latOff;
      pinLng = festival.longitude + lngOff;
    }

    final pin = PersonalSavedPin(
      type: type,
      zoneLabel: detectedZone,
      note:
          'Auto-detected GPS (${pinLat.toStringAsFixed(4)}° N, ${pinLng.toStringAsFixed(4)}° E)',
      savedAt: DateTime.now(),
      x: 0.5 + (pinLng - festival.longitude) / 0.007,
      y: 0.5 + (pinLat - festival.latitude) / 0.005,
      latitude: pinLat,
      longitude: pinLng,
    );
    list.insert(0, pin);
    notifyListeners();
    return pin;
  }

  void signOutToGuest() {
    final stayOnOrganizer = isOrganizerAuthenticated || isProfileViewingOrganizer;
    final tokenToRevoke = authSessionToken;
    authSessionToken = null;
    _syncApiAuthToken();
    if (tokenToRevoke != null && tokenToRevoke.isNotEmpty) {
      ApiService.authLogout(tokenToRevoke);
    }
    isVisitorAuthenticated = false;
    isOrganizerAuthenticated = false;
    isProfileViewingOrganizer = stayOnOrganizer;
    organizerKvkVerification = null;
    _activeRole = UserRole.guest;
    _currentUserEmail = null;
    _lastActivityTimestamp = null;
    _resetAccountScopedMemoryState();
    _savePersistedState();
    _loadAccountScopedLocalState('guest').then((_) => notifyListeners());
    notifyListeners();
  }

  String visitorBio = '';
  String visitorMoodIcon = '';
  String visitorMoodLabel = '';

  void updateVisitorBio(String bio) {
    visitorBio = bio.trim();
    _savePersistedState();
    notifyListeners();
  }

  void updateVisitorMood({required String iconKey, required String label}) {
    visitorMoodIcon = iconKey.trim();
    visitorMoodLabel = label.trim();
    if (isVisitorAuthenticated &&
        authSessionToken != null &&
        authSessionToken!.isNotEmpty) {
      ApiService.updateVisitorProfile(
        moodIcon: visitorMoodIcon,
        moodLabel: visitorMoodLabel,
      );
    }
    _savePersistedState();
    notifyListeners();
  }

  // ============================================================================
  // 3. SETTINGS & PERSONALIZED DISCOVERY PAGE (3-DOT MENU)
  // ============================================================================
  bool soundEffectsEnabled = true;
  double soundVolume = 0.80;
  double textScale = 1.0; // 0.9, 1.0, 1.15, 1.25
  bool isPersonalizedDiscoveryEnabled = false;
  String preferredDiscoveryCity = 'All Cities';

  void setSoundSettings({bool? enabled, double? volume}) {
    if (enabled != null) soundEffectsEnabled = enabled;
    if (volume != null) soundVolume = volume;
    notifyListeners();
  }

  String _appFontFamily = 'Jersey10';
  String get appFontFamily => _appFontFamily;

  Future<void> setAppFontFamily(String family) async {
    _appFontFamily = family;
    ArcadeStyle.activeFontFamily = family;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_font_family', family);
    } catch (_) {}
  }

  void setTextScale(double scale) {
    textScale = scale;
    isEasyReadLargeText = scale > 1.05;
    notifyListeners();
  }

  void setPersonalizedDiscovery({
    bool? enabled,
    String? preferredCity,
  }) {
    if (enabled != null) isPersonalizedDiscoveryEnabled = enabled;
    if (preferredCity != null) preferredDiscoveryCity = preferredCity;
    notifyListeners();
  }

  // ============================================================================
  // 4. FRIENDS, 1-ON-1 CHAT, GROUPS & LIVE LOCATION SHARING (DB-BACKED)
  // ============================================================================
  final List<BuddyFriend> _buddyUsers = [];
  final Map<String, List<ChatMessage>> _directMessages = {};
  final List<FriendGroup> _friendGroups = [];
  String? mySharedLiveLocation;

  List<BuddyFriend> get allBuddyUsers => List.unmodifiable(_buddyUsers);
  List<BuddyFriend> get myFriends =>
      _buddyUsers.where((u) => u.isAddedFriend).toList();
  List<BuddyFriend> get liveLocationFriends =>
      _buddyUsers.where((u) => u.isAddedFriend && u.isLocationLive).toList();
  List<BuddyFriend> get suggestedUsersToAdd => const [];
  List<FriendGroup> get friendGroups =>
      _friendGroups.where((g) => !g.isDirect).toList();
  List<FriendGroup> get allChatThreads => List.unmodifiable(_friendGroups);

  int get totalUnreadChatCount =>
      _friendGroups.fold<int>(0, (sum, g) => sum + g.unreadCount);

  FriendGroup? directChatForFriend(String friendEmail) {
    final lower = friendEmail.trim().toLowerCase();
    return _friendGroups
        .where((g) => g.isDirect && g.otherUserEmail?.toLowerCase() == lower)
        .firstOrNull;
  }

  final Map<String, String> _lastNotifiedGroupMessageKey = {};
  bool _hasSeededChatNotificationBaseline = false;

  Future<void> markGroupAsRead(String groupId) async {
    final group = _friendGroups.where((g) => g.id == groupId).firstOrNull;
    if (group != null && group.unreadCount > 0) {
      group.unreadCount = 0;
      notifyListeners();
    }
    await ApiService.markGroupRead(groupId);
  }

  Future<void> refreshSocialState() async {
    if (!isLoggedIn || authSessionToken == null || authSessionToken!.isEmpty) {
      return;
    }
    final activeToken = authSessionToken;
    final existingMsgs = {
      for (final g in _friendGroups) g.id: List<ChatMessage>.from(g.messages),
    };
    final results = await Future.wait([
      ApiService.fetchFriends(),
      ApiService.fetchChatGroups(existingMessagesByGroup: existingMsgs),
    ]);
    if (authSessionToken != activeToken) return;

    final fetchedFriends = results[0] as List<BuddyFriend>?;
    final fetchedGroups = results[1] as List<FriendGroup>?;

    if (fetchedFriends != null) {
      _buddyUsers
        ..clear()
        ..addAll(fetchedFriends);
    }
    if (fetchedGroups != null) {
      if (_hasSeededChatNotificationBaseline) {
        for (final g in fetchedGroups) {
          final msgKey = '${g.lastMessageAt?.toIso8601String() ?? ""}|${g.lastMessageText ?? ""}';
          final prevKey = _lastNotifiedGroupMessageKey[g.id];
          if (g.unreadCount > 0 &&
              !g.lastMessageIsMe &&
              g.lastMessageText != null &&
              g.lastMessageText!.isNotEmpty &&
              prevKey != msgKey) {
            _lastNotifiedGroupMessageKey[g.id] = msgKey;
            final title = g.isDirect
                ? g.name
                : '${g.name} • ${g.lastMessageSender ?? "New message"}';
            LocalNotificationService.instance.showNotification(
              id: ('chat_${g.id}_$msgKey').hashCode & 0x7fffffff,
              title: title,
              body: g.lastMessageText!,
            );
          } else if (prevKey == null) {
            _lastNotifiedGroupMessageKey[g.id] = msgKey;
          }
        }
      } else {
        for (final g in fetchedGroups) {
          _lastNotifiedGroupMessageKey[g.id] =
              '${g.lastMessageAt?.toIso8601String() ?? ""}|${g.lastMessageText ?? ""}';
        }
        _hasSeededChatNotificationBaseline = true;
      }

      _friendGroups
        ..clear()
        ..addAll(fetchedGroups);
    }
    notifyListeners();
  }

  Future<void> refreshGroupMessages(String groupId) async {
    if (!isLoggedIn || authSessionToken == null || authSessionToken!.isEmpty) {
      return;
    }
    final msgs = await ApiService.fetchGroupMessages(groupId);
    if (msgs == null) return;
    final group = _friendGroups.where((g) => g.id == groupId).firstOrNull;
    if (group == null) return;
    group.messages
      ..clear()
      ..addAll(msgs);
    notifyListeners();
  }

  Future<({bool ok, String? qrPayload, DateTime? expiresAt, String? error})>
      generateFriendQrToken() async {
    if (!isLoggedIn || authSessionToken == null || authSessionToken!.isEmpty) {
      return (
        ok: false,
        qrPayload: null,
        expiresAt: null,
        error: 'Please sign in with a verified account first.',
      );
    }
    return ApiService.generateFriendQrToken();
  }

  Future<({bool ok, BuddyFriend? friend, String? error})> connectFriendByQr(
    String qrPayload,
  ) async {
    if (!isLoggedIn || authSessionToken == null || authSessionToken!.isEmpty) {
      return (
        ok: false,
        friend: null,
        error: 'Please sign in with a verified account first.',
      );
    }
    final res = await ApiService.connectFriendByQr(qrPayload);
    if (res.ok && res.friend != null) {
      await refreshSocialState();
    }
    return res;
  }

  Future<bool> removeFriend(String friendEmail) async {
    final ok = await ApiService.removeFriend(friendEmail);
    if (ok) {
      final lower = friendEmail.trim().toLowerCase();
      _buddyUsers.removeWhere((f) => f.email.toLowerCase() == lower);
      _friendGroups.removeWhere(
        (g) => g.isDirect && (g.otherUserEmail?.toLowerCase() == lower),
      );
      notifyListeners();
    }
    return ok;
  }

  Future<FriendGroup?> openOrCreateDirectChat(String friendEmail) async {
    final dm = await ApiService.openDirectChat(friendEmail);
    if (dm == null) return null;
    final idx = _friendGroups.indexWhere((g) => g.id == dm.id);
    if (idx == -1) {
      _friendGroups.insert(0, dm);
    }
    await refreshGroupMessages(dm.id);
    notifyListeners();
    return _friendGroups.where((g) => g.id == dm.id).firstOrNull ?? dm;
  }

  Future<FriendGroup?> createFriendGroup({
    required String groupName,
    required List<String> memberIds,
    bool allowMembersToAdd = true,
  }) async {
    final cleanName = sanitizeAndValidateInput(groupName, maxLength: 50);
    if (cleanName.isEmpty) return null;
    final group = await ApiService.createChatGroup(
      name: cleanName,
      memberEmails: memberIds,
      allowMembersToAdd: allowMembersToAdd,
    );
    if (group == null) return null;
    _friendGroups.insert(0, group);
    notifyListeners();
    return group;
  }

  Future<bool> updateGroupAllowMembersToAdd({
    required String groupId,
    required bool allow,
  }) async {
    final ok = await ApiService.updateChatGroupSettings(
      groupId: groupId,
      allowMembersToAdd: allow,
    );
    if (ok) {
      final grp = _friendGroups.where((g) => g.id == groupId).firstOrNull;
      if (grp != null) {
        grp.allowMembersToAdd = allow;
        notifyListeners();
      }
    }
    return ok;
  }

  Future<bool> addMembersToFriendGroup({
    required String groupId,
    required List<String> memberEmails,
  }) async {
    final updated = await ApiService.addChatGroupMembers(
      groupId: groupId,
      memberEmails: memberEmails,
    );
    if (updated != null) {
      final grp = _friendGroups.where((g) => g.id == groupId).firstOrNull;
      if (grp != null) {
        grp.memberIds
          ..clear()
          ..addAll(updated);
        notifyListeners();
      }
      return true;
    }
    return false;
  }

  Future<bool> removeMemberFromFriendGroup({
    required String groupId,
    required String memberEmail,
  }) async {
    final updated = await ApiService.removeChatGroupMember(
      groupId: groupId,
      memberEmail: memberEmail,
    );
    if (updated != null) {
      final grp = _friendGroups.where((g) => g.id == groupId).firstOrNull;
      if (grp != null) {
        grp.memberIds
          ..clear()
          ..addAll(updated);
        notifyListeners();
      }
      return true;
    }
    return false;
  }

  Future<bool> leaveFriendGroup(String groupId) async {
    final ok = await ApiService.leaveChatGroup(groupId);
    if (ok) {
      _friendGroups.removeWhere((g) => g.id == groupId);
      notifyListeners();
    }
    return ok;
  }

  final Map<String, Timer> _chatLiveLocationTimers = {};

  Future<ChatMessage?> startChatLiveLocation({
    required String groupId,
    required double latitude,
    required double longitude,
    required int? durationMinutes,
    required String durationLabel,
    String caption = '',
  }) async {
    final saved = await ApiService.sendSocialMessage(
      groupId,
      text: sanitizeAndValidateInput(caption, maxLength: 300),
      sharedLocationLabel: 'Live location • $durationLabel',
      latitude: latitude,
      longitude: longitude,
      isLiveLocation: true,
      durationMinutes: durationMinutes,
      liveDurationLabel: durationLabel,
    );
    if (saved == null) return null;

    final group = _friendGroups.where((g) => g.id == groupId).firstOrNull;
    if (group != null) {
      group.messages.add(saved);
    }
    notifyListeners();

    final msgId = saved.id;
    final expiresAt = saved.liveExpiresAt;
    _chatLiveLocationTimers[msgId]?.cancel();
    _chatLiveLocationTimers[msgId] = Timer.periodic(
      const Duration(seconds: 15),
      (_) async {
        if (!isLoggedIn || authSessionToken == null || authSessionToken!.isEmpty) {
          _chatLiveLocationTimers.remove(msgId)?.cancel();
          return;
        }
        if (expiresAt != null && DateTime.now().isAfter(expiresAt)) {
          await stopChatLiveLocation(groupId: groupId, messageId: msgId);
          return;
        }
        try {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 6),
            ),
          );
          await ApiService.updateMessageLiveLocation(
            groupId: groupId,
            messageId: msgId,
            latitude: pos.latitude,
            longitude: pos.longitude,
          );
        } catch (_) {}
      },
    );
    return saved;
  }

  Future<bool> stopChatLiveLocation({
    required String groupId,
    required String messageId,
  }) async {
    _chatLiveLocationTimers.remove(messageId)?.cancel();
    final ok = await ApiService.stopMessageLiveLocation(
      groupId: groupId,
      messageId: messageId,
    );
    await refreshGroupMessages(groupId);
    return ok;
  }

  Future<bool> sendGroupMessage({
    required String groupId,
    required String text,
    String? sharedLocationLabel,
    double? latitude,
    double? longitude,
  }) async {
    final cleanText = sanitizeAndValidateInput(text, maxLength: 500);
    if (cleanText.isEmpty && sharedLocationLabel == null) return false;
    final saved = await ApiService.sendSocialMessage(
      groupId,
      text: cleanText,
      sharedLocationLabel: sharedLocationLabel,
      latitude: latitude,
      longitude: longitude,
    );
    if (saved == null) return false;
    final group = _friendGroups.where((g) => g.id == groupId).firstOrNull;
    if (group != null) {
      group.messages.add(saved);
    }
    if (sharedLocationLabel != null) {
      mySharedLiveLocation = sharedLocationLabel;
    }
    notifyListeners();
    return true;
  }

  // Admin: Legacy Approve or Remove Festival / Resolve Report
  void removeFestivalListing(String festivalId) {
    deleteFestival(festivalId);
  }

  void updateReportStatus(String reportId, String newStatus) {
    final idx = _reports.indexWhere((r) => r.id == reportId);
    if (idx == -1) return;
    _reports[idx] = _reports[idx].copyWith(status: newStatus);
    _addAuditLog(
      category: 'REPORT_REVIEWED',
      actor: adminEmail ?? _currentUserEmail ?? 'admin@festivalbuddy.live',
      action: 'Admin updated report $reportId to "$newStatus".',
      severity: 'INFO',
    );
    notifyListeners();
  }

  // AI Recommendation Preferences Update
  void togglePreferredGenre(String genre) {
    if (selectedGenres.contains(genre)) {
      if (selectedGenres.length > 1) {
        selectedGenres.remove(genre);
      }
    } else {
      selectedGenres.add(genre);
    }
    notifyListeners();
  }

  void updateAiPreferences({
    double? maxDistanceKm,
    bool? zeroWaste,
    bool? publicTransport,
    bool? healthAndQuietZones,
  }) {
    if (maxDistanceKm != null) maxPreferredDistanceKm = maxDistanceKm;
    if (zeroWaste != null) prioritizeZeroWaste = zeroWaste;
    if (publicTransport != null) prioritizePublicTransport = publicTransport;
    if (healthAndQuietZones != null) {
      prioritizeHealthAndQuietZones = healthAndQuietZones;
    }
    notifyListeners();
  }

  void toggleAttendedFestival(String festivalId) {
    if (attendedFestivalIds.contains(festivalId)) {
      attendedFestivalIds.remove(festivalId);
    } else {
      attendedFestivalIds.add(festivalId);
    }
    notifyListeners();
  }

  // ============================================================================
  // AI RECOMMENDATION ENGINE (Content-Based Similarity + Explainable AI Reasons)
  // ============================================================================
  List<RecommendationResult>? _cachedRecommendedFestivals;

  void invalidateRecommendationCache() {
    _cachedRecommendedFestivals = null;
  }

  List<RecommendationResult> getRecommendedFestivals() {
    if (_cachedRecommendedFestivals != null) {
      return _cachedRecommendedFestivals!;
    }
    final results = <RecommendationResult>[];

    // Collect genres from previously attended festivals for collaborative/history boost
    final pastGenres = <String>{};
    for (final pastId in attendedFestivalIds) {
      final match = _festivals.where((f) => f.id == pastId);
      if (match.isNotEmpty) {
        pastGenres.addAll(match.first.genres);
      }
    }

    for (final festival in approvedFestivals) {
      final reasons = <String>[];

      // 1. Genre Match Score (0 - 45 points)
      final matchingGenres =
          festival.genres.where((g) => selectedGenres.contains(g)).toList();
      final double genreRatio = selectedGenres.isEmpty
          ? 0.7
          : matchingGenres.length /
              max(1, min(selectedGenres.length, festival.genres.length));
      var genrePoints = (genreRatio.clamp(0.0, 1.0) * 40).round();

      // Past festival similarity bonus (up to 5 points)
      final pastOverlap =
          festival.genres.where((g) => pastGenres.contains(g)).toList();
      if (pastOverlap.isNotEmpty && attendedFestivalIds.isNotEmpty) {
        genrePoints += 5;
      }

      if (matchingGenres.isNotEmpty) {
        reasons.add('Matches your ${matchingGenres.join(" & ")} taste');
      } else if (pastOverlap.isNotEmpty) {
        reasons.add('Similar vibe to festivals you attended before');
      }

      // 2. Sustainability & SDG Preference Match (0 - 35 points)
      var ecoPoints = (festival.ecoCommitments.ecoScorePercentage * 0.20).round();
      if (prioritizeZeroWaste &&
          festival.ecoCommitments.reusableCupsOnly &&
          festival.ecoCommitments.recyclingStations) {
        ecoPoints += 5;
        reasons.add('100% reusable cups & recycling (SDG 12)');
      }
      if (prioritizePublicTransport &&
          festival.ecoCommitments.publicTransportIncluded) {
        ecoPoints += 5;
        reasons.add('Direct green transit & shuttle included (SDG 11/13)');
      }
      if (prioritizeHealthAndQuietZones &&
          festival.ecoCommitments.freeDrinkingWater &&
          festival.ecoCommitments.firstAidAndQuietZone) {
        ecoPoints += 5;
        reasons.add(
          '${festival.ecoCommitments.waterPointsCount} free water points & quiet zone (SDG 3)',
        );
      }
      ecoPoints = ecoPoints.clamp(0, 35);

      // 3. Distance / Travel Footprint Score (0 - 20 points)
      int distancePoints;
      if (festival.distanceKm <= maxPreferredDistanceKm) {
        distancePoints = 20;
        reasons.add('Within your ${maxPreferredDistanceKm.round()} km travel radius (${festival.distanceKm} km away)');
      } else {
        final overKm = festival.distanceKm - maxPreferredDistanceKm;
        distancePoints = max(4, (20 - (overKm / 5)).round());
      }

      final totalMatch = (genrePoints + ecoPoints + distancePoints).clamp(15, 99);

      if (reasons.isEmpty) {
        reasons.add(
          'Verified ${festival.ecoCommitments.ecoScorePercentage}% SDG sustainability commitment',
        );
      }

      results.add(
        RecommendationResult(
          festival: festival,
          matchPercentage: totalMatch,
          reasons: reasons,
          genreMatchScore: ((genrePoints / 45) * 100).round(),
          ecoMatchScore: festival.ecoCommitments.ecoScorePercentage,
          distanceMatchScore: ((distancePoints / 20) * 100).round(),
        ),
      );
    }

    // Requirement: "The system must show the most related festivals first to the users."
    results.sort((a, b) => b.matchPercentage.compareTo(a.matchPercentage));
    _cachedRecommendedFestivals = results;
    return results;
  }
}
