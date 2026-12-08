import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import 'festival_detail_screen.dart';
import 'friends_chat_screen.dart';
import 'organizer_studio_and_scanner.dart';
import 'profile_security_screen.dart';
import 'settings_personalize_sheet.dart';
import '../widgets/festival_banner_image.dart';
import '../widgets/ai_buddy_avatar.dart';
import '../widgets/ai_buddy_chat_sheet.dart';
import '../widgets/search_filter_sheet.dart';
import '../widgets/digital_pass_sheet.dart';
import '../widgets/liquid_glass_nav_bar.dart';
import '../widgets/network_status_indicator.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../theme/figma_assets.dart';

const _kIosFluidCurve = Cubic(0.22, 1.0, 0.36, 1.0);

class PixelCompassPainter extends CustomPainter {
  final Color color;
  final bool isSelected;
  const PixelCompassPainter({required this.color, this.isSelected = false});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 1.5;

    // Outer circle
    final circlePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSelected ? 2.0 : 1.4;
    canvas.drawCircle(center, radius, circlePaint);

    // 4-point compass needle
    final needlePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(center.dx, center.dy - radius + 3);
    path.lineTo(center.dx + 2.5, center.dy);
    path.lineTo(center.dx, center.dy + radius - 3);
    path.lineTo(center.dx - 2.5, center.dy);
    path.close();
    canvas.drawPath(path, needlePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class PixelCommunityPainter extends CustomPainter {
  final Color color;
  const PixelCommunityPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final midX = size.width / 2;

    // Center figure (head & shoulders)
    canvas.drawCircle(Offset(midX, 6), 3.2, fillPaint);
    final centerBody = Path();
    centerBody.moveTo(midX - 5, 20);
    centerBody.quadraticBezierTo(midX - 5, 12, midX, 12);
    centerBody.quadraticBezierTo(midX + 5, 12, midX + 5, 20);
    canvas.drawPath(centerBody, strokePaint);

    // Left figure
    canvas.drawCircle(const Offset(5.5, 8), 2.5, fillPaint);
    final leftBody = Path();
    leftBody.moveTo(1, 20);
    leftBody.quadraticBezierTo(1, 14, 5.5, 14);
    leftBody.quadraticBezierTo(9, 14, 9, 20);
    canvas.drawPath(leftBody, strokePaint);

    // Right figure
    canvas.drawCircle(Offset(size.width - 5.5, 8), 2.5, fillPaint);
    final rightBody = Path();
    rightBody.moveTo(size.width - 9, 20);
    rightBody.quadraticBezierTo(size.width - 9, 14, size.width - 5.5, 14);
    rightBody.quadraticBezierTo(size.width - 1, 14, size.width - 1, 20);
    canvas.drawPath(rightBody, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  // 0 = Discover, 1 = Tickets, 2 = Friends, 3 = Profile (4 = 3-dot Settings menu trigger)
  int _currentIndex = 0;
  int _ticketSwipeResetCounter = 0;
  final ValueNotifier<bool> _navMinimizedNotifier = ValueNotifier<bool>(false);
  bool _isAnimatingTabTap = false;
  late final PageController _pageController;
  final _searchCtrl = TextEditingController();
  SearchFilterState _searchFilter = SearchFilterState();
  String? _selectedGenreFilter;
  bool _showFavoritesOnly = false;
  bool _showTrendingOnly = false;
  String? _favToastText;
  String? _favToastFestivalId;
  bool _favToastVisible = false;
  Timer? _favToastTimer;

  void _toggleFavoriteWithFeedback(Festival festival) {
    HapticFeedback.selectionClick();
    final wasFav = widget.appState.isFavorite(festival.id);
    widget.appState.toggleFavorite(festival.id);
    _favToastTimer?.cancel();
    setState(() {
      _favToastText = wasFav ? 'Removed from favorites' : 'Added to favorites';
      _favToastFestivalId = festival.id;
      _favToastVisible = true;
    });
    _favToastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _favToastVisible = false);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowAnnouncementPopup();
    });
  }

