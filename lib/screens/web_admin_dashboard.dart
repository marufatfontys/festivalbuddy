import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/festival_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../widgets/ai_buddy_avatar.dart';
import '../widgets/festival_banner_image.dart';
import '../theme/figma_assets.dart';
import '../utils/festival_date_utils.dart';

class WebAdminDashboardScreen extends StatefulWidget {
  const WebAdminDashboardScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<WebAdminDashboardScreen> createState() => _WebAdminDashboardScreenState();
}

class _WebAdminDashboardScreenState extends State<WebAdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  int _selectedNavIndex = 0; // 0: Overview, 1: Festivals, 2: Organizers, 3: Announcements, 4: Reports, 5: Audit Logs, 6: Mail, 7: My Profile
  String _festivalSearchQuery = '';
  bool _festivalsCalendarView = false;
  DateTime _calendarFocusMonth =
      DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime? _calendarSelectedDay;
  String _organizerFilter = 'All';
  bool _isDarkMode = false; // Default: clean, professional enterprise light theme

  // WebMail State (support@ & noreply@festivalbuddy.live)
  List<Map<String, dynamic>> _adminEmails = [];
  bool _mailLoading = false;
  String? _mailError;
  String _mailFolder = 'all'; // 'all', 'inbox', 'sent'
  String _mailSearchQuery = '';
  String? _selectedEmailId;
  int _unreadMailCount = 0;
  bool _inboundMailConfigured = false;
  final _mailSearchCtrl = TextEditingController();

  // Animated Mobile Side Menu Controller
  late final AnimationController _mobileMenuController;
  bool _isMobileMenuOpen = false;

  // Admin Login / Forgot Password & Welcome Greeting State
  bool _isDemoMode = false;
  bool _isCheckingSession = true;
  bool _isForgotPasswordMode = false;
  bool _forgotCodeSent = false;
  bool _authLoading = false;
  String? _authError;
  String? _authSuccessMessage;
  bool _obscurePassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  String? _welcomeGreetingName;

  final _loginIdentifierCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();
  final _forgotIdentifierCtrl = TextEditingController();
  final _forgotCodeCtrl = TextEditingController();
  final _forgotNewPasswordCtrl = TextEditingController();
  final _forgotConfirmPasswordCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _mobileMenuController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _isDemoMode = kIsWeb &&
        (Uri.base.path.toLowerCase().startsWith('/demo') ||
            Uri.base.queryParameters['demo'] == '1');
    if (_isDemoMode) {
      _isCheckingSession = false;
    } else {
      _bootstrapAdminSession();
    }
  }

  @override
  void dispose() {
    _mobileMenuController.dispose();
    _mailSearchCtrl.dispose();
    _loginIdentifierCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _forgotIdentifierCtrl.dispose();
    _forgotCodeCtrl.dispose();
    _forgotNewPasswordCtrl.dispose();
    _forgotConfirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _openMobileMenu() {
    if (_isMobileMenuOpen) return;
    setState(() => _isMobileMenuOpen = true);
    _mobileMenuController.forward();
  }

  void _closeMobileMenu() {
    if (!_isMobileMenuOpen && _mobileMenuController.isDismissed) return;
    _mobileMenuController.reverse().whenComplete(() {
      if (mounted) setState(() => _isMobileMenuOpen = false);
    });
  }

  void _toggleMobileMenu() {
    if (_isMobileMenuOpen) {
      _closeMobileMenu();
    } else {
      _openMobileMenu();
    }
  }

  Future<void> _bootstrapAdminSession() async {
    final restored = await widget.appState.restoreAdminSession();
    if (!mounted) return;
    setState(() => _isCheckingSession = false);
    if (restored) {
      await widget.appState.refreshFromBackend();
      await _loadAdminEmails();
    }
  }

  Future<void> _loadAdminEmails({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _mailLoading = true;
        _mailError = null;
      });
    }
    final res = await ApiService.fetchAdminEmails(
      folder: _mailFolder,
      query: _mailSearchQuery,
    );
    if (!mounted) return;
    setState(() {
      _mailLoading = false;
      if (res.ok) {
        _adminEmails = res.emails;
        _unreadMailCount = res.unreadCount;
        _inboundMailConfigured = res.inboundConfigured;
        _mailError = null;
        if (_selectedEmailId != null &&
            !_adminEmails.any((e) => e['id'] == _selectedEmailId)) {
          _selectedEmailId = null;
        }
      } else if (!silent) {
        _mailError = res.error ?? 'Could not load mailbox.';
      }
    });
  }

  String? _validateStrongPassword(String password) {
    if (password.length < 9 ||
        password.length > 128 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9\s]').hasMatch(password)) {
      return 'Password must be 9–128 characters with uppercase, lowercase, and a special character.';
    }
    return null;
  }

  Future<void> _handleAdminLogin() async {
    final identifier = _loginIdentifierCtrl.text.trim();
    final password = _loginPasswordCtrl.text;
    if (identifier.isEmpty) {
      setState(() {
        _authError = 'Please enter your admin username or email.';
        _authSuccessMessage = null;
      });
      return;
    }
    if (password.isEmpty) {
      setState(() {
        _authError = 'Please enter your password.';
        _authSuccessMessage = null;
      });
      return;
    }

    setState(() {
      _authLoading = true;
      _authError = null;
      _authSuccessMessage = null;
    });

    final err = await widget.appState.loginAdminWithBackend(
      identifier: identifier,
      password: password,
    );
    if (!mounted) return;

    if (err != null) {
      setState(() {
        _authLoading = false;
        _authError = err;
      });
      return;
    }

    TextInput.finishAutofillContext(shouldSave: true);
    _loginPasswordCtrl.clear();
    setState(() {
      _authLoading = false;
      _authError = null;
      _authSuccessMessage = null;
      _isForgotPasswordMode = false;
      _welcomeGreetingName =
          widget.appState.adminName ?? widget.appState.adminUsername ?? 'Admin';
    });
    _loadAdminEmails(silent: true);
  }

  Future<void> _handleAdminLogout() async {
    _mobileMenuController.reset();
    setState(() {
      _isMobileMenuOpen = false;
      _welcomeGreetingName = null;
      _isForgotPasswordMode = false;
      _forgotCodeSent = false;
      _authError = null;
      _authSuccessMessage = null;
      _adminEmails = [];
      _unreadMailCount = 0;
      _selectedEmailId = null;
      _loginPasswordCtrl.clear();
    });
    await widget.appState.logoutAdmin();
  }

  ThemeData _buildAdminTheme(bool isDark) {
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    if (isDark) {
      return ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        cardColor: const Color(0xFF1E293B),
        dividerColor: const Color(0xFF334155),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF7C3AED),
          secondary: Color(0xFFFF2E93),
          surface: Color(0xFF1E293B),
          onSurface: Colors.white,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF334155), width: 1.2),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF0F172A),
          labelStyle: TextStyle(color: secondaryText),
          hintStyle: TextStyle(color: secondaryText),
          prefixIconColor: secondaryText,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF334155)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF334155)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 1.6),
          ),
        ),
      );
    }
    return ThemeData.light().copyWith(
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      cardColor: Colors.white,
      dividerColor: const Color(0xFFE2E8F0),
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF7C3AED),
        secondary: Color(0xFFFF2E93),
        surface: Colors.white,
        onSurface: Color(0xFF0F172A),
      ),
      textTheme: ThemeData.light().textTheme.apply(
            bodyColor: primaryText,
            displayColor: primaryText,
          ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        labelStyle: TextStyle(color: secondaryText),
        hintStyle: TextStyle(color: secondaryText),
        prefixIconColor: secondaryText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF7C3AED), width: 1.6),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isDesktop = screenWidth >= 1024;
    final isWide = screenWidth >= 900;
    if (!isMobile && _isMobileMenuOpen) {
      _isMobileMenuOpen = false;
      _mobileMenuController.value = 0.0;
    }

    return Theme(
      data: _buildAdminTheme(isDark),
      child: Builder(
        builder: (ctx) {
          final currentTheme = Theme.of(ctx);
          final bgColor =
              isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

          if (_isCheckingSession) {
            return Scaffold(
              backgroundColor: bgColor,
              body: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF7C3AED)),
                    SizedBox(height: 14),
                    Text(
                      'Verifying administrator session...',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            );
          }

          if (!_isDemoMode && !widget.appState.isAdminAuthenticated) {
            return _buildAdminAuthScreen(ctx, isDark, isMobile);
          }

          final adminDisplayName = _isDemoMode
              ? 'Guest Evaluator (Demo)'
              : (widget.appState.adminName ??
                  widget.appState.adminUsername ??
                  'Admin');
          final adminUsername = _isDemoMode
              ? 'demo_guest'
              : (widget.appState.adminUsername ?? 'admin');
          final adminEmail = _isDemoMode
              ? 'demo@festivalbuddy.live'
              : (widget.appState.adminEmail ?? 'admin@festivalbuddy.live');
          final avatarInitial =
              adminDisplayName.isNotEmpty ? adminDisplayName[0].toUpperCase() : 'A';

          return Scaffold(
            backgroundColor: bgColor,
            appBar: _isDemoMode
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(44),
                    child: Container(
                      color: const Color(0xFF281C32),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFC928),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'DEMO MODE',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Interactive Read-Only Admin Preview',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              launchUrl(
                                Uri.parse('https://festivalbuddy.live/download/festivalbuddy.apk'),
                                mode: LaunchMode.externalApplication,
                              );
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF4ADE80),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            ),
                            icon: const Icon(Icons.android_rounded, size: 18),
                            label: const Text(
                              'Android APK',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : null,
            body: SafeArea(
              child: Stack(
                children: [
                  Row(
                    children: [
                      if (!isMobile) ...[
                        // Left Sidebar for Tablet / Desktop Navigation
                        NavigationRail(
                          backgroundColor:
                              isDark ? const Color(0xFF1E293B) : Colors.white,
                          extended: isDesktop,
                          selectedIndex: _selectedNavIndex,
                          onDestinationSelected: (idx) {
                            setState(() => _selectedNavIndex = idx);
                            if (idx == 6) {
                              _loadAdminEmails();
                            }
                          },
                          leading: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: buildFestivalBannerImage(
                                    FigmaAssets.buddyLogoDataUri,
                                    fit: BoxFit.contain,
                                    fallbackWidget: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF7C3AED),
                                            Color(0xFFFF2E93)
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.shield_rounded,
                                          color: Colors.white, size: 22),
                                    ),
                                  ),
                                ),
                                if (isDesktop) ...[
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Festival Buddy',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 16,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        'Enterprise Admin Console',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: currentTheme
                                              .colorScheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          trailing: Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: IconButton(
                                  tooltip: isDark
                                      ? 'Switch to Light Theme'
                                      : 'Switch to Dark Theme',
                                  icon: Icon(
                                    isDark
                                        ? Icons.light_mode_rounded
                                        : Icons.dark_mode_rounded,
                                    color: isDark
                                        ? Colors.amber
                                        : const Color(0xFF475569),
                                  ),
                                  onPressed: () =>
                                      setState(() => _isDarkMode = !_isDarkMode),
                                ),
                              ),
                            ),
                          ),
                          destinations: [
                            const NavigationRailDestination(
                              icon: Icon(Icons.dashboard_outlined),
                              selectedIcon: Icon(Icons.dashboard_rounded),
                              label: Text('Overview'),
                            ),
                            const NavigationRailDestination(
                              icon: Icon(Icons.festival_outlined),
                              selectedIcon: Icon(Icons.festival_rounded),
                              label: Text('Festival Control'),
                            ),
                            const NavigationRailDestination(
                              icon: Icon(Icons.verified_user_outlined),
                              selectedIcon: Icon(Icons.verified_user_rounded),
                              label: Text('Organizer Queue'),
                            ),
                            const NavigationRailDestination(
                              icon: Icon(Icons.campaign_outlined),
                              selectedIcon: Icon(Icons.campaign_rounded),
                              label: Text('Announcements'),
                            ),
                            const NavigationRailDestination(
                              icon: Icon(Icons.report_problem_outlined),
                              selectedIcon: Icon(Icons.report_problem_rounded),
                              label: Text('Visitor Reports'),
                            ),
                            const NavigationRailDestination(
                              icon: Icon(Icons.lock_clock_outlined),
                              selectedIcon: Icon(Icons.lock_clock_rounded),
                              label: Text('Audit Logs'),
                            ),
                            NavigationRailDestination(
                              icon: _unreadMailCount > 0
                                  ? Badge.count(
                                      count: _unreadMailCount,
                                      child: const Icon(
                                        Icons.mail_outline_rounded,
                                      ),
                                    )
                                  : const Icon(Icons.mail_outline_rounded),
                              selectedIcon: const Icon(Icons.mail_rounded),
                              label: const Text('Mail'),
                            ),
                            const NavigationRailDestination(
                              icon: Icon(Icons.person_outline_rounded),
                              selectedIcon: Icon(Icons.person_rounded),
                              label: Text('My Profile'),
                            ),
                          ],
                        ),
                        VerticalDivider(
                          thickness: 1,
                          width: 1,
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                      ],

                      // Main Admin Content Area
                      Expanded(
                        child: Column(
                          children: [
                            // Top Admin App Bar (Mobile: 3-line Animated Hamburger + Festival Buddy Home Logo; Desktop: Section Title)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isMobile ? 12 : 24,
                                vertical: isMobile ? 10 : 12,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B)
                                    : Colors.white,
                                border: Border(
                                  bottom: BorderSide(
                                    color: isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  if (isMobile) ...[
                                    _buildAnimatedHamburgerButton(isDark),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Tooltip(
                                        message: 'Go to Overview',
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            onTap: () {
                                              setState(
                                                  () => _selectedNavIndex = 0);
                                              _closeMobileMenu();
                                            },
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 4),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  SizedBox(
                                                    width: 30,
                                                    height: 30,
                                                    child:
                                                        buildFestivalBannerImage(
                                                      FigmaAssets
                                                          .buddyLogoDataUri,
                                                      fit: BoxFit.contain,
                                                      fallbackWidget: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .all(5),
                                                        decoration:
                                                            BoxDecoration(
                                                          gradient:
                                                              const LinearGradient(
                                                            colors: [
                                                              Color(0xFF7C3AED),
                                                              Color(0xFFFF2E93)
                                                            ],
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                        ),
                                                        child: const Icon(
                                                          Icons.shield_rounded,
                                                          color: Colors.white,
                                                          size: 18,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Flexible(
                                                    child: Text(
                                                      'Festival Buddy',
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        color: isDark
                                                            ? Colors.white
                                                            : const Color(
                                                                0xFF0F172A),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ] else
                                    Expanded(
                                      child: Text(
                                        _getSectionTitle(_selectedNavIndex),
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                  // Top-Right Clickable Logged-In User Profile Badge
                                  Tooltip(
                                    message: 'View & edit your admin profile',
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () {
                                          setState(() => _selectedNavIndex = 7);
                                          if (isMobile) _closeMobileMenu();
                                        },
                                        borderRadius: BorderRadius.circular(24),
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isMobile ? 8 : 12,
                                            vertical: isMobile ? 4 : 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: currentTheme
                                                .colorScheme.primary
                                                .withValues(
                                                    alpha: _selectedNavIndex == 7
                                                        ? (isDark ? 0.30 : 0.16)
                                                        : (isDark
                                                            ? 0.18
                                                            : 0.08)),
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            border: Border.all(
                                              color: currentTheme
                                                  .colorScheme.primary
                                                  .withValues(
                                                      alpha:
                                                          _selectedNavIndex == 7
                                                              ? 0.85
                                                              : 0.35),
                                              width: _selectedNavIndex == 7
                                                  ? 1.6
                                                  : 1.0,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              _buildSmallAdminAvatar(
                                                initial: avatarInitial,
                                                avatarBase64: widget
                                                    .appState.adminAvatarBase64,
                                                radius: isMobile ? 12 : 14,
                                                isDark: isDark,
                                              ),
                                              const SizedBox(width: 8),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    adminDisplayName,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize:
                                                          isMobile ? 11.5 : 12.5,
                                                      color: isDark
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF0F172A),
                                                    ),
                                                  ),
                                                  if (!isMobile)
                                                    Text(
                                                      isWide
                                                          ? '@$adminUsername • $adminEmail'
                                                          : '@$adminUsername',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        color: isDark
                                                            ? const Color(
                                                                0xFF94A3B8)
                                                            : const Color(
                                                                0xFF64748B),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              if (!isMobile) ...[
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons
                                                      .keyboard_arrow_right_rounded,
                                                  size: 16,
                                                  color: isDark
                                                      ? const Color(0xFF94A3B8)
                                                      : const Color(0xFF64748B),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: isMobile ? 4 : 10),
                                  if (isWide)
                                    OutlinedButton.icon(
                                      onPressed: _handleAdminLogout,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: isDark
                                            ? Colors.white
                                            : const Color(0xFF0F172A),
                                        side: BorderSide(
                                          color: isDark
                                              ? const Color(0xFF334155)
                                              : const Color(0xFFCBD5E1),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      icon: const Icon(Icons.logout_rounded,
                                          size: 16),
                                      label: const Text(
                                        'Log Out',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    )
                                  else
                                    IconButton(
                                      tooltip: 'Log Out',
                                      color: Colors.redAccent,
                                      icon: const Icon(Icons.logout_rounded),
                                      onPressed: _handleAdminLogout,
                                    ),
                                ],
                              ),
                            ),

                            // Selected Tab View
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.all(isMobile ? 14 : 24),
                                child: switch (_selectedNavIndex) {
                                  0 => _buildOverviewSection(ctx, isMobile),
                                  1 => _buildFestivalsSection(ctx, isMobile),
                                  2 => _buildOrganizersSection(ctx, isMobile),
                                  3 => _buildAnnouncementsSection(ctx, isMobile),
                                  4 => _buildReportsSection(ctx, isMobile),
                                  5 => _buildAuditLogsSection(ctx, isMobile),
                                  6 => _buildMailSection(ctx, isMobile),
                                  _ => _buildAdminProfileSection(ctx, isMobile),
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Animated Slide-Out Mobile Menu Bar Overlay
                  if (isMobile &&
                      (_isMobileMenuOpen ||
                          !_mobileMenuController.isDismissed))
                    _buildAnimatedMobileMenuOverlay(
                      ctx,
                      isDark: isDark,
                      adminDisplayName: adminDisplayName,
                      adminUsername: adminUsername,
                      avatarInitial: avatarInitial,
                    ),

                  // Floating AI Buddy Welcome Greeting (appears on login, disappears after waving)
                  if (_welcomeGreetingName != null)
                    Positioned(
                      left: isMobile ? 16 : null,
                      right: isMobile ? 16 : 28,
                      bottom: isMobile ? 16 : 28,
                      child: Align(
                        alignment: isMobile
                            ? Alignment.bottomCenter
                            : Alignment.bottomRight,
                        child: AiBuddyWelcomeGreeting(
                          key: ValueKey(_welcomeGreetingName),
                          userName: _welcomeGreetingName!,
                          isDark: isDark,
                          onDismissed: () {
                            if (mounted) {
                              setState(() => _welcomeGreetingName = null);
                            }
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAnimatedHamburgerButton(bool isDark) {
    final barColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);

    return Tooltip(
      message: _isMobileMenuOpen ? 'Close Menu' : 'Open Menu',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _toggleMobileMenu,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _isMobileMenuOpen
                  ? const Color(0xFF7C3AED).withValues(alpha: 0.14)
                  : bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isMobileMenuOpen
                    ? const Color(0xFF7C3AED)
                    : borderColor,
                width: 1.4,
              ),
            ),
            child: AnimatedBuilder(
              animation: _mobileMenuController,
              builder: (context, _) {
                final t = Curves.easeOutCubic.transform(
                    _mobileMenuController.value);
                final topShift = 6.0 * (1.0 - t);
                final bottomShift = -6.0 * (1.0 - t);
                final angle = t * 0.785398; // pi / 4
                final middleScale = (1.0 - t * 1.4).clamp(0.0, 1.0);

                Widget bar({double width = 20}) => Container(
                      width: width,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: _isMobileMenuOpen
                            ? const Color(0xFF7C3AED)
                            : barColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.translate(
                      offset: Offset(0, -topShift),
                      child: Transform.rotate(angle: angle, child: bar()),
                    ),
                    Opacity(
                      opacity: middleScale,
                      child: Transform.scale(
                        scaleX: middleScale,
                        child: bar(width: 16),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, -bottomShift),
                      child: Transform.rotate(angle: -angle, child: bar()),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedMobileMenuOverlay(
    BuildContext context, {
    required bool isDark,
    required String adminDisplayName,
    required String adminUsername,
    required String avatarInitial,
  }) {
    final pendingFestivals = widget.appState.pendingFestivals.length;
    final pendingOrganizers = widget.appState.adminOrganizersQueue
        .where((o) => o['isApproved'] != true)
        .length;

    final drawerBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final dividerColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final items = <({IconData icon, IconData selectedIcon, String label, int badge})>[
      (
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard_rounded,
        label: 'Overview',
        badge: 0,
      ),
      (
        icon: Icons.festival_outlined,
        selectedIcon: Icons.festival_rounded,
        label: 'Festival Control',
        badge: pendingFestivals,
      ),
      (
        icon: Icons.verified_user_outlined,
        selectedIcon: Icons.verified_user_rounded,
        label: 'Organizer Queue',
        badge: pendingOrganizers,
      ),
      (
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign_rounded,
        label: 'Announcements',
        badge: 0,
      ),
      (
        icon: Icons.report_problem_outlined,
        selectedIcon: Icons.report_problem_rounded,
        label: 'Visitor Reports',
        badge: 0,
      ),
      (
        icon: Icons.lock_clock_outlined,
        selectedIcon: Icons.lock_clock_rounded,
        label: 'Audit Logs',
        badge: 0,
      ),
      (
        icon: Icons.mail_outline_rounded,
        selectedIcon: Icons.mail_rounded,
        label: 'Mail',
        badge: _unreadMailCount,
      ),
      (
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        label: 'My Profile',
        badge: 0,
      ),
    ];

    final curvedAnim = CurvedAnimation(
      parent: _mobileMenuController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return Positioned.fill(
      child: Stack(
        children: [
          // Dim scrim backdrop
          GestureDetector(
            onTap: _closeMobileMenu,
            child: FadeTransition(
              opacity: curvedAnim,
              child: Container(
                color: Colors.black.withValues(alpha: 0.48),
              ),
            ),
          ),

          // Sliding Menu Panel
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-1.0, 0.0),
              end: Offset.zero,
            ).animate(curvedAnim),
            child: Container(
              width: 286,
              height: double.infinity,
              decoration: BoxDecoration(
                color: drawerBg,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 28,
                    offset: const Offset(6, 0),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Menu Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 12, 14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 38,
                          height: 38,
                          child: buildFestivalBannerImage(
                            FigmaAssets.buddyLogoDataUri,
                            fit: BoxFit.contain,
                            fallbackWidget: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF7C3AED),
                                    Color(0xFFFF2E93)
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.shield_rounded,
                                  color: Colors.white, size: 22),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Festival Buddy',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: primaryText,
                                ),
                              ),
                              const Text(
                                'Enterprise Admin Console',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF7C3AED),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close Menu',
                          icon: Icon(Icons.close_rounded, color: secondaryText),
                          onPressed: _closeMobileMenu,
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: dividerColor),

                  // Staggered Animated Menu Items
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      itemCount: items.length,
                      itemBuilder: (context, idx) {
                        final item = items[idx];
                        final selected = _selectedNavIndex == idx;
                        final itemStart = (idx * 0.06).clamp(0.0, 0.5);
                        final itemCurve = CurvedAnimation(
                          parent: _mobileMenuController,
                          curve: Interval(itemStart, 1.0,
                              curve: Curves.easeOutCubic),
                        );

                        return FadeTransition(
                          opacity: itemCurve,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(-0.18, 0),
                              end: Offset.zero,
                            ).animate(itemCurve),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Material(
                                color: selected
                                    ? const Color(0xFF7C3AED)
                                        .withValues(alpha: isDark ? 0.24 : 0.12)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    setState(() => _selectedNavIndex = idx);
                                    if (idx == 6) {
                                      _loadAdminEmails();
                                    }
                                    _closeMobileMenu();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 12),
                                    child: Row(
                                      children: [
                                        Icon(
                                          selected
                                              ? item.selectedIcon
                                              : item.icon,
                                          size: 21,
                                          color: selected
                                              ? const Color(0xFF7C3AED)
                                              : secondaryText,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(
                                            item.label,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: selected
                                                  ? const Color(0xFF7C3AED)
                                                  : primaryText,
                                            ),
                                          ),
                                        ),
                                        if (item.badge > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.amber
                                                  .withValues(alpha: 0.2),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${item.badge}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.amber,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  Divider(height: 1, color: dividerColor),

                  // Menu Footer: Clickable Admin Profile, Theme Switch, & Logout
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() => _selectedNavIndex = 7);
                              _closeMobileMenu();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 6),
                              child: Row(
                                children: [
                                  _buildSmallAdminAvatar(
                                    initial: avatarInitial,
                                    avatarBase64:
                                        widget.appState.adminAvatarBase64,
                                    radius: 18,
                                    isDark: isDark,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          adminDisplayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                            color: primaryText,
                                          ),
                                        ),
                                        Text(
                                          '@$adminUsername • Tap to view profile',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: secondaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded,
                                      size: 18, color: secondaryText),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    setState(() => _isDarkMode = !_isDarkMode),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: Icon(
                                  isDark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                  size: 17,
                                  color: isDark ? Colors.amber : secondaryText,
                                ),
                                label: Text(
                                  isDark ? 'Light Mode' : 'Dark Mode',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () {
                                  _closeMobileMenu();
                                  _handleAdminLogout();
                                },
                                style: FilledButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon:
                                    const Icon(Icons.logout_rounded, size: 17),
                                label: const Text(
                                  'Log Out',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminAuthScreen(
    BuildContext context,
    bool isDark,
    bool isMobile,
  ) {
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final cardBorder =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final bgColor =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: bgColor,
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.45),
            radius: 1.15,
            colors: isDark
                ? [
                    const Color(0xFF7C3AED).withValues(alpha: 0.18),
                    const Color(0xFF0F172A),
                  ]
                : [
                    const Color(0xFF7C3AED).withValues(alpha: 0.08),
                    const Color(0xFFF8FAFC),
                  ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Utility Row (never overlaps login card on mobile/landscape)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 16 : 24,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cardBorder),
                      ),
                      child: IconButton(
                        tooltip: isDark
                            ? 'Switch to Light Theme'
                            : 'Switch to Dark Theme',
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          color:
                              isDark ? Colors.amber : const Color(0xFF475569),
                        ),
                        onPressed: () =>
                            setState(() => _isDarkMode = !_isDarkMode),
                      ),
                    ),
                  ],
                ),
              ),

              // Centered Scrollable Login / Reset Form
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 16 : 24,
                      vertical: isMobile ? 12 : 24,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Branded Logo + Console Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: isMobile ? 40 : 44,
                                height: isMobile ? 40 : 44,
                                child: buildFestivalBannerImage(
                                  FigmaAssets.buddyLogoDataUri,
                                  fit: BoxFit.contain,
                                  fallbackWidget: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF7C3AED),
                                          Color(0xFFFF2E93)
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(Icons.shield_rounded,
                                        color: Colors.white, size: 24),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Festival Buddy',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: isMobile ? 20 : 22,
                                      color: primaryText,
                                    ),
                                  ),
                                  const Text(
                                    'Enterprise Admin Console',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF7C3AED),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(height: isMobile ? 18 : 24),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: KeyedSubtree(
                              key: ValueKey('$_isForgotPasswordMode'),
                              child: _isForgotPasswordMode
                                  ? _buildAdminForgotPasswordCard(
                                      context,
                                      isDark: isDark,
                                      isMobile: isMobile,
                                      cardBg: cardBg,
                                      cardBorder: cardBorder,
                                      primaryText: primaryText,
                                      secondaryText: secondaryText,
                                    )
                                  : _buildAdminLoginCard(
                                      context,
                                      isDark: isDark,
                                      isMobile: isMobile,
                                      cardBg: cardBg,
                                      cardBorder: cardBorder,
                                      primaryText: primaryText,
                                      secondaryText: secondaryText,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminAuthFeedbackBanner(bool isDark) {
    if (_authError == null && _authSuccessMessage == null) {
      return const SizedBox.shrink();
    }
    final isError = _authError != null;
    final color = isError ? Colors.redAccent : const Color(0xFF10B981);
    final message = _authError ?? _authSuccessMessage!;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: isError
                    ? (isDark ? Colors.red[200] : Colors.red[800])
                    : (isDark
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFF047857)),
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminLoginCard(
    BuildContext context, {
    required bool isDark,
    required bool isMobile,
    required Color cardBg,
    required Color cardBorder,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 20 : 28),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder, width: 1.4),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: Color(0xFF7C3AED),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Admin Log In',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sign in with your administrator username or email and password.',
            style: TextStyle(fontSize: 13, color: secondaryText, height: 1.4),
          ),
          const SizedBox(height: 18),
          _buildAdminAuthFeedbackBanner(isDark),
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _loginIdentifierCtrl,
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                  ],
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Username or Email',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _loginPasswordCtrl,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: (_) {
                    if (!_authLoading) _handleAdminLogin();
                  },
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 20,
                      ),
                      onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _forgotIdentifierCtrl.text =
                            _loginIdentifierCtrl.text.trim();
                        _forgotCodeSent = false;
                        _authError = null;
                        _authSuccessMessage = null;
                        _isForgotPasswordMode = true;
                      });
                    },
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _authLoading ? null : _handleAdminLogin,
                    child: _authLoading
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Signing in...',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ],
                          )
                        : const Text(
                            'Log In',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED).withValues(alpha: isDark ? 0.14 : 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.verified_user_outlined,
                    size: 15, color: Color(0xFF7C3AED)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Protected by Argon2id hashing & 5-attempt lockout',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: secondaryText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                launchUrl(
                  Uri.parse('https://festivalbuddy.live/download/festivalbuddy.apk'),
                  mode: LaunchMode.externalApplication,
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF16A34A),
                side: BorderSide(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.55),
                  width: 1.4,
                ),
                backgroundColor: const Color(0xFF16A34A).withValues(
                  alpha: isDark ? 0.14 : 0.07,
                ),
                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.android_rounded, size: 22),
              label: const Text(
                'Download Android App (.apk)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminForgotPasswordCard(
    BuildContext context, {
    required bool isDark,
    required bool isMobile,
    required Color cardBg,
    required Color cardBorder,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 20 : 28),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder, width: 1.4),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              setState(() {
                _authError = null;
                _authSuccessMessage = null;
                _forgotCodeSent = false;
                _isForgotPasswordMode = false;
              });
            },
            icon: const Icon(Icons.arrow_back_rounded, size: 17),
            label: const Text(
              'Back to Log in',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Reset Password',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Enter your registered admin username or email to receive a 6-digit password reset code.',
            style: TextStyle(fontSize: 13, color: secondaryText, height: 1.4),
          ),
          const SizedBox(height: 18),
          _buildAdminAuthFeedbackBanner(isDark),
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _forgotIdentifierCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                  ],
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Admin Username or Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                if (!_forgotCodeSent)
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _authLoading
                          ? null
                          : () async {
                              final identifier =
                                  _forgotIdentifierCtrl.text.trim();
                              if (identifier.isEmpty) {
                                setState(() {
                                  _authError =
                                      'Please enter your admin username or email.';
                                  _authSuccessMessage = null;
                                });
                                return;
                              }
                              setState(() {
                                _authLoading = true;
                                _authError = null;
                                _authSuccessMessage = null;
                              });
                              final err = await widget.appState
                                  .requestPasswordReset(identifier);
                              if (!mounted) return;
                              setState(() {
                                _authLoading = false;
                                if (err != null) {
                                  _forgotCodeSent = false;
                                  _authError = err;
                                } else {
                                  _forgotCodeSent = true;
                                  _authSuccessMessage =
                                      'A 6-digit reset code was sent for $identifier. Check your inbox (and spam folder).';
                                }
                              });
                            },
                      child: Text(
                        _authLoading
                            ? 'Sending reset code...'
                            : 'Send Reset Code',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                  )
                else ...[
                  TextField(
                    controller: _forgotCodeCtrl,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    decoration: const InputDecoration(
                      labelText: '6-Digit Reset Code',
                      prefixIcon: Icon(Icons.pin_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _forgotNewPasswordCtrl,
                    obscureText: _obscureNewPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'New Password (9+ chars, A-z & symbol)',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNewPassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          size: 19,
                        ),
                        onPressed: () => setState(
                            () => _obscureNewPassword = !_obscureNewPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _forgotConfirmPasswordCtrl,
                    obscureText: _obscureConfirmPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Repeat New Password',
                      prefixIcon: const Icon(Icons.lock_reset_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          size: 19,
                        ),
                        onPressed: () => setState(() =>
                            _obscureConfirmPassword =
                                !_obscureConfirmPassword),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _authLoading
                          ? null
                          : () async {
                              final identifier =
                                  _forgotIdentifierCtrl.text.trim();
                              final code = _forgotCodeCtrl.text.trim();
                              final newPass = _forgotNewPasswordCtrl.text;
                              final confirmPass =
                                  _forgotConfirmPasswordCtrl.text;
                              if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                                setState(() {
                                  _authError =
                                      'Please enter the 6-digit reset code sent to your email.';
                                  _authSuccessMessage = null;
                                });
                                return;
                              }
                              if (newPass.isEmpty || newPass != confirmPass) {
                                setState(() {
                                  _authError = 'Passwords must match.';
                                  _authSuccessMessage = null;
                                });
                                return;
                              }
                              final pwErr = _validateStrongPassword(newPass);
                              if (pwErr != null) {
                                setState(() {
                                  _authError = pwErr;
                                  _authSuccessMessage = null;
                                });
                                return;
                              }
                              setState(() {
                                _authLoading = true;
                                _authError = null;
                                _authSuccessMessage = null;
                              });
                              final err =
                                  await widget.appState.confirmPasswordReset(
                                email: identifier,
                                code: code,
                                newPassword: newPass,
                              );
                              if (!mounted) return;
                              if (err == null) {
                                TextInput.finishAutofillContext(
                                    shouldSave: true);
                              }
                              setState(() {
                                _authLoading = false;
                                if (err != null) {
                                  _authError = err;
                                } else {
                                  _loginIdentifierCtrl.text = identifier;
                                  _loginPasswordCtrl.clear();
                                  _forgotCodeCtrl.clear();
                                  _forgotNewPasswordCtrl.clear();
                                  _forgotConfirmPasswordCtrl.clear();
                                  _forgotCodeSent = false;
                                  _isForgotPasswordMode = false;
                                  _authSuccessMessage =
                                      'Password updated! Log in below with your new password.';
                                }
                              });
                            },
                      child: Text(
                        _authLoading
                            ? 'Resetting password...'
                            : 'Reset Password',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getSectionTitle(int index) {
    return switch (index) {
      0 => 'Executive Administration Overview',
      1 => 'Festival Management & Moderation',
      2 => 'Organizer Verification & Sign-up Queue',
      3 => 'Global System Announcements & In-App Popups',
      4 => 'SDG Anti-Greenwashing & Safety Reports',
      5 => 'Security & Compliance Audit Logs',
      6 => 'Support & Outbound Mail (festivalbuddy.live)',
      _ => 'Administrator Profile',
    };
  }

  Widget _buildSmallAdminAvatar({
    required String initial,
    required String? avatarBase64,
    required double radius,
    required bool isDark,
  }) {
    final Uint8List? avatarBytes = decodeBase64Cached(avatarBase64);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: const Color(0xFF7C3AED),
          backgroundImage: avatarBytes != null ? MemoryImage(avatarBytes) : null,
          child: avatarBytes == null
              ? Text(
                  initial,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: radius * 0.85,
                  ),
                )
              : null,
        ),
        Positioned(
          right: -1,
          bottom: -1,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SECTION 0: OVERVIEW METRICS
  // ===========================================================================
  Widget _buildOverviewSection(BuildContext context, bool isMobile) {
    final state = widget.appState;
    final isDark = _isDarkMode;
    final totalFestivals = state.allFestivals.length;
    final approvedFestivals = state.approvedFestivals.length;
    final pendingFestivals = state.pendingFestivals.length;
    final totalOrganizers = state.adminOrganizersQueue.length;
    final pendingOrganizers =
        state.adminOrganizersQueue.where((o) => o['isApproved'] != true).length;
    final totalReports = state.reports.length;

    Widget buildPendingOrgsCard() => Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color:
                  isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.notification_important_rounded,
                        color: Colors.amber, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pending Organizer Applications ($pendingOrganizers)',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Dutch Chamber of Commerce (KVK) and government ID checks awaiting administrator decision.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: () => setState(() => _selectedNavIndex = 2),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('Review Organizer Queue'),
                ),
              ],
            ),
          ),
        );

    Widget buildPendingEventsCard() => Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color:
                  isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_rounded,
                        color: Color(0xFF10B981), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pending Event Approvals ($pendingFestivals)',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Festivals ready for SDG verification, editing details, or administrative deletion.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: () => setState(() => _selectedNavIndex = 1),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('Manage Event Listings'),
                ),
              ],
            ),
          ),
        );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth;
              final spacing = isMobile ? 12.0 : 16.0;
              final cols = maxW >= 960
                  ? 4
                  : maxW >= 540
                      ? 2
                      : maxW >= 320
                          ? 2
                          : 1;
              final cardWidth = (maxW - spacing * (cols - 1)) / cols;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  _metricCard(
                    width: cardWidth,
                    compact: isMobile,
                    title: 'Total Festivals',
                    value: '$totalFestivals',
                    subtitle: '$approvedFestivals Live • $pendingFestivals Pending',
                    icon: Icons.celebration_rounded,
                    color: const Color(0xFF7C3AED),
                    isDark: isDark,
                    onTap: () => setState(() => _selectedNavIndex = 1),
                  ),
                  _metricCard(
                    width: cardWidth,
                    compact: isMobile,
                    title: 'Organizer Sign-ups',
                    value: '$totalOrganizers',
                    subtitle: '$pendingOrganizers Pending KVK',
                    icon: Icons.business_center_rounded,
                    color: const Color(0xFF0284C7),
                    isDark: isDark,
                    onTap: () => setState(() => _selectedNavIndex = 2),
                  ),
                  _metricCard(
                    width: cardWidth,
                    compact: isMobile,
                    title: 'Visitor Reports',
                    value: '$totalReports',
                    subtitle: 'Greenwashing & Water Audits',
                    icon: Icons.shield_outlined,
                    color: const Color(0xFFFF2E93),
                    isDark: isDark,
                    onTap: () => setState(() => _selectedNavIndex = 4),
                  ),
                  _metricCard(
                    width: cardWidth,
                    compact: isMobile,
                    title: 'Security Audits',
                    value: '${state.auditLogs.length}',
                    subtitle: '100% Immutable Log Record',
                    icon: Icons.policy_rounded,
                    color: const Color(0xFF10B981),
                    isDark: isDark,
                    onTap: () => setState(() => _selectedNavIndex = 5),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            'Quick Action Control Center',
            style: TextStyle(
              fontSize: isMobile ? 16 : 18,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          if (isMobile) ...[
            buildPendingOrgsCard(),
            const SizedBox(height: 12),
            buildPendingEventsCard(),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: buildPendingOrgsCard()),
                const SizedBox(width: 16),
                Expanded(child: buildPendingEventsCard()),
              ],
            ),
          const SizedBox(height: 16),
          Card(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: const Color(0xFF16A34A).withValues(alpha: 0.40),
                width: 1.4,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(isMobile ? 16 : 20),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: const Color(0xFF16A34A).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.android_rounded,
                                color: Color(0xFF16A34A),
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Festival Buddy Mobile App',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Open on iPhone (Add to Home Screen) or download Android APK.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  launchUrl(
                                    Uri.parse('https://festivalbuddy.live/app'),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFB52B82),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.phone_iphone_rounded, size: 17),
                                label: const Text(
                                  'iPhone App',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  launchUrl(
                                    Uri.parse('https://festivalbuddy.live/download/festivalbuddy.apk'),
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF16A34A),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                icon: const Icon(Icons.download_rounded, size: 17),
                                label: const Text(
                                  'Android APK',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.android_rounded,
                      color: Color(0xFF16A34A),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Festival Buddy Mobile App (iPhone PWA & Android)',
                          style: TextStyle(
                            fontSize: isMobile ? 14 : 15,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Open the mobile web app on iPhone (Safari → Add to Home Screen) or download the Android APK.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white60 : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          launchUrl(
                            Uri.parse('https://festivalbuddy.live/app'),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFB52B82),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        ),
                        icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                        label: const Text(
                          'iPhone Web App',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          launchUrl(
                            Uri.parse('https://festivalbuddy.live/download/festivalbuddy.apk'),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        ),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text(
                          'Android APK',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCard({
    required double width,
    required bool compact,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: color.withValues(alpha: 0.05),
        child: Container(
          width: width,
          padding: EdgeInsets.all(compact ? 14 : 20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 12 : 13,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: EdgeInsets.all(compact ? 6 : 8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: compact ? 16 : 18),
                  ),
                ],
              ),
              SizedBox(height: compact ? 8 : 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: compact ? 24 : 28,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    'Go to section',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 12, color: color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION 1: FESTIVALS MANAGEMENT (EDIT, DELETE, APPROVE)
  // ===========================================================================
  Widget _buildFestivalsSection(BuildContext context, bool isMobile) {
    final festivals = widget.appState.allFestivals.where((f) {
      if (_festivalSearchQuery.isEmpty) return true;
      final q = _festivalSearchQuery.toLowerCase();
      return f.name.toLowerCase().contains(q) ||
          f.city.toLowerCase().contains(q) ||
          f.organizerName.toLowerCase().contains(q);
    }).toList();

    final searchField = TextField(
      decoration: InputDecoration(
        hintText: 'Search festival by name, city, or organizer...',
        prefixIcon: const Icon(Icons.search_rounded),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onChanged: (val) => setState(() => _festivalSearchQuery = val),
    );

    final addButton = FilledButton.icon(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: () => _openFestivalEditor(context, null),
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add Festival'),
    );

    final viewToggle = SegmentedButton<bool>(
      segments: const [
        ButtonSegment<bool>(
          value: false,
          icon: Icon(Icons.view_list_rounded, size: 17),
          label: Text('List'),
        ),
        ButtonSegment<bool>(
          value: true,
          icon: Icon(Icons.calendar_month_rounded, size: 17),
          label: Text('Calendar'),
        ),
      ],
      selected: {_festivalsCalendarView},
      onSelectionChanged: (selected) {
        setState(() => _festivalsCalendarView = selected.first);
      },
    );

    return Column(
      children: [
        // Search & Filter Toolbar
        if (isMobile) ...[
          searchField,
          const SizedBox(height: 10),
          Row(
            children: [
              viewToggle,
              const SizedBox(width: 10),
              Expanded(child: addButton),
            ],
          ),
        ] else
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 12),
              viewToggle,
              const SizedBox(width: 12),
              addButton,
            ],
          ),
        SizedBox(height: isMobile ? 12 : 16),

        // Festival Management List or Calendar View
        Expanded(
          child: _festivalsCalendarView
              ? _buildFestivalsCalendarView(context, festivals, isMobile)
              : Card(
            child: festivals.isEmpty
                ? const Center(child: Text('No festivals found matching your search.'))
                : ListView.separated(
                    itemCount: festivals.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final fest = festivals[idx];
                      final thumb = ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: fest.bannerImagePath != null
                              ? buildFestivalBannerImage(
                                  fest.bannerImagePath,
                                  fallbackWidget: Container(
                                    color: fest.primaryColor.withValues(alpha: 0.2),
                                    child: Icon(fest.coverIcon, color: fest.primaryColor),
                                  ),
                                )
                              : Container(
                                  color: fest.primaryColor.withValues(alpha: 0.2),
                                  child: Icon(fest.coverIcon, color: fest.primaryColor),
                                ),
                        ),
                      );
                      final statusBadge = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (fest.isApprovedByAdmin
                                  ? const Color(0xFF10B981)
                                  : Colors.amber)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          fest.isApprovedByAdmin
                              ? 'Live on Discovery'
                              : 'Pending Approval',
                          style: TextStyle(
                            color: fest.isApprovedByAdmin
                                ? const Color(0xFF10B981)
                                : Colors.amber,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );

                      if (isMobile) {
                        return Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  thumb,
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              fest.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                              ),
                                            ),
                                            statusBadge,
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${fest.city} • ${fest.dates} • €${fest.priceEur.toStringAsFixed(0)}',
                                          style: const TextStyle(fontSize: 12.5),
                                        ),
                                        Text(
                                          'Organizer: ${fest.organizerName}',
                                          style: const TextStyle(
                                              fontSize: 12, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (!fest.isApprovedByAdmin)
                                    FilledButton.tonalIcon(
                                      style: FilledButton.styleFrom(
                                        foregroundColor: const Color(0xFF10B981),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 16),
                                      label: const Text('Approve'),
                                      onPressed: () {
                                        widget.appState.approveFestival(fest.id);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'Approved "${fest.name}" for public listing!'),
                                          ),
                                        );
                                      },
                                    ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: const Icon(Icons.edit_outlined, size: 16),
                                    label: const Text('Edit'),
                                    onPressed: () =>
                                        _openFestivalEditor(context, fest),
                                  ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.redAccent,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: const Icon(Icons.delete_outline_rounded,
                                        size: 16),
                                    label: const Text('Delete'),
                                    onPressed: () =>
                                        _confirmDeleteFestival(context, fest),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        leading: thumb,
                        title: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              fest.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            statusBadge,
                          ],
                        ),
                        subtitle: Text(
                          '${fest.city} • ${fest.dates} • €${fest.priceEur.toStringAsFixed(0)} • Organizer: ${fest.organizerName}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!fest.isApprovedByAdmin)
                              IconButton(
                                tooltip: 'Approve Event for Discovery',
                                icon: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981)),
                                onPressed: () {
                                  widget.appState.approveFestival(fest.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Approved "${fest.name}" for public listing!')),
                                  );
                                },
                              ),
                            IconButton(
                              tooltip: 'Edit Event Details',
                              icon: const Icon(Icons.edit_outlined, color: Colors.blueAccent),
                              onPressed: () => _openFestivalEditor(context, fest),
                            ),
                            IconButton(
                              tooltip: 'Delete / Remove Event',
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                              onPressed: () => _confirmDeleteFestival(context, fest),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildFestivalsCalendarView(
    BuildContext context,
    List<Festival> festivals,
    bool isMobile,
  ) {
    final isDark = _isDarkMode;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    const accent = Color(0xFF7C3AED);

    final focusMonth =
        DateTime(_calendarFocusMonth.year, _calendarFocusMonth.month, 1);
    final firstWeekdayOffset = focusMonth.weekday - 1; // Mon = 0 .. Sun = 6
    final daysInMonth =
        FestivalDateUtils.daysInMonth(focusMonth.year, focusMonth.month);
    final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;
    final today = FestivalDateUtils.dateOnly(DateTime.now());
    final selectedDay = _calendarSelectedDay != null
        ? FestivalDateUtils.dateOnly(_calendarSelectedDay!)
        : today;

    final selectedDayFestivals = festivals
        .where((f) => FestivalDateUtils.coversDate(f.dates, selectedDay))
        .toList();

    final years = <int>{
      for (int y = DateTime.now().year - 1; y <= DateTime.now().year + 5; y++) y,
      focusMonth.year,
    }.toList()
      ..sort();

    Widget buildDayAgendaCard() => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.event_available_rounded,
                        color: accent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        FestivalDateUtils.formatDateRange(selectedDay),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  selectedDayFestivals.isEmpty
                      ? 'No festivals scheduled on this date.'
                      : '${selectedDayFestivals.length} festival(s) active on this date:',
                  style: TextStyle(fontSize: 12.5, color: secondaryText),
                ),
                const SizedBox(height: 12),
                if (selectedDayFestivals.isNotEmpty)
                  ...selectedDayFestivals.map((f) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.14 : 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 36,
                            decoration: BoxDecoration(
                              color: f.primaryColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${f.city} • ${f.dates}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Event',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _openFestivalEditor(context, f),
                          ),
                        ],
                      ),
                    );
                  }),
                OutlinedButton.icon(
                  onPressed: () => _openFestivalEditor(
                    context,
                    null,
                    initialDate: selectedDay,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(
                    'Add Festival on ${FestivalDateUtils.formatDateRange(selectedDay)}',
                  ),
                ),
              ],
            ),
          ),
        );

    Widget buildCalendarGridCard() => Card(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Calendar Header: Month Prev / Title / Year / Today / Next
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Previous Month',
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => setState(() {
                            _calendarFocusMonth = DateTime(
                              focusMonth.year,
                              focusMonth.month - 1,
                              1,
                            );
                          }),
                        ),
                        Text(
                          '${FestivalDateUtils.fullMonths[focusMonth.month - 1]} ${focusMonth.year}',
                          style: TextStyle(
                            fontSize: isMobile ? 16 : 18,
                            fontWeight: FontWeight.w800,
                            color: primaryText,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next Month',
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () => setState(() {
                            _calendarFocusMonth = DateTime(
                              focusMonth.year,
                              focusMonth.month + 1,
                              1,
                            );
                          }),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 96,
                          child: DropdownButtonFormField<int>(
                            initialValue: focusMonth.year,
                            isDense: true,
                            decoration: const InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            items: years
                                .map((y) => DropdownMenuItem<int>(
                                      value: y,
                                      child: Text('$y'),
                                    ))
                                .toList(),
                            onChanged: (y) {
                              if (y != null) {
                                setState(() {
                                  _calendarFocusMonth =
                                      DateTime(y, focusMonth.month, 1);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            _calendarFocusMonth =
                                DateTime(today.year, today.month, 1);
                            _calendarSelectedDay = today;
                          }),
                          child: const Text('Today'),
                        ),
                      ],
                    ),
                  ],
                ),

                // Quick Jump to Scheduled Festivals
                if (festivals.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text(
                          'Jump to event: ',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: secondaryText,
                          ),
                        ),
                        ...festivals.map((f) {
                          final parsed = FestivalDateUtils.parseDateRange(f.dates);
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              avatar: CircleAvatar(
                                backgroundColor: f.primaryColor,
                                radius: 5,
                              ),
                              label: Text(
                                '${f.name} (${f.dates})',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onPressed: () => setState(() {
                                _calendarFocusMonth = DateTime(
                                  parsed.start.year,
                                  parsed.start.month,
                                  1,
                                );
                                _calendarSelectedDay = parsed.start;
                              }),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Weekday Labels (Mon .. Sun)
                Row(
                  children: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                      .map(
                        (d) => Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              d,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF7C3AED),
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 4),

                // Monthly Calendar Grid
                Expanded(
                  child: GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: isMobile ? 0.85 : 1.22,
                    ),
                    itemCount: totalCells,
                    itemBuilder: (ctx, idx) {
                      final dayNum = idx - firstWeekdayOffset + 1;
                      if (dayNum < 1 || dayNum > daysInMonth) {
                        return Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.02)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        );
                      }

                      final cellDate = DateTime(
                        focusMonth.year,
                        focusMonth.month,
                        dayNum,
                      );
                      final isToday = cellDate == today;
                      final isSelected = cellDate == selectedDay;
                      final dayEvents = festivals
                          .where((f) => FestivalDateUtils.coversDate(f.dates, cellDate))
                          .toList();

                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () =>
                            setState(() => _calendarSelectedDay = cellDate),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? accent.withValues(alpha: isDark ? 0.24 : 0.10)
                                : (isDark
                                    ? const Color(0xFF0F172A)
                                    : Colors.white),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? accent
                                  : isToday
                                      ? const Color(0xFF10B981)
                                      : borderColor,
                              width: (isSelected || isToday) ? 1.6 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '$dayNum',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: (isToday || isSelected)
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isToday
                                          ? const Color(0xFF10B981)
                                          : primaryText,
                                    ),
                                  ),
                                  if (dayEvents.isNotEmpty)
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: dayEvents.first.primaryColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              if (!isMobile)
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      ...dayEvents.take(2).map((ev) {
                                        return InkWell(
                                          onTap: () => _openFestivalEditor(context, ev),
                                          child: Container(
                                            margin: const EdgeInsets.only(bottom: 2),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: ev.primaryColor
                                                  .withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              ev.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: primaryText,
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                      if (dayEvents.length > 2)
                                        Text(
                                          '+${dayEvents.length - 2} more',
                                          style: TextStyle(
                                            fontSize: 9,
                                            color: secondaryText,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );

    if (isMobile) {
      return Column(
        children: [
          Expanded(child: buildCalendarGridCard()),
          const SizedBox(height: 10),
          SizedBox(
            height: 210,
            child: SingleChildScrollView(child: buildDayAgendaCard()),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: buildCalendarGridCard()),
        const SizedBox(width: 16),
        SizedBox(
          width: 330,
          child: SingleChildScrollView(child: buildDayAgendaCard()),
        ),
      ],
    );
  }

  void _confirmDeleteFestival(BuildContext context, Festival festival) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Theme(
        data: _buildAdminTheme(_isDarkMode),
        child: AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Confirm Event Deletion'),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently remove "${festival.name}" from Festival Buddy?\n\nThis will remove the event from public discovery and delete it from the SQLite database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.appState.deleteFestival(festival.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Permanently removed "${festival.name}".')),
              );
            },
            child: const Text('Delete Event'),
          ),
        ],
      ),
      ),
    );
  }

  void _openFestivalEditor(
    BuildContext context,
    Festival? festival, {
    DateTime? initialDate,
  }) {
    final isNew = festival == null;
    final nameCtrl = TextEditingController(text: festival?.name ?? '');
    final taglineCtrl = TextEditingController(text: festival?.tagline ?? '');
    final cityCtrl = TextEditingController(text: festival?.city ?? 'Eindhoven, NL');
    final venueCtrl = TextEditingController(text: festival?.venueAddress ?? 'Strijp-S, Eindhoven');

    final defaultStart = FestivalDateUtils.dateOnly(
      initialDate ?? DateTime.now().add(const Duration(days: 30)),
    );
    final initialRange = festival != null
        ? FestivalDateUtils.parseDateRange(festival.dates)
        : (start: defaultStart, end: defaultStart.add(const Duration(days: 1)));
    DateTime selectedStart = initialRange.start;
    DateTime selectedEnd = initialRange.end;
    DateTime pickerMonth = DateTime(selectedStart.year, selectedStart.month, 1);
    bool selectingEnd = false;

    final priceCtrl = TextEditingController(text: (festival?.priceEur ?? 65.0).toStringAsFixed(0));
    final capacityCtrl = TextEditingController(text: (festival?.capacity ?? 5000).toString());
    final distanceCtrl = TextEditingController(text: (festival?.distanceKm ?? 25).toString());

    bool water = festival?.ecoCommitments.freeDrinkingWater ?? true;
    bool firstAid = festival?.ecoCommitments.firstAidAndQuietZone ?? true;
    bool transit = festival?.ecoCommitments.publicTransportIncluded ?? true;
    bool cups = festival?.ecoCommitments.reusableCupsOnly ?? true;

    String? editedBannerPath = festival?.bannerImagePath;
    bool isPickingBanner = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isDark = _isDarkMode;
          final isNarrowDialog = MediaQuery.of(ctx).size.width < 600;
          final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
          final secondaryText =
              isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
          final borderColor =
              isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
          const accent = Color(0xFF7C3AED);

          final firstOffset = pickerMonth.weekday - 1;
          final daysInPickerMonth =
              FestivalDateUtils.daysInMonth(pickerMonth.year, pickerMonth.month);
          final pickerCells = ((firstOffset + daysInPickerMonth + 6) ~/ 7) * 7;
          final pickerYears = <int>{
            for (int y = DateTime.now().year - 1;
                y <= DateTime.now().year + 5;
                y++)
              y,
            pickerMonth.year,
            selectedStart.year,
          }.toList()
            ..sort();

          Widget buildCalendarDatePickerBox() => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_month_rounded,
                            size: 18, color: accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Festival Dates: ${FestivalDateUtils.formatDateRange(selectedStart, selectedEnd)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: primaryText,
                                ),
                              ),
                              Text(
                                selectingEnd
                                    ? 'Tap an end date (or tap the same date for 1 day)'
                                    : 'Tap a start date on the calendar below',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => setDialogState(() {
                            selectedEnd = selectedStart;
                            selectingEnd = false;
                          }),
                          child: const Text('Single Day'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: () => setDialogState(() {
                            pickerMonth = DateTime(
                                pickerMonth.year, pickerMonth.month - 1, 1);
                          }),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              FestivalDateUtils
                                  .fullMonths[pickerMonth.month - 1],
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(width: 8),
                            DropdownButton<int>(
                              value: pickerMonth.year,
                              underline: const SizedBox.shrink(),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: primaryText,
                              ),
                              items: pickerYears
                                  .map((y) => DropdownMenuItem<int>(
                                        value: y,
                                        child: Text('$y'),
                                      ))
                                  .toList(),
                              onChanged: (y) {
                                if (y != null) {
                                  setDialogState(() {
                                    pickerMonth =
                                        DateTime(y, pickerMonth.month, 1);
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: () => setDialogState(() {
                            pickerMonth = DateTime(
                                pickerMonth.year, pickerMonth.month + 1, 1);
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children:
                          const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                              .map(
                                (d) => Expanded(
                                  child: Text(
                                    d,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: secondaryText,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 4,
                        crossAxisSpacing: 4,
                        childAspectRatio: 1.25,
                      ),
                      itemCount: pickerCells,
                      itemBuilder: (ctx, i) {
                        final dayNum = i - firstOffset + 1;
                        if (dayNum < 1 || dayNum > daysInPickerMonth) {
                          return const SizedBox.shrink();
                        }
                        final day = DateTime(
                            pickerMonth.year, pickerMonth.month, dayNum);
                        final isStart = day == selectedStart;
                        final isEnd = day == selectedEnd;
                        final inRange =
                            !day.isBefore(selectedStart) &&
                            !day.isAfter(selectedEnd);

                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setDialogState(() {
                            if (!selectingEnd || day.isBefore(selectedStart)) {
                              selectedStart = day;
                              selectedEnd = day;
                              selectingEnd = true;
                            } else {
                              selectedEnd = day;
                              selectingEnd = false;
                            }
                          }),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: (isStart || isEnd)
                                  ? accent
                                  : inRange
                                      ? accent.withValues(alpha: 0.18)
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$dayNum',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: (isStart || isEnd)
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: (isStart || isEnd)
                                    ? Colors.white
                                    : primaryText,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );

          return Theme(
            data: _buildAdminTheme(isDark),
            child: AlertDialog(
              insetPadding: EdgeInsets.symmetric(
                horizontal: isNarrowDialog ? 12 : 32,
                vertical: 20,
              ),
              contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              title: Text(
                isNew ? 'Create New Festival Listing' : 'Edit Festival: ${festival.name}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              content: SizedBox(
                width: (MediaQuery.of(ctx).size.width - 48).clamp(300.0, 720.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Festival Banner Preview + Change / Upload Image Controls
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 170,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF1F5F9),
                            border: Border.all(color: borderColor),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: editedBannerPath != null && editedBannerPath!.isNotEmpty
                              ? buildFestivalBannerImage(editedBannerPath, fit: BoxFit.cover)
                              : Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.image_outlined, size: 36, color: secondaryText),
                                      const SizedBox(height: 6),
                                      Text(
                                        'No banner image selected',
                                        style: TextStyle(fontSize: 12.5, color: secondaryText),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: isPickingBanner
                                ? null
                                : () async {
                                    setDialogState(() => isPickingBanner = true);
                                    try {
                                      final picked = await ImagePicker().pickImage(
                                        source: ImageSource.gallery,
                                        maxWidth: 1200,
                                        maxHeight: 800,
                                        imageQuality: 78,
                                      );
                                      if (picked != null) {
                                        final bytes = await picked.readAsBytes();
                                        final dataUri =
                                            'data:image/jpeg;base64,${base64Encode(bytes)}';
                                        setDialogState(() {
                                          editedBannerPath = dataUri;
                                        });
                                      }
                                    } catch (_) {} finally {
                                      setDialogState(() => isPickingBanner = false);
                                    }
                                  },
                            icon: isPickingBanner
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.upload_rounded, size: 18),
                            label: Text(
                              editedBannerPath != null && editedBannerPath!.isNotEmpty
                                  ? 'Change Banner Image'
                                  : 'Upload Banner Image',
                            ),
                          ),
                          if (editedBannerPath != null && editedBannerPath!.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            TextButton.icon(
                              onPressed: () => setDialogState(() => editedBannerPath = null),
                              icon: const Icon(Icons.delete_outline_rounded, size: 18),
                              label: const Text('Remove'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Festival Name *',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: taglineCtrl,
                        minLines: 1,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Tagline / Short Pitch',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: cityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'City *',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 14),
                      buildCalendarDatePickerBox(),
                      const SizedBox(height: 14),
                      TextField(
                        controller: venueCtrl,
                        minLines: 1,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Venue Address',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (isNarrowDialog) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: priceCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Price (€)'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: capacityCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Capacity'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: distanceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Distance (km)'),
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: priceCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Ticket Price (€)'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: capacityCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Capacity'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: distanceCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Distance (km)'),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 16),
                      const Text('SDG Sustainability Commitments:', style: TextStyle(fontWeight: FontWeight.bold)),
                      CheckboxListTile(
                        dense: true,
                        title: const Text('Free drinking water refill stations (SDG 3)'),
                        value: water,
                        onChanged: (v) => setDialogState(() => water = v ?? false),
                      ),
                      CheckboxListTile(
                        dense: true,
                        title: const Text('First Aid tents & Quiet zone (SDG 3)'),
                        value: firstAid,
                        onChanged: (v) => setDialogState(() => firstAid = v ?? false),
                      ),
                      CheckboxListTile(
                        dense: true,
                        title: const Text('100% Circular reusable cups (SDG 12)'),
                        value: cups,
                        onChanged: (v) => setDialogState(() => cups = v ?? false),
                      ),
                      CheckboxListTile(
                        dense: true,
                        title: const Text('Public transit discount / shuttle included (SDG 11)'),
                        value: transit,
                        onChanged: (v) => setDialogState(() => transit = v ?? false),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final eco = EcoCommitments(
                      freeDrinkingWater: water,
                      firstAidAndQuietZone: firstAid,
                      publicTransportIncluded: transit,
                      bicycleParking: true,
                      reusableCupsOnly: cups,
                      recyclingStations: true,
                      renewableEnergy: true,
                      safeSpaceStewards: true,
                      localEcoPartners: true,
                    );
                    final formattedDates = FestivalDateUtils.formatDateRange(
                      selectedStart,
                      selectedEnd,
                    );

                    if (isNew) {
                      widget.appState.createFestivalListing(
                        name: nameCtrl.text.trim(),
                        tagline: taglineCtrl.text.trim(),
                        dates: formattedDates,
                        city: cityCtrl.text.trim(),
                        venueAddress: venueCtrl.text.trim(),
                        distanceKm: int.tryParse(distanceCtrl.text) ?? 25,
                        priceEur: double.tryParse(priceCtrl.text) ?? 65.0,
                        genres: ['Electronic & Techno', 'Live Music'],
                        howToGetThere: 'Direct transit access.',
                        publicTransportInfo: 'City trains & buses.',
                        festivalTransportOffer: 'Green shuttle available.',
                        bannerImagePath: editedBannerPath,
                        ecoCommitments: eco,
                      );
                    } else {
                      widget.appState.updateFestivalDetails(
                        festivalId: festival.id,
                        name: nameCtrl.text.trim(),
                        tagline: taglineCtrl.text.trim(),
                        city: cityCtrl.text.trim(),
                        venueAddress: venueCtrl.text.trim(),
                        dates: formattedDates,
                        priceEur: double.tryParse(priceCtrl.text),
                        capacity: int.tryParse(capacityCtrl.text),
                        distanceKm: int.tryParse(distanceCtrl.text),
                        bannerImagePath: editedBannerPath,
                        ecoCommitments: eco,
                      );
                    }
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(isNew ? 'Festival created successfully!' : 'Festival updated!')),
                    );
                  },
                  child: Text(isNew ? 'Create Festival' : 'Save Changes'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // SECTION 2: ORGANIZER VERIFICATION & SIGN-UP QUEUE
  // ===========================================================================
  Widget _buildOrganizersSection(BuildContext context, bool isMobile) {
    final allOrganizers = widget.appState.adminOrganizersQueue;
    final filtered = allOrganizers.where((o) {
      if (_organizerFilter == 'Pending') return o['isApproved'] != true;
      if (_organizerFilter == 'Approved') return o['isApproved'] == true;
      return true;
    }).toList();

    final filterControl = SegmentedButton<String>(
      segments: [
        ButtonSegment(
          value: 'All',
          label: Text(isMobile ? 'All' : 'All Organizers'),
        ),
        ButtonSegment(
          value: 'Pending',
          label: Text(isMobile ? 'Pending' : 'Pending Review'),
        ),
        const ButtonSegment(value: 'Approved', label: Text('Approved')),
      ],
      selected: {_organizerFilter},
      onSelectionChanged: (val) => setState(() => _organizerFilter = val.first),
    );

    final countLabel = Text(
      'Showing ${filtered.length} organizer accounts',
      style: const TextStyle(fontSize: 13, color: Colors.grey),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filter Tabs
        if (isMobile) ...[
          SizedBox(width: double.infinity, child: filterControl),
          const SizedBox(height: 8),
          countLabel,
        ] else
          Row(
            children: [
              filterControl,
              const Spacer(),
              countLabel,
            ],
          ),
        SizedBox(height: isMobile ? 12 : 16),

        // Organizers List
        Expanded(
          child: Card(
            child: filtered.isEmpty
                ? const Center(child: Text('No organizers found for this filter.'))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final org = filtered[idx];
                      final isApproved = org['isApproved'] == true;
                      final email = org['email'] as String? ?? 'N/A';
                      final company = org['companyName'] as String? ?? org['name'] as String? ?? 'Company';
                      final kvk = org['kvkNumber'] as String? ?? 'N/A';
                      final govId = org['govIdType'] as String? ?? 'Dutch Passport';
                      final docNum = org['govIdNumber'] as String? ?? 'DOC-XXXXXX';
                      final status = org['status'] as String? ?? (isApproved ? 'Approved' : 'Pending');

                      final avatar = CircleAvatar(
                        backgroundColor: isApproved ? const Color(0xFF10B981) : Colors.amber,
                        child: Icon(
                          isApproved ? Icons.verified_user_rounded : Icons.pending_actions_rounded,
                          color: Colors.white,
                        ),
                      );
                      final statusChip = Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: (isApproved ? const Color(0xFF10B981) : Colors.amber).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            color: isApproved ? const Color(0xFF10B981) : Colors.amber,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                      final subtitleText = Text(
                        'Email: $email\nKVK Registration: $kvk • ID: $govId ($docNum)\nAddress: ${org["businessAddress"] ?? "Netherlands"} • Phone: ${org["phone"] ?? "N/A"}',
                        style: const TextStyle(fontSize: 12.5, height: 1.4),
                      );
                      final actionButtons = Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!isApproved) ...[
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.check_rounded, size: 16),
                              label: const Text('Approve'),
                              onPressed: () {
                                widget.appState.setOrganizerApproval(email, approved: true);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Approved organizer account for $company!')),
                                );
                              },
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.delete_outline_rounded, size: 16),
                              label: const Text('Reject & Delete'),
                              onPressed: () {
                                widget.appState.setOrganizerApproval(email, approved: false, note: 'Rejected and Deleted');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Rejected and deleted application for $email.')),
                                );
                              },
                            ),
                          ] else
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.delete_outline_rounded, size: 16),
                              label: const Text('Delete Account'),
                              onPressed: () {
                                widget.appState.setOrganizerApproval(email, approved: false, note: 'Account Deleted by Admin');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Deleted organizer account for $company.')),
                                );
                              },
                            ),
                        ],
                      );

                      if (isMobile) {
                        return Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  avatar,
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          company,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                        statusChip,
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              subtitleText,
                              const SizedBox(height: 10),
                              actionButtons,
                            ],
                          ),
                        );
                      }

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        leading: avatar,
                        title: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(company, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            statusChip,
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: subtitleText,
                        ),
                        trailing: actionButtons,
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SECTION 3: SYSTEM ANNOUNCEMENTS (ONE-TIME IN-APP POPUP TO ALL USERS)
  // ===========================================================================
  Widget _buildAnnouncementsSection(BuildContext context, bool isMobile) {
    final announcements = widget.appState.systemAnnouncements;

    const headerInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'In-App Global Announcements & Popups',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 4),
        Text(
          'Announcements published here trigger a 1-time modal popup when any visitor or organizer opens the app. Once closed by the user, it automatically dismisses.',
          style: TextStyle(fontSize: 12.5, color: Colors.grey),
        ),
      ],
    );

    final postButton = FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFFF2E93),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: () => _openCreateAnnouncementDialog(context),
      icon: const Icon(Icons.campaign_rounded),
      label: const Text('Post New Announcement'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile) ...[
          headerInfo,
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: postButton),
        ] else
          Row(
            children: [
              const Expanded(child: headerInfo),
              const SizedBox(width: 16),
              postButton,
            ],
          ),
        SizedBox(height: isMobile ? 14 : 18),
        Expanded(
          child: Card(
            child: announcements.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.campaign_outlined, size: 48, color: Colors.grey),
                          SizedBox(height: 12),
                          Text(
                            'No announcements currently active.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Post an announcement above to broadcast updates or maintenance alerts to all users.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: announcements.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final ann = announcements[idx];
                      return ListTile(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 14 : 20,
                          vertical: isMobile ? 10 : 14,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF2E93).withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.campaign_rounded, color: Color(0xFFFF2E93), size: 24),
                        ),
                        title: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(ann.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                ann.category,
                                style: const TextStyle(
                                  color: Color(0xFF7C3AED),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${ann.message}\nPublished: ${ann.createdAt.toString().split(".")[0]}',
                            style: const TextStyle(fontSize: 12.5, height: 1.4),
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete Announcement',
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                          onPressed: () {
                            widget.appState.deleteAdminAnnouncement(ann.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Announcement "${ann.title}" removed.')),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  void _openCreateAnnouncementDialog(BuildContext context) {
    final titleCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    String category = 'Maintenance Break';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isNarrowDialog = MediaQuery.of(ctx).size.width < 600;
          return AlertDialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: isNarrowDialog ? 16 : 40,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.campaign_rounded, color: Color(0xFFFF2E93)),
                SizedBox(width: 8),
                Expanded(child: Text('Broadcast Announcement')),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category *'),
                      items: const [
                        DropdownMenuItem(value: 'Maintenance Break', child: Text('Maintenance Break')),
                        DropdownMenuItem(value: 'System Update', child: Text('System Update')),
                        DropdownMenuItem(value: 'Festival Safety Alert', child: Text('Festival Safety Alert')),
                        DropdownMenuItem(value: 'Important Notice', child: Text('Important Notice')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => category = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Announcement Headline *',
                        hintText: 'e.g. Scheduled Cloud Maintenance at 02:00',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: messageCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Broadcast Message *',
                        hintText: 'Explain the details clearly. This will be shown once in a popup dialog to all active mobile users.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2E93)),
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty || messageCtrl.text.trim().isEmpty) {
                    return;
                  }
                  widget.appState.publishAdminAnnouncement(
                    title: titleCtrl.text.trim(),
                    message: messageCtrl.text.trim(),
                    category: category,
                  );
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Announcement published to all users!')),
                  );
                },
                child: const Text('Publish Announcement'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ===========================================================================
  // SECTION 4: VISITOR REPORTS (ANTI-GREENWASHING & SAFETY)
  // ===========================================================================
  Widget _buildReportsSection(BuildContext context, bool isMobile) {
    final reports = widget.appState.reports;

    return Card(
      child: reports.isEmpty
          ? const Center(child: Text('No visitor reports submitted yet.'))
          : ListView.separated(
              itemCount: reports.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, idx) {
                final rep = reports[idx];
                const avatar = CircleAvatar(
                  backgroundColor: Color(0xFFFF2E93),
                  child: Icon(Icons.warning_amber_rounded, color: Colors.white),
                );
                final titleWrap = Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('${rep.festivalName} • ${rep.issueType}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Chip(
                      label: Text(rep.status, style: const TextStyle(fontSize: 10.5)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                );
                final subtitleText = Text(
                  '${rep.description}\nReporter: ${rep.reporterEmail} • Submitted: ${rep.createdAt.toString().split(".")[0]}',
                  style: const TextStyle(fontSize: 12.5),
                );
                final actionButtons = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        widget.appState.updateReportStatus(rep.id, 'Verified & Organizer Warned');
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Marked as Verified & Organizer Warned')),
                        );
                      },
                      child: const Text('Flag Organizer', style: TextStyle(fontSize: 12)),
                    ),
                    FilledButton.tonal(
                      onPressed: () {
                        widget.appState.updateReportStatus(rep.id, 'Resolved On-Site');
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Marked report as Resolved On-Site')),
                        );
                      },
                      child: const Text('Resolve', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                );

                if (isMobile) {
                  return Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            avatar,
                            const SizedBox(width: 12),
                            Expanded(child: titleWrap),
                          ],
                        ),
                        const SizedBox(height: 8),
                        subtitleText,
                        const SizedBox(height: 10),
                        actionButtons,
                      ],
                    ),
                  );
                }

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  leading: avatar,
                  title: titleWrap,
                  subtitle: subtitleText,
                  trailing: actionButtons,
                );
              },
            ),
    );
  }

  // ===========================================================================
  // SECTION 5: AUDIT LOGS
  // ===========================================================================
  Widget _buildAuditLogsSection(BuildContext context, bool isMobile) {
    final logs = widget.appState.auditLogs;

    return Card(
      child: logs.isEmpty
          ? const Center(child: Text('No security audit logs recorded.'))
          : ListView.separated(
              itemCount: logs.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, idx) {
                final log = logs[idx];
                final color = switch (log.severity) {
                  'CRITICAL' => Colors.redAccent,
                  'WARN' => Colors.amber,
                  _ => const Color(0xFF10B981),
                };

                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 12 : 16,
                    vertical: isMobile ? 6 : 4,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      log.severity,
                      style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10),
                    ),
                  ),
                  title: Text(log.action, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  subtitle: Text(
                    '${log.category} • Actor: ${log.actor} • ${log.timestamp.toString().split(".")[0]}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                );
              },
            ),
    );
  }

  // ===========================================================================
  // SECTION 6: ADMIN PROFILE PAGE (MATCHING APP PROFILE LAYOUT)
  // ===========================================================================
  Future<void> _pickAdminProfileAvatar() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 420,
        maxHeight: 420,
        imageQuality: 82,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        await widget.appState.setAdminAvatar(base64Encode(bytes));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e')),
        );
      }
    }
  }

  void _openEditAdminProfileDialog(BuildContext context) {
    final state = widget.appState;
    final nameCtrl = TextEditingController(
      text: state.adminName ?? state.adminUsername ?? '',
    );
    final phoneCtrl = TextEditingController(text: state.adminPhone);
    final addressCtrl = TextEditingController(text: state.adminAddress);
    bool saving = false;
    String? dialogError;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isNarrow = MediaQuery.of(ctx).size.width < 600;
          return AlertDialog(
            insetPadding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 16 : 40,
              vertical: 24,
            ),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.edit_note_rounded, color: Color(0xFF7C3AED)),
                SizedBox(width: 8),
                Expanded(child: Text('Edit Personal Details')),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.redAccent),
                        ),
                        child: Text(
                          dialogError!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Full Name *',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Address / Campus Location',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                ),
                onPressed: saving
                    ? null
                    : () async {
                        if (nameCtrl.text.trim().isEmpty) {
                          setDialogState(
                              () => dialogError = 'Full Name cannot be empty.');
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          dialogError = null;
                        });
                        final err = await state.updateAdminProfile(
                          name: nameCtrl.text,
                          phone: phoneCtrl.text,
                          address: addressCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setDialogState(() {
                            saving = false;
                            dialogError = err;
                          });
                          return;
                        }
                        Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text('Personal details updated!'),
                              backgroundColor: Color(0xFF10B981),
                            ),
                          );
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save Changes'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showComposeEmailDialog({
    String initialFrom = 'support@festivalbuddy.live',
    String initialTo = '',
    String initialSubject = '',
    String initialBody = '',
    String? inReplyTo,
  }) async {
    final isDark = _isDarkMode;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    String fromMailbox = initialFrom;
    final toCtrl = TextEditingController(text: initialTo);
    final subjectCtrl = TextEditingController(text: initialSubject);
    final bodyCtrl = TextEditingController(text: initialBody);
    bool sending = false;
    String? dialogError;

    await showDialog(
      context: context,
      barrierDismissible: !sending,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return Theme(
            data: _buildAdminTheme(isDark),
            child: AlertDialog(
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.send_rounded,
                    color: Color(0xFF7C3AED),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    inReplyTo != null ? 'Reply via WebMail' : 'Compose Email',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (dialogError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            dialogError!,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      DropdownButtonFormField<String>(
                        initialValue: fromMailbox,
                        dropdownColor:
                            isDark ? const Color(0xFF1E293B) : Colors.white,
                        iconEnabledColor: secondaryText,
                        style: TextStyle(
                          color: primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          labelText: 'From Address',
                          labelStyle: TextStyle(color: secondaryText),
                          prefixIcon: Icon(
                            Icons.alternate_email_rounded,
                            color: secondaryText,
                          ),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'support@festivalbuddy.live',
                            child: Text(
                              'support@festivalbuddy.live (Support)',
                              style: TextStyle(color: primaryText, fontSize: 14),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'noreply@festivalbuddy.live',
                            child: Text(
                              'noreply@festivalbuddy.live (No-Reply)',
                              style: TextStyle(color: primaryText, fontSize: 14),
                            ),
                          ),
                        ],
                        onChanged: sending
                            ? null
                            : (val) {
                                if (val != null) {
                                  setDialogState(() => fromMailbox = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: toCtrl,
                        keyboardType: TextInputType.emailAddress,
                        enabled: !sending,
                        style: TextStyle(
                          color: primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        cursorColor: const Color(0xFF7C3AED),
                        decoration: InputDecoration(
                          labelText: 'To (comma-separated for multiple)',
                          labelStyle: TextStyle(color: secondaryText),
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            color: secondaryText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: subjectCtrl,
                        enabled: !sending,
                        style: TextStyle(
                          color: primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        cursorColor: const Color(0xFF7C3AED),
                        decoration: InputDecoration(
                          labelText: 'Subject',
                          labelStyle: TextStyle(color: secondaryText),
                          prefixIcon: Icon(
                            Icons.subject_rounded,
                            color: secondaryText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: bodyCtrl,
                        enabled: !sending,
                        minLines: 6,
                        maxLines: 12,
                        style: TextStyle(
                          color: primaryText,
                          fontSize: 14,
                          height: 1.5,
                        ),
                        cursorColor: const Color(0xFF7C3AED),
                        decoration: InputDecoration(
                          labelText: 'Message',
                          labelStyle: TextStyle(color: secondaryText),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        fromMailbox == 'noreply@festivalbuddy.live'
                            ? 'Replies from recipients will go to support@festivalbuddy.live.'
                            : 'Sent & signed directly from festivalbuddy.live via Postfix + OpenDKIM.',
                        style: TextStyle(fontSize: 11.5, color: secondaryText),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sending ? null : () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: isDark
                          ? Colors.white70
                          : const Color(0xFF475569),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                  ),
                  icon: sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 17),
                  label: Text(sending ? 'Sending...' : 'Send Email'),
                  onPressed: sending
                      ? null
                      : () async {
                          if (toCtrl.text.trim().isEmpty ||
                              subjectCtrl.text.trim().isEmpty ||
                              bodyCtrl.text.trim().isEmpty) {
                            setDialogState(() {
                              dialogError =
                                  'Recipient, Subject, and Message are required.';
                            });
                            return;
                          }
                          setDialogState(() {
                            sending = true;
                            dialogError = null;
                          });
                          final res = await ApiService.sendAdminEmail(
                            fromMailbox: fromMailbox,
                            to: toCtrl.text,
                            subject: subjectCtrl.text,
                            body: bodyCtrl.text,
                            inReplyTo: inReplyTo,
                          );
                          if (!ctx.mounted) return;
                          if (!res.ok) {
                            setDialogState(() {
                              sending = false;
                              dialogError =
                                  res.error ?? 'Failed to send email.';
                            });
                            return;
                          }
                          Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Email sent from $fromMailbox to ${toCtrl.text.trim()}!',
                                ),
                                backgroundColor: const Color(0xFF10B981),
                              ),
                            );
                            await _loadAdminEmails();
                            if (res.email?['id'] != null) {
                              setState(() {
                                _selectedEmailId = res.email!['id'] as String;
                              });
                            }
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showInboundMailSetupDialog() {
    final isDark = _isDarkMode;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showDialog(
      context: context,
      builder: (ctx) => Theme(
        data: _buildAdminTheme(isDark),
        child: AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        title: Row(
          children: [
            Icon(
              _inboundMailConfigured
                  ? Icons.mark_email_read_rounded
                  : Icons.settings_input_antenna_rounded,
              color: _inboundMailConfigured
                  ? const Color(0xFF10B981)
                  : const Color(0xFF7C3AED),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Receiving Email at support@festivalbuddy.live',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: primaryText,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _inboundMailConfigured
                    ? 'Webhook Status: Active on backend. Connect your Cloudflare Email Worker to forward incoming messages for support@festivalbuddy.live into this inbox:'
                    : 'Set MAIL_WEBHOOK_SECRET in server/.env and connect a Cloudflare Email Worker to this endpoint:',
                style: TextStyle(fontSize: 13, color: secondaryText, height: 1.45),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  'POST https://festivalbuddy.live/api/mail/inbound\nHeader: x-mail-webhook-secret',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'In Cloudflare → Email → Email Routing → Email Workers, bind support@festivalbuddy.live to the worker so incoming emails appear in Inbox right here (and optionally still forward to your Fontys inbox).',
                style: TextStyle(fontSize: 12.5, color: secondaryText, height: 1.45),
              ),
            ],
          ),
        ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatMailTimestamp(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) return iso;
    final y = parsed.year;
    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  Widget _buildMailSection(BuildContext context, bool isMobile) {
    final isDark = _isDarkMode;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final surfaceBg =
        isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    const accent = Color(0xFF7C3AED);

    final selectedEmail = _adminEmails.cast<Map<String, dynamic>?>().firstWhere(
          (e) => e?['id'] == _selectedEmailId,
          orElse: () => null,
        );

    Widget buildFolderChip(String id, String label) {
      final active = _mailFolder == id;
      return ChoiceChip(
        label: Text(label),
        selected: active,
        selectedColor: accent.withValues(alpha: isDark ? 0.35 : 0.16),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          color: active ? accent : secondaryText,
        ),
        onSelected: (_) {
          setState(() {
            _mailFolder = id;
            _selectedEmailId = null;
          });
          _loadAdminEmails();
        },
      );
    }

    Widget buildEmailListPane() {
      if (_mailLoading && _adminEmails.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_mailError != null && _adminEmails.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Colors.redAccent, size: 36),
                const SizedBox(height: 10),
                Text(
                  _mailError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: secondaryText),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _loadAdminEmails,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      if (_adminEmails.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.mark_email_unread_outlined,
                    size: 46, color: secondaryText.withValues(alpha: 0.6)),
                const SizedBox(height: 12),
                Text(
                  _mailFolder == 'inbox'
                      ? 'No received messages yet'
                      : _mailFolder == 'sent'
                          ? 'No sent messages yet'
                          : 'Your WebMail inbox is empty',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Send a message from support@festivalbuddy.live or noreply@festivalbuddy.live using Compose.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: secondaryText),
                ),
              ],
            ),
          ),
        );
      }

      return ListView.separated(
        itemCount: _adminEmails.length,
        separatorBuilder: (_, _) => Divider(height: 1, color: borderColor),
        itemBuilder: (ctx, i) {
          final mail = _adminEmails[i];
          final id = mail['id'] as String? ?? '';
          final isInbound = mail['direction'] == 'inbound';
          final isUnread = isInbound && (mail['is_read'] == 0);
          final isSelected = id == _selectedEmailId;
          final mailbox = (mail['mailbox'] as String?) ?? 'support@festivalbuddy.live';
          final peer = isInbound
              ? (mail['from_address'] as String? ?? 'Unknown sender')
              : (mail['to_address'] as String? ?? 'Unknown recipient');
          final subject = (mail['subject'] as String?) ?? '(No Subject)';
          final preview = ((mail['text_body'] as String?) ?? '')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();

          return Material(
            color: isSelected
                ? accent.withValues(alpha: isDark ? 0.22 : 0.10)
                : isUnread
                    ? accent.withValues(alpha: isDark ? 0.09 : 0.04)
                    : Colors.transparent,
            child: InkWell(
              onTap: () async {
                setState(() => _selectedEmailId = id);
                if (isUnread) {
                  setState(() {
                    mail['is_read'] = 1;
                    if (_unreadMailCount > 0) _unreadMailCount--;
                  });
                  await ApiService.setAdminEmailRead(id, isRead: true);
                }
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isInbound
                              ? Icons.call_received_rounded
                              : Icons.call_made_rounded,
                          size: 14,
                          color: isInbound
                              ? const Color(0xFF10B981)
                              : const Color(0xFF7C3AED),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            peer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  isUnread ? FontWeight.w800 : FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                        ),
                        if (isUnread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: const BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            isUnread ? FontWeight.w800 : FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: mailbox.startsWith('noreply@')
                                ? Colors.amber.withValues(alpha: 0.16)
                                : accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            mailbox.startsWith('noreply@')
                                ? 'noreply@'
                                : 'support@',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: mailbox.startsWith('noreply@')
                                  ? Colors.amber.shade700
                                  : accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: secondaryText),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _formatMailTimestamp(mail['created_at'] as String?),
                          style: TextStyle(fontSize: 10.5, color: secondaryText),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    Widget buildDetailPane(Map<String, dynamic>? mail) {
      if (mail == null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mail_outline_rounded,
                  size: 48, color: secondaryText.withValues(alpha: 0.45)),
              const SizedBox(height: 12),
              Text(
                'Select a message to read or reply',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        );
      }

      final id = mail['id'] as String? ?? '';
      final isInbound = mail['direction'] == 'inbound';
      final isRead = mail['is_read'] != 0;
      final fromAddr = (mail['from_address'] as String?) ?? '';
      final toAddr = (mail['to_address'] as String?) ?? '';
      final subject = (mail['subject'] as String?) ?? '(No Subject)';
      final body = (mail['text_body'] as String?) ?? '';
      final mailbox = (mail['mailbox'] as String?) ?? 'support@festivalbuddy.live';
      final sentBy = mail['sent_by_admin'] as String?;
      final msgId = mail['message_id'] as String?;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceBg,
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isMobile)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => setState(() => _selectedEmailId = null),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Back to messages'),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectableText(
                        subject,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        if (isInbound)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.reply_rounded, size: 16),
                            label: const Text('Reply'),
                            onPressed: () {
                              final replySubj = subject
                                      .toLowerCase()
                                      .startsWith('re:')
                                  ? subject
                                  : 'Re: $subject';
                              final emailMatch = RegExp(
                                      r'([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,})')
                                  .firstMatch(fromAddr);
                              final replyAddr =
                                  emailMatch?.group(1) ?? fromAddr;
                              _showComposeEmailDialog(
                                initialFrom: 'support@festivalbuddy.live',
                                initialTo: replyAddr,
                                initialSubject: replySubj,
                                initialBody: '\n\n--- Original Message ---\nFrom: $fromAddr\nDate: ${_formatMailTimestamp(mail['created_at'] as String?)}\n\n$body',
                                inReplyTo: msgId,
                              );
                            },
                          ),
                        if (isInbound)
                          IconButton(
                            tooltip:
                                isRead ? 'Mark as unread' : 'Mark as read',
                            icon: Icon(
                              isRead
                                  ? Icons.mark_email_unread_outlined
                                  : Icons.mark_email_read_outlined,
                              color: secondaryText,
                            ),
                            onPressed: () async {
                              final nextRead = !isRead;
                              final ok = await ApiService.setAdminEmailRead(id,
                                  isRead: nextRead);
                              if (ok && mounted) {
                                setState(() {
                                  mail['is_read'] = nextRead ? 1 : 0;
                                  _unreadMailCount = (_unreadMailCount +
                                          (nextRead ? -1 : 1))
                                      .clamp(0, 9999);
                                });
                              }
                            },
                          ),
                        IconButton(
                          tooltip: 'Delete message',
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: Colors.redAccent),
                          onPressed: () async {
                            final ok = await ApiService.deleteAdminEmail(id);
                            if (ok && mounted) {
                              setState(() {
                                if (isInbound && !isRead && _unreadMailCount > 0) {
                                  _unreadMailCount--;
                                }
                                _adminEmails.removeWhere((e) => e['id'] == id);
                                _selectedEmailId = null;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text(
                      'From: $fromAddr',
                      style: TextStyle(fontSize: 12.5, color: primaryText),
                    ),
                    Text(
                      'To: $toAddr',
                      style: TextStyle(fontSize: 12.5, color: secondaryText),
                    ),
                    Text(
                      _formatMailTimestamp(mail['created_at'] as String?),
                      style: TextStyle(fontSize: 12, color: secondaryText),
                    ),
                    if (sentBy != null && sentBy.isNotEmpty)
                      Text(
                        'Sent by: $sentBy ($mailbox)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: SelectableText(
                body.isNotEmpty ? body : '(No plain-text message body)',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: primaryText,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mail Toolbar
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                buildFolderChip('inbox', 'Inbox${_unreadMailCount > 0 ? " ($_unreadMailCount)" : ""}'),
                buildFolderChip('sent', 'Sent'),
                buildFolderChip('all', 'All'),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: isMobile ? 200 : 250,
                  height: 40,
                  child: TextField(
                    controller: _mailSearchCtrl,
                    onSubmitted: (val) {
                      setState(() => _mailSearchQuery = val.trim());
                      _loadAdminEmails();
                    },
                    decoration: InputDecoration(
                      hintText: 'Search mail...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      suffixIcon: _mailSearchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 16),
                              onPressed: () {
                                _mailSearchCtrl.clear();
                                setState(() => _mailSearchQuery = '');
                                _loadAdminEmails();
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh mailbox',
                  onPressed: _loadAdminEmails,
                  icon: _mailLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
                OutlinedButton.icon(
                  onPressed: _showInboundMailSetupDialog,
                  icon: Icon(
                    _inboundMailConfigured
                        ? Icons.check_circle_outline_rounded
                        : Icons.settings_outlined,
                    size: 17,
                    color: _inboundMailConfigured
                        ? const Color(0xFF10B981)
                        : accent,
                  ),
                  label: Text(isMobile ? 'Setup' : 'Inbound Setup'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _showComposeEmailDialog(),
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: const Text('Compose'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Master-Detail Mail Box Container
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: isMobile
                ? (selectedEmail == null
                    ? buildEmailListPane()
                    : buildDetailPane(selectedEmail))
                : Row(
                    children: [
                      SizedBox(width: 350, child: buildEmailListPane()),
                      VerticalDivider(width: 1, color: borderColor),
                      Expanded(child: buildDetailPane(selectedEmail)),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildAdminProfileSection(BuildContext context, bool isMobile) {
    final state = widget.appState;
    final isDark = _isDarkMode;
    final primaryText = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final dividerColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    const primaryAccent = Color(0xFF7C3AED);

    final displayName = state.adminName ?? state.adminUsername ?? 'Admin';
    final username = state.adminUsername ?? 'admin';
    final email = state.adminEmail ?? 'admin@festivalbuddy.live';
    final initial =
        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'A';
    final Uint8List? avatarBytes = decodeBase64Cached(state.adminAvatarBase64);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          children: [
            // 1. Profile Banner Card (matches mobile app's _buildProfileBanner)
            Card(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 16 : 22),
                child: Row(
                  children: [
                    Tooltip(
                      message: 'Tap to change profile picture',
                      child: GestureDetector(
                        onTap: _pickAdminProfileAvatar,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: isMobile ? 60 : 68,
                              height: isMobile ? 60 : 68,
                              decoration: BoxDecoration(
                                color: primaryAccent.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: primaryAccent, width: 2.2),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        primaryAccent.withValues(alpha: 0.25),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: avatarBytes != null
                                  ? Image.memory(
                                      avatarBytes,
                                      fit: BoxFit.cover,
                                      gaplessPlayback: true,
                                    )
                                  : Center(
                                      child: Text(
                                        initial,
                                        style: TextStyle(
                                          fontSize: isMobile ? 22 : 26,
                                          fontWeight: FontWeight.w900,
                                          color: primaryAccent,
                                        ),
                                      ),
                                    ),
                            ),
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF2E93),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF1E293B)
                                        : Colors.white,
                                    width: 1.8,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: Colors.white,
                                  size: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF10B981)
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: const Text(
                              'ADMINISTRATOR • VERIFIED',
                              style: TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            displayName,
                            style: TextStyle(
                              fontSize: isMobile ? 18 : 21,
                              fontWeight: FontWeight.w900,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$email • Signed in via Email & Password (Argon2id)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // 2. Personal Details Header + Edit Button (matches app)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'PERSONAL DETAILS',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: primaryAccent,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openEditAdminProfileDialog(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryAccent,
                    side: BorderSide(
                        color: primaryAccent.withValues(alpha: 0.55)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text(
                    'EDIT',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 3. Personal Details Card (matches app's _buildDetailTile rows)
            Card(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 14 : 18,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    _buildAdminProfileDetailTile(
                      icon: Icons.alternate_email_rounded,
                      label: 'Admin Username',
                      value: '@$username',
                      iconColor: const Color(0xFF0284C7),
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                    Divider(height: 1, color: dividerColor),
                    _buildAdminProfileDetailTile(
                      icon: Icons.badge_outlined,
                      label: 'Full Name',
                      value: displayName,
                      iconColor: const Color(0xFFFF2E93),
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                    Divider(height: 1, color: dividerColor),
                    _buildAdminProfileDetailTile(
                      icon: Icons.email_outlined,
                      label: 'Email Address',
                      value: email,
                      iconColor: const Color(0xFFF59E0B),
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                    Divider(height: 1, color: dividerColor),
                    _buildAdminProfileDetailTile(
                      icon: Icons.phone_outlined,
                      label: 'Phone Number',
                      value: state.adminPhone,
                      iconColor: const Color(0xFF10B981),
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                    Divider(height: 1, color: dividerColor),
                    _buildAdminProfileDetailTile(
                      icon: Icons.location_on_outlined,
                      label: 'Address / Campus',
                      value: state.adminAddress,
                      iconColor: primaryAccent,
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                    Divider(height: 1, color: dividerColor),
                    _buildAdminProfileDetailTile(
                      icon: Icons.shield_outlined,
                      label: 'Role & Session Security',
                      value:
                          'System Administrator • Argon2id + Multi-Device Token',
                      iconColor: const Color(0xFF10B981),
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // 4. Prominent Log Out Action Button (matches mobile app's red Sign Out button)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _handleAdminLogout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  backgroundColor: Colors.redAccent.withValues(alpha: 0.08),
                  side: BorderSide(
                    color: Colors.redAccent.withValues(alpha: 0.6),
                    width: 1.4,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded, size: 19),
                label: const Text(
                  'LOG OUT OF ADMIN CONSOLE',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminProfileDetailTile({
    required IconData icon,
    required String label,
    required String value,
    required Color iconColor,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: iconColor.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
