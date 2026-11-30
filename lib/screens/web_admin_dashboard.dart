import 'package:flutter/material.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import '../widgets/ai_buddy_avatar.dart';
import '../widgets/festival_banner_image.dart';
import '../theme/figma_assets.dart';

class WebAdminDashboardScreen extends StatefulWidget {
  const WebAdminDashboardScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<WebAdminDashboardScreen> createState() => _WebAdminDashboardScreenState();
}

class _WebAdminDashboardScreenState extends State<WebAdminDashboardScreen> {
  int _selectedNavIndex = 0; // 0: Overview, 1: Festivals, 2: Organizers, 3: Announcements, 4: Reports, 5: Audit Logs
  String _festivalSearchQuery = '';
  String _organizerFilter = 'All';
  bool _isDarkMode = false; // Default: clean, professional enterprise light theme

  // Admin Login / Forgot Password & Welcome Greeting State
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
    _bootstrapAdminSession();
  }

  @override
  void dispose() {
    _loginIdentifierCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _forgotIdentifierCtrl.dispose();
    _forgotCodeCtrl.dispose();
    _forgotNewPasswordCtrl.dispose();
    _forgotConfirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrapAdminSession() async {
    final restored = await widget.appState.restoreAdminSession();
    if (!mounted) return;
    setState(() => _isCheckingSession = false);
    if (restored) {
      await widget.appState.refreshFromBackend();
    }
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

    _loginPasswordCtrl.clear();
    setState(() {
      _authLoading = false;
      _authError = null;
      _authSuccessMessage = null;
      _isForgotPasswordMode = false;
      _welcomeGreetingName =
          widget.appState.adminName ?? widget.appState.adminUsername ?? 'Admin';
    });
  }

  Future<void> _handleAdminLogout() async {
    setState(() {
      _welcomeGreetingName = null;
      _isForgotPasswordMode = false;
      _forgotCodeSent = false;
      _authError = null;
      _authSuccessMessage = null;
      _loginPasswordCtrl.clear();
    });
    await widget.appState.logoutAdmin();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth >= 900;

    return Theme(
      data: isDark
          ? ThemeData.dark().copyWith(
              scaffoldBackgroundColor: const Color(0xFF0F172A),
              cardColor: const Color(0xFF1E293B),
              dividerColor: const Color(0xFF334155),
              colorScheme: const ColorScheme.dark(
                primary: Color(0xFF7C3AED),
                secondary: Color(0xFFFF2E93),
                surface: Color(0xFF1E293B),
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
            )
          : ThemeData.light().copyWith(
              scaffoldBackgroundColor: const Color(0xFFF8FAFC),
              cardColor: Colors.white,
              dividerColor: const Color(0xFFE2E8F0),
              colorScheme: const ColorScheme.light(
                primary: Color(0xFF7C3AED),
                secondary: Color(0xFFFF2E93),
                surface: Colors.white,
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
            ),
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

          if (!widget.appState.isAdminAuthenticated) {
            return _buildAdminAuthScreen(ctx, isDark);
          }

          final adminDisplayName = widget.appState.adminName ??
              widget.appState.adminUsername ??
              'Admin';
          final adminUsername = widget.appState.adminUsername ?? 'admin';
          final adminEmail =
              widget.appState.adminEmail ?? 'admin@festivalbuddy.live';
          final avatarInitial =
              adminDisplayName.isNotEmpty ? adminDisplayName[0].toUpperCase() : 'A';

          return Scaffold(
            backgroundColor: bgColor,
            body: Stack(
              children: [
                Row(
                  children: [
                    // Left Sidebar for Admin Navigation
                    NavigationRail(
                      backgroundColor:
                          isDark ? const Color(0xFF1E293B) : Colors.white,
                      extended: isWide,
                      selectedIndex: _selectedNavIndex,
                      onDestinationSelected: (idx) =>
                          setState(() => _selectedNavIndex = idx),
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
                            if (isWide) ...[
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                                      color: currentTheme.colorScheme.primary,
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
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard_rounded),
                          label: Text('Overview'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.festival_outlined),
                          selectedIcon: Icon(Icons.festival_rounded),
                          label: Text('Festival Control'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.verified_user_outlined),
                          selectedIcon: Icon(Icons.verified_user_rounded),
                          label: Text('Organizer Queue'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.campaign_outlined),
                          selectedIcon: Icon(Icons.campaign_rounded),
                          label: Text('Announcements'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.report_problem_outlined),
                          selectedIcon: Icon(Icons.report_problem_rounded),
                          label: Text('Visitor Reports'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.lock_clock_outlined),
                          selectedIcon: Icon(Icons.lock_clock_rounded),
                          label: Text('Audit Logs'),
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

                    // Main Admin Content Area
                    Expanded(
                      child: Column(
                        children: [
                          // Top Admin App Bar with Corner Logged-In Admin Badge & Logout
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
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
                                if (screenWidth >= 1080) ...[
                                  const Chip(
                                    avatar: CircleAvatar(
                                      backgroundColor: Color(0xFF10B981),
                                      radius: 5,
                                    ),
                                    label: Text('API Online',
                                        style: TextStyle(fontSize: 11.5)),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                // Top-Right Corner Logged-In User Badge
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: currentTheme.colorScheme.primary
                                        .withValues(alpha: isDark ? 0.18 : 0.08),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: currentTheme.colorScheme.primary
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          CircleAvatar(
                                            radius: 14,
                                            backgroundColor:
                                                const Color(0xFF7C3AED),
                                            child: Text(
                                              avatarInitial,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            right: -1,
                                            bottom: -1,
                                            child: Container(
                                              width: 9,
                                              height: 9,
                                              decoration: BoxDecoration(
                                                color:
                                                    const Color(0xFF10B981),
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: isDark
                                                      ? const Color(0xFF1E293B)
                                                      : Colors.white,
                                                  width: 1.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            adminDisplayName,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF0F172A),
                                            ),
                                          ),
                                          Text(
                                            isWide
                                                ? '@$adminUsername • $adminEmail'
                                                : '@$adminUsername',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: isDark
                                                  ? const Color(0xFF94A3B8)
                                                  : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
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
                                        borderRadius: BorderRadius.circular(12),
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
                                    icon: const Icon(Icons.logout_rounded),
                                    onPressed: _handleAdminLogout,
                                  ),
                              ],
                            ),
                          ),

                          // Selected Tab View
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: switch (_selectedNavIndex) {
                                0 => _buildOverviewSection(ctx),
                                1 => _buildFestivalsSection(ctx),
                                2 => _buildOrganizersSection(ctx),
                                3 => _buildAnnouncementsSection(ctx),
                                4 => _buildReportsSection(ctx),
                                _ => _buildAuditLogsSection(ctx),
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Floating AI Buddy Welcome Greeting (appears on login, disappears after waving)
                if (_welcomeGreetingName != null)
                  Positioned(
                    right: 28,
                    bottom: 28,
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
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAdminAuthScreen(BuildContext context, bool isDark) {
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
      body: Stack(
        children: [
          // Subtle gradient backdrop aligned with Festival Buddy Enterprise palette
          Container(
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
          ),
          // Top-Right Light/Dark Theme Switch (matches dashboard UI)
          Positioned(
            top: 20,
            right: 24,
            child: Row(
              children: [
                const Chip(
                  avatar: CircleAvatar(
                    backgroundColor: Color(0xFF10B981),
                    radius: 5,
                  ),
                  label: Text('API Online', style: TextStyle(fontSize: 11.5)),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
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
                      color: isDark ? Colors.amber : const Color(0xFF475569),
                    ),
                    onPressed: () => setState(() => _isDarkMode = !_isDarkMode),
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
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
                          width: 44,
                          height: 44,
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
                                fontSize: 22,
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
                    const SizedBox(height: 24),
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
                                cardBg: cardBg,
                                cardBorder: cardBorder,
                                primaryText: primaryText,
                                secondaryText: secondaryText,
                              )
                            : _buildAdminLoginCard(
                                context,
                                isDark: isDark,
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
        ],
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
    required Color cardBg,
    required Color cardBorder,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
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
          TextField(
            controller: _loginIdentifierCtrl,
            textInputAction: TextInputAction.next,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Username or Email',
              hintText: 'e.g. maruf or maruf@festivalbuddy.live',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _loginPasswordCtrl,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {
              if (!_authLoading) _handleAdminLogin();
            },
            decoration: InputDecoration(
              labelText: 'Password',
              hintText: 'Enter admin password',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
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
        ],
      ),
    );
  }

  Widget _buildAdminForgotPasswordCard(
    BuildContext context, {
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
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
            'Enter your registered admin username or email to receive a reset code (enter 0000 until email delivery is connected).',
            style: TextStyle(fontSize: 13, color: secondaryText, height: 1.4),
          ),
          const SizedBox(height: 18),
          _buildAdminAuthFeedbackBanner(isDark),
          TextField(
            controller: _forgotIdentifierCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Admin Username or Email',
              hintText: 'e.g. maruf@festivalbuddy.live',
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
                        final identifier = _forgotIdentifierCtrl.text.trim();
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
                                'Verification code sent for $identifier (enter 0000 below).';
                          }
                        });
                      },
                child: Text(
                  _authLoading ? 'Checking account...' : 'Send Reset Code',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
            )
          else ...[
            TextField(
              controller: _forgotCodeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Reset Code (0000)',
                hintText: '0000',
                prefixIcon: Icon(Icons.pin_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _forgotNewPasswordCtrl,
              obscureText: _obscureNewPassword,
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
                      _obscureConfirmPassword = !_obscureConfirmPassword),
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
                        final identifier = _forgotIdentifierCtrl.text.trim();
                        final code = _forgotCodeCtrl.text.trim();
                        final newPass = _forgotNewPasswordCtrl.text;
                        final confirmPass = _forgotConfirmPasswordCtrl.text;
                        if (code != '0000') {
                          setState(() {
                            _authError = 'Invalid reset code. Enter 0000.';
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
                        final err = await widget.appState.confirmPasswordReset(
                          email: identifier,
                          code: code,
                          newPassword: newPass,
                        );
                        if (!mounted) return;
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
                  _authLoading ? 'Resetting password...' : 'Reset Password',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
            ),
          ],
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
      _ => 'Security & Compliance Audit Logs',
    };
  }

  // ===========================================================================
  // SECTION 0: OVERVIEW METRICS
  // ===========================================================================
  Widget _buildOverviewSection(BuildContext context) {
    final state = widget.appState;
    final isDark = _isDarkMode;
    final totalFestivals = state.allFestivals.length;
    final approvedFestivals = state.approvedFestivals.length;
    final pendingFestivals = state.pendingFestivals.length;
    final totalOrganizers = state.adminOrganizersQueue.length;
    final pendingOrganizers = state.adminOrganizersQueue.where((o) => o['isApproved'] != true).length;
    final totalReports = state.reports.length;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _metricCard(
                title: 'Total Festivals',
                value: '$totalFestivals',
                subtitle: '$approvedFestivals Live • $pendingFestivals Pending',
                icon: Icons.celebration_rounded,
                color: const Color(0xFF7C3AED),
                isDark: isDark,
                onTap: () => setState(() => _selectedNavIndex = 1),
              ),
              _metricCard(
                title: 'Organizer Sign-ups',
                value: '$totalOrganizers',
                subtitle: '$pendingOrganizers Pending KVK Verification',
                icon: Icons.business_center_rounded,
                color: const Color(0xFF0284C7),
                isDark: isDark,
                onTap: () => setState(() => _selectedNavIndex = 2),
              ),
              _metricCard(
                title: 'Visitor Reports',
                value: '$totalReports',
                subtitle: 'Anti-Greenwashing & Water Audits',
                icon: Icons.shield_outlined,
                color: const Color(0xFFFF2E93),
                isDark: isDark,
                onTap: () => setState(() => _selectedNavIndex = 4),
              ),
              _metricCard(
                title: 'Security Audits',
                value: '${state.auditLogs.length}',
                subtitle: '100% Immutable Log Record',
                icon: Icons.policy_rounded,
                color: const Color(0xFF10B981),
                isDark: isDark,
                onTap: () => setState(() => _selectedNavIndex = 5),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'Quick Action Control Center',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.notification_important_rounded, color: Colors.amber, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Pending Organizer Applications ($pendingOrganizers)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Dutch Chamber of Commerce (KVK) and government ID checks awaiting administrator decision.',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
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
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Pending Event Approvals ($pendingFestivals)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Festivals ready for SDG verification, editing details, or administrative deletion.',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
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
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricCard({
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
          width: 250,
          padding: const EdgeInsets.all(20),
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
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 12),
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
  Widget _buildFestivalsSection(BuildContext context) {
    final festivals = widget.appState.allFestivals.where((f) {
      if (_festivalSearchQuery.isEmpty) return true;
      final q = _festivalSearchQuery.toLowerCase();
      return f.name.toLowerCase().contains(q) ||
          f.city.toLowerCase().contains(q) ||
          f.organizerName.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        // Search & Filter Toolbar
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search festival by name, city, or organizer...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onChanged: (val) => setState(() => _festivalSearchQuery = val),
              ),
            ),
            const SizedBox(width: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => _openFestivalEditor(context, null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Festival'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Festival Management Table
        Expanded(
          child: Card(
            child: festivals.isEmpty
                ? const Center(child: Text('No festivals found matching your search.'))
                : ListView.separated(
                    itemCount: festivals.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final fest = festivals[idx];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        leading: ClipRRect(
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
                        ),
                        title: Row(
                          children: [
                            Text(
                              fest.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(width: 8),
                            if (fest.isApprovedByAdmin)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Live on Discovery',
                                  style: TextStyle(
                                    color: Color(0xFF10B981),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Pending Approval',
                                  style: TextStyle(
                                    color: Colors.amber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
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

  void _confirmDeleteFestival(BuildContext context, Festival festival) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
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
    );
  }

  void _openFestivalEditor(BuildContext context, Festival? festival) {
    final isNew = festival == null;
    final nameCtrl = TextEditingController(text: festival?.name ?? '');
    final taglineCtrl = TextEditingController(text: festival?.tagline ?? '');
    final cityCtrl = TextEditingController(text: festival?.city ?? 'Eindhoven, NL');
    final venueCtrl = TextEditingController(text: festival?.venueAddress ?? 'Strijp-S, Eindhoven');
    final datesCtrl = TextEditingController(text: festival?.dates ?? '18–20 July 2027');
    final priceCtrl = TextEditingController(text: (festival?.priceEur ?? 65.0).toStringAsFixed(0));
    final capacityCtrl = TextEditingController(text: (festival?.capacity ?? 5000).toString());
    final distanceCtrl = TextEditingController(text: (festival?.distanceKm ?? 25).toString());

    bool water = festival?.ecoCommitments.freeDrinkingWater ?? true;
    bool firstAid = festival?.ecoCommitments.firstAidAndQuietZone ?? true;
    bool transit = festival?.ecoCommitments.publicTransportIncluded ?? true;
    bool cups = festival?.ecoCommitments.reusableCupsOnly ?? true;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isNew ? 'Create New Festival Listing' : 'Edit Festival: ${festival.name}'),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (festival?.bannerImagePath != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 140,
                        width: double.infinity,
                        child: buildFestivalBannerImage(festival!.bannerImagePath),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Festival Name *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: taglineCtrl,
                    decoration: const InputDecoration(labelText: 'Tagline / Short Pitch'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: cityCtrl,
                          decoration: const InputDecoration(labelText: 'City *'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: datesCtrl,
                          decoration: const InputDecoration(labelText: 'Dates *'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: venueCtrl,
                    decoration: const InputDecoration(labelText: 'Venue Address'),
                  ),
                  const SizedBox(height: 12),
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

                if (isNew) {
                  widget.appState.createFestivalListing(
                    name: nameCtrl.text.trim(),
                    tagline: taglineCtrl.text.trim(),
                    dates: datesCtrl.text.trim(),
                    city: cityCtrl.text.trim(),
                    venueAddress: venueCtrl.text.trim(),
                    distanceKm: int.tryParse(distanceCtrl.text) ?? 25,
                    priceEur: double.tryParse(priceCtrl.text) ?? 65.0,
                    genres: ['Electronic & Techno', 'Live Music'],
                    howToGetThere: 'Direct transit access.',
                    publicTransportInfo: 'City trains & buses.',
                    festivalTransportOffer: 'Green shuttle available.',
                    ecoCommitments: eco,
                  );
                } else {
                  widget.appState.updateFestivalDetails(
                    festivalId: festival.id,
                    name: nameCtrl.text.trim(),
                    tagline: taglineCtrl.text.trim(),
                    city: cityCtrl.text.trim(),
                    venueAddress: venueCtrl.text.trim(),
                    dates: datesCtrl.text.trim(),
                    priceEur: double.tryParse(priceCtrl.text),
                    capacity: int.tryParse(capacityCtrl.text),
                    distanceKm: int.tryParse(distanceCtrl.text),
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
      ),
    );
  }

  // ===========================================================================
  // SECTION 2: ORGANIZER VERIFICATION & SIGN-UP QUEUE
  // ===========================================================================
  Widget _buildOrganizersSection(BuildContext context) {
    final allOrganizers = widget.appState.adminOrganizersQueue;
    final filtered = allOrganizers.where((o) {
      if (_organizerFilter == 'Pending') return o['isApproved'] != true;
      if (_organizerFilter == 'Approved') return o['isApproved'] == true;
      return true;
    }).toList();

    return Column(
      children: [
        // Filter Tabs
        Row(
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'All', label: Text('All Organizers')),
                ButtonSegment(value: 'Pending', label: Text('Pending Review')),
                ButtonSegment(value: 'Approved', label: Text('Approved')),
              ],
              selected: {_organizerFilter},
              onSelectionChanged: (val) => setState(() => _organizerFilter = val.first),
            ),
            const Spacer(),
            Text(
              'Showing ${filtered.length} organizer accounts',
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Organizers Table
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

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        leading: CircleAvatar(
                          backgroundColor: isApproved ? const Color(0xFF10B981) : Colors.amber,
                          child: Icon(
                            isApproved ? Icons.verified_user_rounded : Icons.pending_actions_rounded,
                            color: Colors.white,
                          ),
                        ),
                        title: Row(
                          children: [
                            Text(company, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(width: 8),
                            Container(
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
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Email: $email\nKVK Registration: $kvk • Identity Verification: $govId ($docNum)\nAddress: ${org["businessAddress"] ?? "Netherlands"} • Phone: ${org["phone"] ?? "N/A"}',
                            style: const TextStyle(fontSize: 12.5, height: 1.4),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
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
                              const SizedBox(width: 8),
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
                            ] else ...[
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

  // ===========================================================================
  // SECTION 3: SYSTEM ANNOUNCEMENTS (ONE-TIME IN-APP POPUP TO ALL USERS)
  // ===========================================================================
  Widget _buildAnnouncementsSection(BuildContext context) {
    final announcements = widget.appState.systemAnnouncements;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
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
              ),
            ),
            const SizedBox(width: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF2E93),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => _openCreateAnnouncementDialog(context),
              icon: const Icon(Icons.campaign_rounded),
              label: const Text('Post New Announcement'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Expanded(
          child: Card(
            child: announcements.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.campaign_outlined, size: 48, color: Colors.grey),
                        SizedBox(height: 12),
                        Text(
                          'No announcements currently active.',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Post an announcement above to broadcast updates or maintenance alerts to all users.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: announcements.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final ann = announcements[idx];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF2E93).withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.campaign_rounded, color: Color(0xFFFF2E93), size: 24),
                        ),
                        title: Row(
                          children: [
                            Text(ann.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(width: 8),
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
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.campaign_rounded, color: Color(0xFFFF2E93)),
              SizedBox(width: 8),
              Text('Broadcast Announcement'),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: category,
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
        ),
      ),
    );
  }

  // ===========================================================================
  // SECTION 4: VISITOR REPORTS (ANTI-GREENWASHING & SAFETY)
  // ===========================================================================
  Widget _buildReportsSection(BuildContext context) {
    final reports = widget.appState.reports;

    return Card(
      child: reports.isEmpty
          ? const Center(child: Text('No visitor reports submitted yet.'))
          : ListView.separated(
              itemCount: reports.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, idx) {
                final rep = reports[idx];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFF2E93),
                    child: Icon(Icons.warning_amber_rounded, color: Colors.white),
                  ),
                  title: Row(
                    children: [
                      Text('${rep.festivalName} • ${rep.issueType}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      Chip(
                        label: Text(rep.status, style: const TextStyle(fontSize: 10.5)),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  subtitle: Text(
                    '${rep.description}\nReporter: ${rep.reporterEmail} • Submitted: ${rep.createdAt.toString().split(".")[0]}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  trailing: Wrap(
                    spacing: 8,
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
                  ),
                );
              },
            ),
    );
  }

  // ===========================================================================
  // SECTION 4: AUDIT LOGS
  // ===========================================================================
  Widget _buildAuditLogsSection(BuildContext context) {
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
}