  void _checkAndShowAnnouncementPopup() {
    final pending = widget.appState.pendingAnnouncements;
    if (pending.isNotEmpty && mounted) {
      final announcement = pending.first;
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFFF2E93)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.campaign_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      announcement.category,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFFF2E93),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      announcement.title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Text(
            announcement.message,
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.appState.dismissAnnouncement(announcement.id);
              },
              child: const Text('Got it!'),
            ),
          ],
        ),
      );
    }
  }

  @override
  void dispose() {
    _navMinimizedNotifier.dispose();
    _pageController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNotificationsSheet(BuildContext context) {
    final appState = widget.appState;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final role = appState.isOrganizerAuthenticated ? 'organizer' : 'visitor';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(
          color: isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta,
          width: 2,
        ),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: appState,
        builder: (modalCtx, _) {
          final userNotifs = appState.pendingNotificationsForRole(role);
          final announcements = appState.pendingAnnouncements;
          final hasAny = userNotifs.isNotEmpty || announcements.isNotEmpty;

          return DraggableScrollableSheet(
            initialChildSize: 0.65,
            minChildSize: 0.40,
            maxChildSize: 0.90,
            expand: false,
            builder: (_, scrollController) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_active_rounded,
                        color: isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'NOTIFICATIONS & ANNOUNCEMENTS',
                        style: ArcadeStyle.pixel(
                          fontSize: 10,
                          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(
                  color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
                  height: 1,
                ),
                if (hasAny)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () => appState.clearAllNotificationsForRole(role),
                          icon: Icon(
                            Icons.clear_rounded,
                            size: 18,
                            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightMagenta,
                          ),
                          label: Text(
                            'Clear All',
                            style: ArcadeStyle.body(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightMagenta,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: !hasAny
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.notifications_off_outlined,
                                size: 40,
                                color: isDark ? Colors.white30 : const Color(0xFF94A3B8),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'NO NOTIFICATIONS YET',
                                style: ArcadeStyle.pixel(
                                  fontSize: 9,
                                  color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                role == 'organizer'
                                    ? 'You will be notified when your festival or account is approved.'
                                    : 'You will be notified when newly approved festivals or announcements drop!',
                                style: ArcadeStyle.body(
                                  fontSize: 11,
                                  color: isDark ? Colors.white38 : ArcadeStyle.daylightTextSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          children: [
                            if (announcements.isNotEmpty) ...[
                              ...announcements.map((ann) => Dismissible(
                                    key: ValueKey('notif_ann_${ann.id}'),
                                    direction: DismissDirection.horizontal,
                                    onDismissed: (_) => appState.dismissAnnouncement(ann.id),
                                    background: _buildSwipeClearBg(Alignment.centerLeft),
                                    secondaryBackground: _buildSwipeClearBg(Alignment.centerRight),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF1E1B2E) : Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: const Color(0xFFFF2E93).withValues(alpha: 0.6),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFFF2E93).withValues(alpha: 0.12),
                                            blurRadius: 10,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.campaign_rounded,
                                                color: Color(0xFFFF2E93),
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  ann.title,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 14.5,
                                                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  ann.category,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF7C3AED),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            ann.message,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              height: 1.4,
                                              color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Published ${ann.createdAt.day}/${ann.createdAt.month}/${ann.createdAt.year} • Admin Desk',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )),
                              if (userNotifs.isNotEmpty) ...[
                                Divider(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                const SizedBox(height: 10),
                              ],
                            ],
                            if (userNotifs.isNotEmpty) ...[
                              Text(
                                'ACTIVITY ALERTS',
                                style: ArcadeStyle.pixel(
                                  fontSize: 9,
                                  color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...userNotifs.map((notif) => Dismissible(
                                    key: ValueKey('notif_user_${notif.id}'),
                                    direction: DismissDirection.horizontal,
                                    onDismissed: (_) => appState.dismissNotification(notif.id),
                                    background: _buildSwipeClearBg(Alignment.centerLeft),
                                    secondaryBackground: _buildSwipeClearBg(Alignment.centerRight),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF161426) : Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isDark
                                              ? const Color(0xFF7C3AED).withValues(alpha: 0.3)
                                              : const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  notif.title,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13.5,
                                                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                '${notif.timestamp.hour.toString().padLeft(2, '0')}:${notif.timestamp.minute.toString().padLeft(2, '0')}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: isDark ? Colors.grey : ArcadeStyle.daylightTextSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            notif.body,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              height: 1.4,
                                              color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSwipeClearBg(Alignment alignment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: alignment,
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEF4444), width: 1.2),
      ),
      child: const Icon(
        Icons.delete_rounded,
        color: Color(0xFFEF4444),
      ),
    );
  }

  void _openFestivalDetails(Festival festival, {int initialTab = 0}) {
    widget.appState.recordUserActivity();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FestivalDetailScreen(
          appState: widget.appState,
          festivalId: festival.id,
          initialTab: initialTab,
        ),
      ),
    );
  }

  void _openProfileScreen() {
    widget.appState.recordUserActivity();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            title: const Text(
              'Profile & Security',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ),
          body: ProfileSecurityScreen(appState: widget.appState),
        ),
      ),
    );
  }

  void _openThreeDotSettingsMenu() {
    SettingsPersonalizeSheet.show(
      context,
      widget.appState,
      onApplyPersonalizedFeed: () {
        _navMinimizedNotifier.value = false;
        setState(() => _currentIndex = 0);
        if (_pageController.hasClients) {
          _isAnimatingTabTap = true;
          _pageController
              .animateToPage(
                0,
                duration: const Duration(milliseconds: 420),
                curve: _kIosFluidCurve,
              )
              .whenComplete(() => _isAnimatingTabTap = false);
        }
      },
    );
  }

  void _openSearchFilter() {
    SearchFilterSheet.show(
      context,
      currentFilter: _searchFilter,
      allFestivals: widget.appState.approvedFestivals,
      currentQuery: _searchCtrl.text,
      onApply: (updated) {
        setState(() {
          _searchFilter = updated;
        });
      },
    );
  }

  void _onTabSelected(int idx) {
    widget.appState.recordUserActivity();
    if (_currentIndex == idx) return;
    _navMinimizedNotifier.value = false;
    setState(() {
      _currentIndex = idx;
      _ticketSwipeResetCounter++;
    });
    if (_pageController.hasClients) {
      _isAnimatingTabTap = true;
      _pageController
          .animateToPage(
            idx,
            duration: const Duration(milliseconds: 420),
            curve: _kIosFluidCurve,
          )
          .whenComplete(() => _isAnimatingTabTap = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Requirement 1: Guest mode and Visitor mode MUST show Discover tab!
    // Only an explicitly authenticated Organizer sees the "Published" tab.
    final isOrganizer = appState.isOrganizerAuthenticated;
    final showCommunity = appState.canShowCommunityTab;

    final rawPages = <Widget>[
      if (isOrganizer) ...[
        _KeepAliveTab(child: _buildOrganizerPublishedTab(context)),
        _KeepAliveTab(
          child: OrganizerCreateStudioScreen(
            appState: appState,
            onEventSubmitted: () {
              _navMinimizedNotifier.value = false;
              setState(() => _currentIndex = 0);
              if (_pageController.hasClients) {
                _isAnimatingTabTap = true;
                _pageController
                    .animateToPage(
                      0,
                      duration: const Duration(milliseconds: 420),
                      curve: _kIosFluidCurve,
                    )
                    .whenComplete(() => _isAnimatingTabTap = false);
              }
            },
          ),
        ),
        _KeepAliveTab(child: OrganizerTicketCheckScreen(appState: appState)),
      ] else ...[
        _KeepAliveTab(child: _buildSimpleVisualDiscoverTab(context)),
        _KeepAliveTab(child: _buildSavedAndTicketsTab(context)),
        if (showCommunity)
          _KeepAliveTab(child: FriendsChatScreen(appState: appState)),
      ],
    ];
    final bodyChildren = List<Widget>.generate(
      rawPages.length,
      (i) => _FluidTabPage(
        pageController: _pageController,
        index: i,
        child: rawPages[i],
      ),
    );

    final maxBodyIndex = bodyChildren.isNotEmpty ? bodyChildren.length - 1 : 0;
    final safeIndex = _currentIndex.clamp(0, maxBodyIndex);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            SizedBox(
              width: 46,
              height: 40,
              child: buildFestivalBannerImage(
                FigmaAssets.buddyLogoDataUri,
                fit: BoxFit.contain,
                fallbackWidget: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.adaptiveCyan(context),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.smart_toy_rounded,
                    color: isDark ? Colors.black : Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            Builder(
              builder: (_) {
                final isJersey = ArcadeStyle.activeFontFamily == 'Jersey10';
                const tightHeight = TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'FESTIVAL',
                      textHeightBehavior: tightHeight,
                      style: ArcadeStyle.pixel(
                        fontSize: isJersey ? 16 : 13.5,
                        height: isJersey ? 0.86 : 1.0,
                        letterSpacing: 0.6,
                        color: isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightCyan,
                        shadows: isDark ? ArcadeStyle.cyanGlow : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'BUDDY',
                      textHeightBehavior: tightHeight,
                      style: ArcadeStyle.pixel(
                        fontSize: isJersey ? 18 : 15.5,
                        height: isJersey ? 0.86 : 1.0,
                        letterSpacing: 0.8,
                        color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                        shadows: isDark ? ArcadeStyle.magentaGlow : null,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
        actions: [
          // 0. Live Offline / Low-Signal Connectivity Indicator (hidden when online)
          NetworkStatusIndicator(
            onBackOnline: () => appState.refreshFromBackend(),
          ),

          // 1. Neon Glowing Heart Icon (Favorites Filter — Discover tab only)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: _kIosFluidCurve,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: anim, child: child),
            ),
            child: (!isOrganizer && safeIndex == 0)
                ? IconButton(
                    key: const ValueKey('discover_heart'),
                    tooltip: 'Saved Favorites',
                    onPressed: () {
                      setState(() {
                        _showFavoritesOnly = !_showFavoritesOnly;
                      });
                    },
                    icon: Icon(
                      _showFavoritesOnly
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isDark
                          ? ArcadeStyle.magentaHot
                          : ArcadeStyle.daylightMagenta,
                      size: 24,
                      shadows: isDark
                          ? const [
                              Shadow(color: Color(0xFFFF04AD), blurRadius: 10),
                            ]
                          : null,
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('no_heart')),
          ),

          // 2. Neon Glowing Notifications Bell Icon
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _openNotificationsSheet(context),
            icon: Badge(
              backgroundColor: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
              textColor: Colors.black,
              isLabelVisible: appState.pendingAnnouncements.isNotEmpty ||
                  appState
                      .pendingNotificationsForRole(
                        appState.isOrganizerAuthenticated ? 'organizer' : 'visitor',
                      )
                      .isNotEmpty,
              child: Icon(
                Icons.notifications_none_rounded,
                size: 24,
                color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                shadows: isDark
                    ? const [
                        Shadow(color: Color(0xFFFFCC00), blurRadius: 10),
                      ]
                    : null,
              ),
            ),
          ),

          // 3. Neon Glowing Profile Avatar Icon (with uploaded Profile Picture if set)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Profile & Security',
              onPressed: _openProfileScreen,
              icon: Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                ),
                foregroundDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ArcadeStyle.magenta,
                    width: 1.8,
                  ),
                ),
                child: () {
                  final avatarBytes = appState.isVisitorAuthenticated
                      ? decodeBase64Cached(appState.visitorAvatarBase64)
                      : null;
                  if (avatarBytes != null) {
                    return ClipOval(
                      child: Image.memory(
                        avatarBytes,
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      ),
                    );
                  }
                  return const Icon(
                    Icons.person_outline_rounded,
                    size: 20,
                    color: ArcadeStyle.magenta,
                    shadows: [
                      Shadow(color: Color(0xFFA855F7), blurRadius: 8),
                    ],
                  );
                }(),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          NotificationListener<ScrollUpdateNotification>(
            onNotification: (notification) {
              if (notification.metrics.axis != Axis.vertical) return false;
              final delta = notification.scrollDelta ?? 0.0;
              final pixels = notification.metrics.pixels;
              if (pixels <= 8 && _navMinimizedNotifier.value) {
                _navMinimizedNotifier.value = false;
              } else if (delta > 4.0 &&
                  pixels > 24 &&
                  !_navMinimizedNotifier.value) {
                _navMinimizedNotifier.value = true;
              } else if (delta < -4.0 && _navMinimizedNotifier.value) {
                _navMinimizedNotifier.value = false;
              }
              return false;
            },
            child: RepaintBoundary(
              child: PageView(
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (page) {
                  if (_isAnimatingTabTap) return;
                  _navMinimizedNotifier.value = false;
                  setState(() {
                    if (_currentIndex != page) {
                      _ticketSwipeResetCounter++;
                    }
                    _currentIndex = page;
                  });
                  appState.recordUserActivity();
                },
                children: bodyChildren,
              ),
            ),
          ),
          // Floating walking AI Buddy + iOS Liquid Glass pill navigation bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IgnorePointer(
                    ignoring: !_favToastVisible,
                    child: AnimatedSlide(
                      offset: _favToastVisible ? Offset.zero : const Offset(0, 0.25),
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: _favToastVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        child: _favToastText == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                child: Material(
                                  color: isDark
                                      ? const Color(0xFF26213D)
                                      : const Color(0xFFE5E1EE),
                                  borderRadius: BorderRadius.circular(14),
                                  elevation: 6,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _favToastText!,
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white
                                                  : ArcadeStyle.daylightText,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (_favToastFestivalId != null)
                                          GestureDetector(
                                            onTap: () {
                                              final id = _favToastFestivalId!;
                                              _favToastTimer?.cancel();
                                              HapticFeedback.selectionClick();
                                              widget.appState.toggleFavorite(id);
                                              setState(() => _favToastVisible = false);
                                            },
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                              child: Text(
                                                'Undo',
                                                style: TextStyle(
                                                  color: isDark
                                                      ? ArcadeStyle.cyan
                                                      : const Color(0xFF1D4ED8),
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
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
                  ),
Row(
                    children: [
                      Expanded(
                        child: RepaintBoundary(
                          child: AnimatedAiBuddy(
                            size: 40,
                            userRole: widget.appState.isOrganizerAuthenticated
                                ? 'organizer'
                                : widget.appState.isVisitorAuthenticated
                                    ? 'visitor'
                                    : 'guest',
                            userName: widget.appState.isOrganizerAuthenticated
                                ? widget.appState.organizerName
                                : widget.appState.isVisitorAuthenticated
                                    ? widget.appState.visitorName
                                    : null,
                            onTap: () {
                              AiBuddyChatSheet.show(
                                context,
                                appState: widget.appState,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  ValueListenableBuilder<bool>(
                    valueListenable: _navMinimizedNotifier,
                    builder: (context, isMinimized, _) => LiquidGlassNavBar(
                      selectedIndex: safeIndex,
                      pageController: _pageController,
                      isMinimized: isMinimized,
                      onExpandRequested: () =>
                          _navMinimizedNotifier.value = false,
                      items: isOrganizer
                          ? [
                              LiquidGlassNavItem(
                                tooltip: 'Published',
                                iconBuilder: (sel, color) => Icon(
                                  sel
                                      ? Icons.inventory_2_rounded
                                      : Icons.inventory_2_outlined,
                                  color: color,
                                  size: 24,
                                ),
                                onTap: () => _onTabSelected(0),
                              ),
                              LiquidGlassNavItem(
                                tooltip: 'Create',
                                iconBuilder: (sel, color) => Icon(
                                  sel
                                      ? Icons.add_box_rounded
                                      : Icons.add_box_outlined,
                                  color: color,
                                  size: 24,
                                ),
                                onTap: () => _onTabSelected(1),
                              ),
                              LiquidGlassNavItem(
                                tooltip: 'Ticket Check',
                                iconBuilder: (sel, color) => Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: color,
                                  size: 24,
                                ),
                                onTap: () => _onTabSelected(2),
                              ),
                              LiquidGlassNavItem(
                                tooltip: 'More',
                                isSelectable: false,
                                iconBuilder: (sel, color) => Icon(
                                  Icons.more_horiz_rounded,
                                  color: color,
                                  size: 25,
                                ),
                                onTap: () => _openThreeDotSettingsMenu(),
                              ),
                            ]
                          : [
                              LiquidGlassNavItem(
                                tooltip: 'Discover',
                                iconBuilder: (sel, color) => CustomPaint(
                                  size: const Size(24, 24),
                                  painter: PixelCompassPainter(
                                    color: color,
                                    isSelected: sel,
                                  ),
                                ),
                                onTap: () => _onTabSelected(0),
                              ),
                              LiquidGlassNavItem(
                                tooltip: 'Tickets',
                                iconBuilder: (sel, color) => Icon(
                                  sel
                                      ? Icons.confirmation_number_rounded
                                      : Icons.confirmation_number_outlined,
                                  color: color,
                                  size: 24,
                                ),
                                onTap: () => _onTabSelected(1),
                              ),
                              if (showCommunity)
                                LiquidGlassNavItem(
                                  tooltip: 'Community',
                                  iconBuilder: (sel, color) => Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      CustomPaint(
                                        size: const Size(26, 22),
                                        painter: PixelCommunityPainter(
                                          color: color,
                                        ),
                                      ),
                                      if (appState.totalUnreadChatCount > 0)
                                        Positioned(
                                          right: -4,
                                          top: -3,
                                          child: Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? ArcadeStyle.magentaHot
                                                  : ArcadeStyle.daylightMagenta,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: (isDark
                                                          ? ArcadeStyle.magentaHot
                                                          : ArcadeStyle.daylightMagenta)
                                                      .withValues(alpha: 0.85),
                                                  blurRadius: 8,
                                                  spreadRadius: 1.5,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  onTap: () => _onTabSelected(2),
                                ),
                              LiquidGlassNavItem(
                                tooltip: 'More',
                                isSelectable: false,
                                iconBuilder: (sel, color) => Icon(
                                  Icons.more_horiz_rounded,
                                  color: color,
                                  size: 25,
                                ),
                                onTap: () => _openThreeDotSettingsMenu(),
                              ),
                            ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // TAB 1 (ORGANIZER VIEW): "PUBLISHED" TAB SHOWING ALL PUBLISHED & PENDING FESTIVALS
  // ============================================================================
  Widget _buildOrganizerPublishedTab(BuildContext context) {
    final appState = widget.appState;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAccountApproved = appState.isCurrentOrganizerApproved;

    // Strictly only festivals bound to THIS organizer account (no admin/other organizer leakage)
    final approved = appState.myOrganizerPublishedFestivals;
    final pending = appState.myOrganizerPendingFestivals;

    final cardFill = ArcadeStyle.adaptiveCard(context);
    final textPrimary = ArcadeStyle.adaptiveText(context);
    final textSecondary = ArcadeStyle.adaptiveTextSecondary(context);
    final accentYellow = ArcadeStyle.adaptiveYellow(context);
    final accentMagenta = ArcadeStyle.adaptiveMagenta(context);
    final accentGreen = ArcadeStyle.adaptiveGreen(context);
    final accentAmber = isDark ? Colors.amber : ArcadeStyle.daylightYellow;

    return RefreshIndicator(
      onRefresh: () async {
        await appState.refreshFromBackend();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          // Header Card
          PixelCard(
            strokeColor: isAccountApproved ? accentMagenta : accentAmber,
            strokeWidth: 2.0,
            fillColor: cardFill,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (isAccountApproved ? accentMagenta : accentAmber).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isAccountApproved ? accentMagenta : accentAmber,
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    isAccountApproved ? Icons.stadium_rounded : Icons.hourglass_top_rounded,
                    color: isAccountApproved ? accentMagenta : accentAmber,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appState.organizerName,
                        style: ArcadeStyle.pixel(
                          color: accentYellow,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAccountApproved
                            ? 'Approved ✓ • ${approved.length} Live • ${pending.length} Pending'
                            : '⏳ Pending Admin Approval — Pull down to refresh',
                        style: ArcadeStyle.pixel(
                          color: textSecondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // If Organizer Account is NOT yet approved by Admin, show Pending Account Approval Notice
          if (!isAccountApproved) ...[
            PixelCard(
              strokeColor: accentAmber,
              strokeWidth: 1.8,
              fillColor: cardFill,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.pending_actions_rounded, color: accentAmber, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'ORGANIZER PENDING APPROVAL',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: accentAmber,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Your KVK registration has been sent to the Admin Panel.\n\nYou can explore the app, but publishing new events will unlock once an administrator approves your organizer profile.',
                    style: ArcadeStyle.body(fontSize: 12, color: textSecondary),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: ArcadeStyle.adaptiveCyan(context),
                        ),
                        foregroundColor: ArcadeStyle.adaptiveCyan(context),
                      ),
                      onPressed: () async {
                        await appState.refreshFromBackend();
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text(
                        'CHECK STATUS NOW',
                        style: ArcadeStyle.pixel(
                          fontSize: 9.5,
                          color: ArcadeStyle.adaptiveCyan(context),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Pending Approvals Section
          Row(
            children: [
              Icon(Icons.pending_actions_rounded, color: accentAmber, size: 18),
              const SizedBox(width: 8),
              Text(
                'PENDING APPROVAL (${pending.length})',
                style: ArcadeStyle.pixel(
                  fontSize: 10.5,
                  color: accentAmber,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (pending.isEmpty)
            PixelCard(
              strokeColor: isDark
                  ? ArcadeStyle.cyan.withValues(alpha: 0.4)
                  : ArcadeStyle.daylightTicketYellow.withValues(alpha: 0.9),
              strokeWidth: 1.2,
              fillColor: cardFill,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: accentGreen, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'No events pending admin approval right now.',
                      style: ArcadeStyle.pixel(color: textSecondary, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            )
          else
            ...pending.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PixelCard(
                  strokeColor: accentAmber.withValues(alpha: 0.75),
                  strokeWidth: 1.5,
                  fillColor: cardFill,
                  padding: const EdgeInsets.all(12),
                  onTap: () => _openFestivalDetails(f),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: buildFestivalBannerImage(
                            f.bannerImagePath,
                            fallbackWidget: Container(
                              color: accentAmber.withValues(alpha: 0.2),
                              child: Icon(Icons.hourglass_top_rounded, color: accentAmber),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.name,
                              style: ArcadeStyle.pixel(
                                fontSize: 11,
                                color: textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${f.city} • ${f.dates} • €${f.priceEur.toStringAsFixed(0)}',
                              style: ArcadeStyle.body(fontSize: 11, color: textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: accentAmber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: accentAmber, width: 1),
                        ),
                        child: Text(
                          'PENDING',
                          style: ArcadeStyle.pixel(fontSize: 8.5, color: accentAmber, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 24),

          // Live Published Section
          Row(
            children: [
              Icon(Icons.verified_rounded, color: accentGreen, size: 18),
              const SizedBox(width: 8),
              Text(
                'LIVE FESTIVALS (${approved.length})',
                style: ArcadeStyle.pixel(
                  fontSize: 10.5,
                  color: accentGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (approved.isEmpty)
            PixelCard(
              strokeColor: accentMagenta.withValues(alpha: 0.45),
              strokeWidth: 1.2,
              fillColor: cardFill,
              padding: const EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'No published festivals yet for your account. Tap "Create" to submit a new event!',
                  style: ArcadeStyle.pixel(color: textSecondary, fontSize: 9.5),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ...approved.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PixelCard(
                  strokeColor: isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta,
                  strokeWidth: 1.8,
                  fillColor: cardFill,
                  padding: const EdgeInsets.all(12),
                  onTap: () => _openFestivalDetails(f),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: buildFestivalBannerImage(
                            f.bannerImagePath,
                            fallbackWidget: Container(
                              color: f.primaryColor.withValues(alpha: 0.2),
                              child: Icon(f.coverIcon, color: f.primaryColor),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.name,
                              style: ArcadeStyle.pixel(
                                fontSize: 11.5,
                                color: textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${f.city} • ${f.dates} • €${f.priceEur.toStringAsFixed(0)}',
                              style: ArcadeStyle.body(fontSize: 11, color: textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: accentGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: accentGreen, width: 1),
                        ),
                        child: Text(
                          'LIVE',
                          style: ArcadeStyle.pixel(fontSize: 8.5, color: accentGreen, fontWeight: FontWeight.bold),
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

  // ============================================================================
  // TAB 1: CLEAN, FLASHY VISUAL DISCOVERY FEED (POWERED BY SEARCH & FILTERS)
  // ============================================================================
  Widget _buildSimpleVisualDiscoverTab(BuildContext context) {
    final appState = widget.appState;

    // Apply the robust search & filter engine
    final filteredFestivals = _searchFilter.apply(
      appState.approvedFestivals,
      _searchCtrl.text,
    ).where((f) {
      if (_showFavoritesOnly && !appState.isFavorite(f.id)) {
        return false;
      }
      if (_selectedGenreFilter != null) {
        final matchesGenre = f.genres.any((g) => g.toLowerCase() == _selectedGenreFilter!.toLowerCase());
        final matchesCategory = f.categoryLabel.toLowerCase() == _selectedGenreFilter!.toLowerCase();
        if (!matchesGenre && !matchesCategory) return false;
      }
      return true;
    }).toList();

    if (_showTrendingOnly) {
      filteredFestivals.sort((a, b) {
        final favA = appState.isFavorite(a.id) ? 1 : 0;
        final favB = appState.isFavorite(b.id) ? 1 : 0;
        if (favA != favB) return favB.compareTo(favA);
        return b.lineup.length.compareTo(a.lineup.length);
      });
    }

    return RefreshIndicator(
      onRefresh: () async {
        await widget.appState.refreshFromBackend();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 130),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
        // Sleek Search Bar with Filter System (Festivals, Cities, Genres & Lineups)
        TextField(
          controller: _searchCtrl,
          textInputAction: TextInputAction.search,
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark ? Colors.white : ArcadeStyle.daylightText,
            fontSize: 14,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              appState.addRecentSearch(value);
            }
          },
          decoration: InputDecoration(
            hintText: 'Search festivals, artists, or cities...',
            hintStyle: ArcadeStyle.pixel(
              fontSize: 10,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white54
                  : ArcadeStyle.daylightTextSecondary,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: Theme.of(context).brightness == Brightness.dark
                  ? ArcadeStyle.cyan
                  : ArcadeStyle.daylightCyan,
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchCtrl.text.isNotEmpty)
                  IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                    icon: Icon(
                      Icons.clear_rounded,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? ArcadeStyle.cyan
                          : ArcadeStyle.daylightCyan,
                      size: 20,
                    ),
                  ),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Sort Festivals',
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                      onPressed: () => _openSortPickerSheet(context),
                      icon: SizedBox(
                        width: 20,
                        height: 20,
                        child: CustomPaint(
                          painter: _SortDescendingIconPainter(
                            color: _searchFilter.sortBy != 'recommended'
                                ? (Theme.of(context).brightness == Brightness.dark
                                    ? ArcadeStyle.yellow
                                    : ArcadeStyle.daylightYellow)
                                : (Theme.of(context).brightness == Brightness.dark
                                    ? ArcadeStyle.cyan
                                    : ArcadeStyle.daylightCyan),
                          ),
                        ),
                      ),
                    ),
                    if (_searchFilter.sortBy != 'recommended')
                      Positioned(
                        top: 6,
                        right: 4,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: ArcadeStyle.yellow,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Filter Festivals',
                      padding: const EdgeInsets.only(right: 6),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
                      onPressed: () => _openSearchFilter(),
                      icon: Icon(
                        Icons.tune_rounded,
                        color: _searchFilter.hasActiveFilters
                            ? (Theme.of(context).brightness == Brightness.dark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow)
                            : (Theme.of(context).brightness == Brightness.dark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan),
                        size: 20,
                      ),
                    ),
                    if (_searchFilter.hasActiveFilters)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: ArcadeStyle.magentaHot,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: ArcadeStyle.magentaHot, blurRadius: 4, spreadRadius: 1),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            filled: true,
            fillColor: Theme.of(context).brightness == Brightness.dark
                ? ArcadeStyle.background
                : Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: _searchFilter.hasActiveFilters
                    ? (Theme.of(context).brightness == Brightness.dark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow)
                    : (Theme.of(context).brightness == Brightness.dark ? ArcadeStyle.cyan : const Color(0xFFCBD5E1)),
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: Theme.of(context).brightness == Brightness.dark
                    ? ArcadeStyle.cyanBright
                    : ArcadeStyle.daylightCyan,
                width: 2,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          ),
        ),

        // Active Filter Indicators / Clear Pill
        if (_searchFilter.hasActiveFilters) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ArcadeStyle.magentaHot.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ArcadeStyle.magentaHot, width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.tune_rounded, size: 13, color: ArcadeStyle.magentaHot),
                    const SizedBox(width: 5),
                    Text(
                      '${_searchFilter.activeFilterCount} Active Filter${_searchFilter.activeFilterCount > 1 ? "s" : ""}',
                      style: ArcadeStyle.pixel(
                        fontSize: 10,
                        color: ArcadeStyle.yellow,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => setState(() => _searchFilter.reset()),
                child: Text(
                  'Reset Filters',
                  style: ArcadeStyle.pixel(
                    fontSize: 10.5,
                    color: ArcadeStyle.adaptiveCyan(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 14),

        // Discover Action Pills: All Fest., Trending, plus up to 3 recent searches
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildVibePill(
                context,
                label: 'All Fest.',
                isSelected: !_showFavoritesOnly &&
                    !_showTrendingOnly &&
                    _searchCtrl.text.trim().isEmpty &&
                    _selectedGenreFilter == null &&
                    _searchFilter.sortBy == 'recommended' &&
                    !_searchFilter.hasActiveFilters,
                onTap: () => setState(() {
                  _showFavoritesOnly = false;
                  _showTrendingOnly = false;
                  _selectedGenreFilter = null;
                  _searchCtrl.clear();
                  _searchFilter.reset();
                }),
              ),
              _buildVibePill(
                context,
                label: '🔥 Trending',
                isSelected: _showTrendingOnly,
                onTap: () => setState(() {
                  _showTrendingOnly = !_showTrendingOnly;
                  if (_showTrendingOnly) {
                    _showFavoritesOnly = false;
                  }
                }),
              ),
              ...appState.recentSearches.map(
                (term) => _buildVibePill(
                  context,
                  label: term,
                  isSelected: _searchCtrl.text.trim().toLowerCase() == term.toLowerCase(),
                  onTap: () {
                    setState(() {
                      if (_searchCtrl.text.trim().toLowerCase() == term.toLowerCase()) {
                        _searchCtrl.clear();
                      } else {
                        _searchCtrl.text = term;
                      }
                    });
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        if (filteredFestivals.isEmpty)
          Card(
            color: ArcadeStyle.adaptiveCard(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: ArcadeStyle.adaptiveMagenta(context),
                width: 1.5,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    _showFavoritesOnly
                        ? Icons.favorite_border_rounded
                        : Icons.tune_rounded,
                    size: 40,
                    color: _showFavoritesOnly
                        ? ArcadeStyle.adaptiveMagenta(context)
                        : ArcadeStyle.adaptiveCyan(context),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _showFavoritesOnly
                        ? 'No favorite festivals yet'
                        : 'No festivals match your search & filters',
                    textAlign: TextAlign.center,
                    style: ArcadeStyle.pixel(
                      fontSize: 12,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : ArcadeStyle.daylightText,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (_showFavoritesOnly) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Tap the heart icon on any festival to save it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white70
                            : ArcadeStyle.daylightTextSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcadeStyle.yellow,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () {
                      setState(() {
                        _showFavoritesOnly = false;
                        _selectedGenreFilter = null;
                        _searchCtrl.clear();
                        _searchFilter.reset();
                      });
                    },
                    child: Text(
                      _showFavoritesOnly
                          ? 'Show All Festivals'
                          : 'Reset All Filters',
                      style: ArcadeStyle.pixel(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Scrollable Feed of Flashy Visual Festival Cards
        ...filteredFestivals.map(
          (fest) => KeyedSubtree(
            key: ValueKey(fest.id),
            child: _buildVisualFestivalThumbnailCard(context, fest),
          ),
        ),

        const SizedBox(height: 16),
      ],
    ),
  );
}

  void _openSortPickerSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = <({String key, String title, IconData icon})>[
      (key: 'recommended', title: 'Recommended (Default)', icon: Icons.star_border_rounded),
      (key: 'price_asc', title: 'Price: Low to High', icon: Icons.euro_rounded),
      (key: 'price_desc', title: 'Price: High to Low', icon: Icons.euro_rounded),
      (key: 'date_asc', title: 'Date (Soonest First)', icon: Icons.calendar_month_rounded),
      (key: 'time_asc', title: 'Time (Earliest First)', icon: Icons.sort_rounded),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(
          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightTicketYellow,
          width: 2,
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SORT FESTIVALS',
                style: ArcadeStyle.pixel(
                  fontSize: 11,
                  color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              ...options.map((opt) {
                final selected = _searchFilter.sortBy == opt.key;
                return ListTile(
                  leading: Icon(
                    opt.icon,
                    color: selected
                        ? (isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow)
                        : (isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary),
                  ),
                  title: Text(
                    opt.title,
                    style: ArcadeStyle.body(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? (isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow)
                          : (isDark ? Colors.white : ArcadeStyle.daylightText),
                    ),
                  ),
                  trailing: selected
                      ? Icon(
                          Icons.check_rounded,
                          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        )
                      : null,
                  onTap: () {
                    setState(() => _searchFilter.sortBy = opt.key);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVibePill(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? ArcadeStyle.yellow
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? ArcadeStyle.yellow
                  : (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightTicketYellow),
              width: 1.2,
            ),
          ),
          child: Text(
            label,
            style: ArcadeStyle.pixel(
              fontSize: 11.5,
              color: isSelected
                  ? Colors.black
                  : (isDark ? Colors.white : ArcadeStyle.daylightText),
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVisualFestivalThumbnailCard(
    BuildContext context,
    Festival festival,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isFav = widget.appState.isFavorite(festival.id);
    final cleanQuery = AppState.sanitizeAndValidateInput(
      _searchCtrl.text,
      maxLength: 80,
    ).toLowerCase();
    final matchingArtists = cleanQuery.isEmpty
        ? <String>[]
        : festival.lineup
            .where((s) => s.artist.toLowerCase().contains(cleanQuery))
            .map((s) => s.artist)
            .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: isDark ? 16 : 20),
      child: Container(
        decoration: isDark
            ? null
            : const BoxDecoration(
                boxShadow: ArcadeStyle.daylightCardShadow,
              ),
        child: PixelCard(
          strokeColor: isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta,
          strokeWidth: isDark ? 2.8 : 2.0,
          fillColor: isDark ? Colors.transparent : ArcadeStyle.daylightCard,
          stepSize: 6.0,
          padding: EdgeInsets.all(isDark ? 12 : 14),
          onTap: () => _openFestivalDetails(festival),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. TOP: Festival Name (prominent heading) + calm secondary Favorite Heart
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    festival.name,
                    style: ArcadeStyle.pixel(
                      fontSize: isDark ? 13 : 14.5,
                      color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightText,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _toggleFavoriteWithFeedback(festival),
                  child: Container(
                    padding: EdgeInsets.all(isDark ? 3 : 6),
                    decoration: isDark
                        ? null
                        : BoxDecoration(
                            color: isFav
                                ? ArcadeStyle.daylightMagenta.withValues(alpha: 0.12)
                                : ArcadeStyle.daylightBackground,
                            shape: BoxShape.circle,
                          ),
                    child: Icon(
                      isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isDark
                          ? ArcadeStyle.magentaHot
                          : (isFav
                              ? ArcadeStyle.daylightMagenta
                              : ArcadeStyle.daylightTextSecondary),
                      size: 24,
                      shadows: isDark
                          ? const [
                              Shadow(color: Color(0xFFFF04AD), blurRadius: 6),
                            ]
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: isDark ? 10 : 12),

            // 2. MIDDLE: Prominent Festival Banner Artwork (primary visual attraction)
            ClipRRect(
              borderRadius: BorderRadius.circular(isDark ? 10 : 12),
              child: SizedBox(
                width: double.infinity,
                height: isDark ? 140 : 154,
                child: buildFestivalBannerImage(
                  festival.bannerImagePath,
                  fit: BoxFit.cover,
                  fallbackWidget: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          festival.primaryColor,
                          festival.secondaryColor,
                          const Color(0xFF0D0B18),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: CustomPaint(
                      painter: _FestivalThumbnailPosterPainter(
                        seed: festival.id.hashCode,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: isDark ? 10 : 13),

            // 3. BELOW THE BANNER: Supporting Dates/Location & Yellow Price CTA
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Dates (supporting info)
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightCyan,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              festival.dates,
                              style: ArcadeStyle.pixel(
                                fontSize: isDark ? 11 : 10.5,
                                color: isDark
                                    ? Colors.white
                                    : ArcadeStyle.daylightTextSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Location (supporting info)
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              festival.city,
                              style: ArcadeStyle.pixel(
                                fontSize: isDark ? 11 : 10.5,
                                color: isDark
                                    ? Colors.white
                                    : ArcadeStyle.daylightTextSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: isDark ? 10 : 14),

                // Yellow Buy Pill Button
                GestureDetector(
                  onTap: () => _openFestivalDetails(festival),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDark ? 16 : 18,
                      vertical: isDark ? 8 : 10,
                    ),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.adaptiveCtaYellow(context),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: isDark
                          ? const [
                              BoxShadow(color: Color(0x66FFCC00), blurRadius: 6),
                            ]
                          : ArcadeStyle.daylightButtonShadow,
                    ),
                    child: Text(
                      '€${festival.priceEur.toInt()}',
                      style: ArcadeStyle.pixel(
                        fontSize: 11,
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // If user searched for an artist and it matched this festival's lineup, highlight it!
            if (matchingArtists.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: ArcadeStyle.magenta.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.music_note_rounded,
                      size: 13,
                      color: ArcadeStyle.magentaHot,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Lineup Match: ${matchingArtists.join(", ")}',
                        style: ArcadeStyle.pixel(
                          fontSize: 11,
                          color: isDark
                              ? ArcadeStyle.cyanLight
                              : ArcadeStyle.daylightCyan,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }

  void _openTicketFullScreenModal(UserTicket ticket) {
    final fest = widget.appState.allFestivals.firstWhere(
      (f) => f.id == ticket.festivalId,
      orElse: () => widget.appState.allFestivals.first,
    );
    DigitalPassSheet.show(context, ticket: ticket, festival: fest);
  }

  // ============================================================================
  // TAB 2: TICKETS & SAVED FESTIVALS
  // ============================================================================
  Widget _buildSavedAndTicketsTab(BuildContext context) {
    final appState = widget.appState;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final myTickets = appState.currentUserTickets;
    final pastTickets = appState.pastUserTickets;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
      children: [
        Text(
          'My Tickets',
          style: ArcadeStyle.pixel(
            fontSize: 14,
            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (!appState.isLoggedIn)
          PixelCard(
            strokeColor: isDark
                ? ArcadeStyle.cyan
                : ArcadeStyle.daylightTicketYellow,
            strokeWidth: 2.0,
            fillColor: Colors.transparent,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 40,
                  color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                ),
                const SizedBox(height: 10),
                Text(
                  'Sign in to view your passes',
                  style: ArcadeStyle.pixel(
                    fontSize: 11,
                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Open the Profile tab to sign in so purchased festival passes sync cleanly to your account.',
                  textAlign: TextAlign.center,
                  style: ArcadeStyle.pixel(
                    fontSize: 10,
                    color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          )
        else if (myTickets.isEmpty)
          PixelCard(
            strokeColor: isDark
                ? ArcadeStyle.cyan
                : ArcadeStyle.daylightTicketYellow,
            strokeWidth: 2.0,
            fillColor: Colors.transparent,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  Icons.confirmation_number_outlined,
                  size: 40,
                  color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                  shadows: isDark
                      ? const [
                          Shadow(color: Color(0xFF00FFFF), blurRadius: 10),
                        ]
                      : null,
                ),
                const SizedBox(height: 10),
                Text(
                  'No festival passes yet',
                  style: ArcadeStyle.pixel(
                    fontSize: 11,
                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap any festival in Discover and click "Buy" to link your pass here.',
                  textAlign: TextAlign.center,
                  style: ArcadeStyle.pixel(
                    fontSize: 10,
                    color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          )
        else
          ...myTickets.map(
            (tkt) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PixelCard(
                strokeColor: ArcadeStyle.magenta,
                strokeWidth: 2.2,
                fillColor: Colors.transparent,
                padding: const EdgeInsets.all(12),
                onTap: () => _openTicketFullScreenModal(tkt),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.magenta.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ArcadeStyle.magenta),
                      ),
                      child: Icon(
                        Icons.qr_code_2_rounded,
                        color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tkt.festivalName,
                            style: ArcadeStyle.pixel(
                              fontSize: 12,
                              color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${tkt.dates} • ${tkt.city}',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: isDark ? Colors.white : ArcadeStyle.daylightText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pass ID: ${tkt.ticketId}',
                            style: ArcadeStyle.pixel(
                              fontSize: 9,
                              color: isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightCyan,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text(
          'Past Events (${pastTickets.length})',
          style: ArcadeStyle.pixel(
            fontSize: 14,
            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (pastTickets.isEmpty)
          PixelCard(
            strokeColor: isDark
                ? ArcadeStyle.cyan.withValues(alpha: 0.4)
                : ArcadeStyle.daylightTicketYellow.withValues(alpha: 0.85),
            strokeWidth: 1.5,
            fillColor: Colors.transparent,
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(
                'No past event tickets yet.',
                textAlign: TextAlign.center,
                style: ArcadeStyle.pixel(
                  fontSize: 10,
                  color: isDark ? Colors.white60 : ArcadeStyle.daylightTextSecondary,
                  height: 1.4,
                ),
              ),
            ),
          )
        else
          ...pastTickets.map(
            (tkt) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _SwipeToDeleteTicketCard(
                key: ValueKey('past_tkt_${tkt.ticketId}'),
                resetVersion: _ticketSwipeResetCounter,
                onDelete: () => appState.deletePastTicket(tkt.ticketId),
                child: PixelCard(
                  strokeColor: isDark
                      ? ArcadeStyle.cyan.withValues(alpha: 0.6)
                      : ArcadeStyle.daylightTicketYellow.withValues(alpha: 0.9),
                  strokeWidth: 1.8,
                  fillColor: Colors.transparent,
                  padding: const EdgeInsets.all(12),
                  onTap: () => _openTicketFullScreenModal(tkt),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightTicketYellow).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightTicketYellow).withValues(alpha: 0.7),
                          ),
                        ),
                        child: Icon(
                          Icons.qr_code_2_rounded,
                          color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightYellow,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tkt.festivalName,
                                    style: ArcadeStyle.pixel(
                                      fontSize: 12,
                                      color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ArcadeStyle.green.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: ArcadeStyle.green, width: 1),
                                  ),
                                  child: Text(
                                    'Attended ✓',
                                    style: ArcadeStyle.pixel(fontSize: 8, color: ArcadeStyle.green),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${tkt.dates} • ${tkt.city}',
                              style: ArcadeStyle.pixel(
                                fontSize: 10,
                                color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Pass ID: ${tkt.ticketId}',
                              style: ArcadeStyle.pixel(
                                fontSize: 9,
                                color: isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightYellow,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightYellow,
                        size: 24,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FestivalThumbnailPosterPainter extends CustomPainter {
  const _FestivalThumbnailPosterPainter({required this.seed});
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(seed);

    final glowPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(size.width * 0.8, size.height * 0.25),
      70,
      glowPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.2, size.height * 0.7),
      50,
      glowPaint,
    );

    final barPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    for (double x = 24; x < size.width - 24; x += 12) {
      final barH = 12.0 + rnd.nextDouble() * 48.0;
      canvas.drawLine(
        Offset(x, size.height * 0.55 - barH / 2),
        Offset(x, size.height * 0.55 + barH / 2),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FestivalThumbnailPosterPainter oldDelegate) =>
      oldDelegate.seed != seed;
}

/// Applies subtle GPU scale + opacity depth to PageView tabs as they glide.
class _FluidTabPage extends StatelessWidget {
  const _FluidTabPage({
    required this.pageController,
    required this.index,
    required this.child,
  });

  final PageController pageController;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pageController,
      child: child,
      builder: (context, cachedChild) {
        double dist = 0.0;
        if (pageController.hasClients &&
            pageController.positions.length == 1 &&
            pageController.position.haveDimensions) {
          final page = pageController.page ?? index.toDouble();
          dist = (page - index).abs().clamp(0.0, 1.0);
        }
        final scale = 1.0 - dist * 0.035;
        final opacity = 1.0 - dist * 0.28;
        return Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: opacity,
            child: cachedChild,
          ),
        );
      },
    );
  }
}

/// Keeps tabs alive across swipes so PageView does not drop frames or rebuild
class _KeepAliveTab extends StatefulWidget {
  final Widget child;
  const _KeepAliveTab({required this.child});

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Gmail-style swipe left/right to reveal a red Delete button for Past Event tickets.
class _SwipeToDeleteTicketCard extends StatefulWidget {
  const _SwipeToDeleteTicketCard({
    super.key,
    required this.child,
    required this.onDelete,
    required this.resetVersion,
  });

  final Widget child;
  final VoidCallback onDelete;
  final int resetVersion;

  @override
  State<_SwipeToDeleteTicketCard> createState() =>
      _SwipeToDeleteTicketCardState();
}

class _SwipeToDeleteTicketCardState extends State<_SwipeToDeleteTicketCard> {
  double _offset = 0.0;
  bool _suppressAnim = false;
  static const double _revealExtent = 76.0;

  @override
  void didUpdateWidget(covariant _SwipeToDeleteTicketCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetVersion != widget.resetVersion && _offset != 0.0) {
      _suppressAnim = true;
      _offset = 0.0;
    }
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _suppressAnim = false;
      _offset = (_offset + details.delta.dx)
          .clamp(-_revealExtent, _revealExtent);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    setState(() {
      _suppressAnim = false;
      if (_offset.abs() > _revealExtent * 0.45) {
        _offset = _offset.isNegative ? -_revealExtent : _revealExtent;
      } else {
        _offset = 0.0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRevealed = _offset.abs() >= _revealExtent * 0.45;
    final alignRight = _offset < 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment:
                  alignRight ? Alignment.centerRight : Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: IconButton(
                tooltip: 'Delete Past Ticket',
                onPressed: isRevealed ? widget.onDelete : null,
                icon: const Icon(
                  Icons.delete_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
          ),
          GestureDetector(
            onHorizontalDragUpdate: _onHorizontalDragUpdate,
            onHorizontalDragEnd: _onHorizontalDragEnd,
            onTap: isRevealed
                ? () => setState(() {
                      _suppressAnim = false;
                      _offset = 0.0;
                    })
                : null,
            child: AnimatedContainer(
              duration:
                  _suppressAnim ? Duration.zero : const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(_offset, 0, 0),
              child: Container(
                color: Theme.of(context).brightness == Brightness.dark
                    ? ArcadeStyle.background
                    : ArcadeStyle.daylightBackground,
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom sort icon matching the reference: downward arrow on the left
/// and 4 descending horizontal bars on the right.
class _SortDescendingIconPainter extends CustomPainter {
  const _SortDescendingIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Downward arrow on the left
    final ax = s * 0.24;
    canvas.drawLine(Offset(ax, s * 0.16), Offset(ax, s * 0.82), stroke);
    final head = Path()
      ..moveTo(ax - s * 0.13, s * 0.68)
      ..lineTo(ax, s * 0.84)
      ..lineTo(ax + s * 0.13, s * 0.68);
    canvas.drawPath(head, stroke);

    // 4 descending horizontal bars on the right
    final bx = s * 0.48;
    const ys = [0.20, 0.41, 0.62, 0.83];
    const ws = [0.42, 0.33, 0.24, 0.15];
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(
        Offset(bx, s * ys[i]),
        Offset(bx + s * ws[i], s * ys[i]),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SortDescendingIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
