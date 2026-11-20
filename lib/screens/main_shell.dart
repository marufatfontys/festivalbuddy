import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import 'festival_detail_screen.dart';
import 'friends_chat_screen.dart';
import 'organizer_studio_and_scanner.dart';
import 'profile_security_screen.dart';
import 'settings_personalize_sheet.dart';
import '../widgets/festival_banner_image.dart';
import '../widgets/ai_buddy_chat_sheet.dart';
import '../widgets/search_filter_sheet.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../theme/figma_assets.dart';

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
  late final PageController _pageController;
  final _searchCtrl = TextEditingController();
  SearchFilterState _searchFilter = SearchFilterState();
  String? _selectedGenreFilter;
  bool _showFavoritesOnly = false;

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
    _pageController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNotificationsSheet(BuildContext context) {
    final appState = widget.appState;
    final role = appState.isOrganizerAuthenticated ? 'organizer' : 'visitor';
    final userNotifs = appState.notifications
        .where((n) => n.targetRole == role || n.targetRole == 'all')
        .toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ArcadeStyle.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: ArcadeStyle.magenta, width: 2),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded, color: ArcadeStyle.magenta, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    'PUSH NOTIFICATIONS',
                    style: ArcadeStyle.pixel(
                      fontSize: 11,
                      color: ArcadeStyle.yellow,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            Expanded(
              child: userNotifs.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.notifications_off_outlined, size: 40, color: Colors.white30),
                          const SizedBox(height: 12),
                          Text(
                            'NO NOTIFICATIONS YET',
                            style: ArcadeStyle.pixel(
                              fontSize: 9,
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            role == 'organizer'
                                ? 'You will be notified when your festival or account is approved.'
                                : 'You will be notified when newly approved festivals drop!',
                            style: ArcadeStyle.body(fontSize: 11, color: Colors.white38),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: userNotifs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final notif = userNotifs[idx];
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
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
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  Text(
                                    '${notif.timestamp.hour.toString().padLeft(2, '0')}:${notif.timestamp.minute.toString().padLeft(2, '0')}',
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                notif.body,
                                style: const TextStyle(fontSize: 12.5, height: 1.4),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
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
        setState(() => _currentIndex = 0);
        if (_pageController.hasClients) {
          _pageController.animateToPage(
            0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOutCubic,
          );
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

  Widget _buildArcadeTabItem({
    required Widget icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        splashColor: ArcadeStyle.yellow.withValues(alpha: 0.2),
        highlightColor: ArcadeStyle.cyan.withValues(alpha: 0.15),
        radius: 32,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 28, child: Center(child: icon)),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ArcadeStyle.pixel(
                  fontSize: 10,
                  color: isSelected ? ArcadeStyle.yellow : Colors.white,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onTabSelected(int idx) {
    widget.appState.recordUserActivity();
    if (_currentIndex == idx) return;
    setState(() => _currentIndex = idx);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        idx,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    // Requirement 1: Guest mode and Visitor mode MUST show Discover tab!
    // Only an explicitly authenticated Organizer sees the "Published" tab.
    final isOrganizer = appState.isOrganizerAuthenticated;
    final showCommunity = appState.canShowCommunityTab;

    final bodyChildren = <Widget>[
      if (isOrganizer) ...[
        _KeepAliveTab(child: _buildOrganizerPublishedTab(context)),
        _KeepAliveTab(
          child: OrganizerCreateStudioScreen(
            appState: appState,
            onEventSubmitted: () {
              setState(() => _currentIndex = 0);
              if (_pageController.hasClients) {
                _pageController.animateToPage(
                  0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                );
              }
            },
          ),
        ),
        _KeepAliveTab(child: OrganizerTicketCheckScreen(appState: appState)),
      ] else ...[
        _KeepAliveTab(child: _buildSimpleVisualDiscoverTab(context)),
        _KeepAliveTab(child: _buildSavedAndTicketsTab(context)),
        if (showCommunity) _KeepAliveTab(child: FriendsChatScreen(appState: appState)),
      ],
    ];

    final maxBodyIndex = bodyChildren.isNotEmpty ? bodyChildren.length - 1 : 0;
    final safeIndex = _currentIndex.clamp(0, maxBodyIndex);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: buildFestivalBannerImage(
                FigmaAssets.buddyLogoDataUri,
                fit: BoxFit.contain,
                fallbackWidget: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.cyan,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.smart_toy_rounded,
                    color: Colors.black,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'FESTIVAL',
                  style: ArcadeStyle.pixel(
                    fontSize: 12,
                    color: ArcadeStyle.cyanLight,
                    shadows: ArcadeStyle.cyanGlow,
                  ),
                ),
                Text(
                  'BUDDY',
                  style: ArcadeStyle.pixel(
                    fontSize: 14,
                    color: ArcadeStyle.magentaHot,
                    shadows: ArcadeStyle.magentaGlow,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // 1. Neon Glowing Heart Icon (Favorites Filter)
          IconButton(
            tooltip: 'Saved Favorites',
            onPressed: () {
              setState(() {
                _showFavoritesOnly = !_showFavoritesOnly;
              });
            },
            icon: Icon(
              _showFavoritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: ArcadeStyle.magentaHot,
              size: 24,
              shadows: const [
                Shadow(color: Color(0xFFFF04AD), blurRadius: 10),
              ],
            ),
          ),

          // 2. Neon Glowing Notifications Bell Icon
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _openNotificationsSheet(context),
            icon: Badge(
              backgroundColor: ArcadeStyle.yellow,
              textColor: Colors.black,
              isLabelVisible: appState.notifications.any((n) {
                final role = appState.isOrganizerAuthenticated ? 'organizer' : 'visitor';
                return n.targetRole == role || n.targetRole == 'all';
              }),
              child: const Icon(
                Icons.notifications_none_rounded,
                size: 24,
                color: ArcadeStyle.yellow,
                shadows: [
                  Shadow(color: Color(0xFFFFCC00), blurRadius: 10),
                ],
              ),
            ),
          ),

          // 3. Neon Glowing Profile Avatar Icon
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Profile & Security',
              onPressed: _openProfileScreen,
              icon: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ArcadeStyle.magenta,
                    width: 1.8,
                  ),
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  size: 20,
                  color: ArcadeStyle.magenta,
                  shadows: [
                    Shadow(color: Color(0xFFA855F7), blurRadius: 8),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: PageView(
        controller: _pageController,
        physics: const BouncingScrollPhysics(),
        onPageChanged: (page) {
          setState(() => _currentIndex = page);
          appState.recordUserActivity();
        },
        children: bodyChildren,
      ),
      bottomNavigationBar: Container(
        color: ArcadeStyle.background,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Permanent AI Buddy Banner above tabs on ALL pages
              // Exact 852:237 aspect ratio extracted directly from Figma SVG ensures pixel-perfect proportion
              GestureDetector(
                onTap: () => AiBuddyChatSheet.show(context),
                child: SizedBox(
                  width: double.infinity,
                  height: (MediaQuery.sizeOf(context).width * (185 / 852)).clamp(78.0, 98.0),
                  child: buildFestivalBannerImage(
                    FigmaAssets.aiBuddyBannerDataUri,
                    fit: BoxFit.fill,
                    fallbackWidget: Container(
                      color: const Color(0xFF080713),
                      child: const Center(
                        child: Icon(Icons.smart_toy_rounded, color: ArcadeStyle.cyan, size: 36),
                      ),
                    ),
                  ),
                ),
              ),
              // Sleek, compact bottom navigation tab row matching Figma (snug against Chat Buddy)
              Padding(
                padding: const EdgeInsets.only(top: 1, bottom: 3),
                child: Row(
                  children: [
                    if (isOrganizer) ...[
                      _buildArcadeTabItem(
                        icon: Icon(
                          Icons.inventory_2_outlined,
                          color: safeIndex == 0 ? ArcadeStyle.yellow : ArcadeStyle.cyan,
                          size: 22,
                        ),
                        label: 'Published',
                        isSelected: safeIndex == 0,
                        onTap: () => _onTabSelected(0),
                      ),
                      _buildArcadeTabItem(
                        icon: Icon(
                          Icons.add_box_outlined,
                          color: safeIndex == 1 ? ArcadeStyle.yellow : ArcadeStyle.cyan,
                          size: 22,
                        ),
                        label: 'Create Studio',
                        isSelected: safeIndex == 1,
                        onTap: () => _onTabSelected(1),
                      ),
                      _buildArcadeTabItem(
                        icon: Icon(
                          Icons.qr_code_scanner_rounded,
                          color: safeIndex == 2 ? ArcadeStyle.yellow : ArcadeStyle.cyan,
                          size: 22,
                        ),
                        label: 'Ticket Check',
                        isSelected: safeIndex == 2,
                        onTap: () => _onTabSelected(2),
                      ),
                      _buildArcadeTabItem(
                        icon: const Icon(
                          Icons.more_horiz_rounded,
                          color: ArcadeStyle.magentaHot,
                          size: 24,
                        ),
                        label: 'More',
                        isSelected: false,
                        onTap: () => _openThreeDotSettingsMenu(),
                      ),
                    ] else ...[
                      // Discover Tab (Custom Pixel Compass - Never tree-shaken)
                      _buildArcadeTabItem(
                        icon: CustomPaint(
                          size: const Size(24, 24),
                          painter: PixelCompassPainter(
                            color: safeIndex == 0 ? ArcadeStyle.yellow : ArcadeStyle.yellow.withValues(alpha: 0.7),
                            isSelected: safeIndex == 0,
                          ),
                        ),
                        label: 'Discover',
                        isSelected: safeIndex == 0,
                        onTap: () => _onTabSelected(0),
                      ),
                      // Tickets Tab
                      _buildArcadeTabItem(
                        icon: Icon(
                          Icons.confirmation_number_outlined,
                          color: safeIndex == 1 ? ArcadeStyle.yellow : ArcadeStyle.cyan,
                          size: 22,
                        ),
                        label: 'Tickets',
                        isSelected: safeIndex == 1,
                        onTap: () => _onTabSelected(1),
                      ),
                      // Community Tab (Custom Pixel People - Never tree-shaken)
                      if (showCommunity)
                        _buildArcadeTabItem(
                          icon: CustomPaint(
                            size: const Size(26, 22),
                            painter: PixelCommunityPainter(
                              color: safeIndex == 2 ? ArcadeStyle.yellow : ArcadeStyle.cyan,
                            ),
                          ),
                          label: 'Community',
                          isSelected: safeIndex == 2,
                          onTap: () => _onTabSelected(2),
                        ),
                      // More Tab
                      _buildArcadeTabItem(
                        icon: const Icon(
                          Icons.more_horiz_rounded,
                          color: ArcadeStyle.magentaHot,
                          size: 24,
                        ),
                        label: 'More',
                        isSelected: false,
                        onTap: () => _openThreeDotSettingsMenu(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // TAB 1 (ORGANIZER VIEW): "PUBLISHED" TAB SHOWING ALL PUBLISHED & PENDING FESTIVALS
  // ============================================================================
  Widget _buildOrganizerPublishedTab(BuildContext context) {
    final appState = widget.appState;
    final isAccountApproved = appState.isCurrentOrganizerApproved;
    final allFestivals = appState.allFestivals;

    // Filter festivals owned or published by this organizer
    final orgName = appState.organizerName.toLowerCase();
    final orgFestivals = allFestivals.where((f) {
      return f.organizerName.toLowerCase().contains(orgName) ||
          f.id.contains('custom') ||
          f.id.contains('fest_greenpulse');
    }).toList();

    final approved = orgFestivals.where((f) => f.isApprovedByAdmin).toList();
    final pending = orgFestivals.where((f) => !f.isApprovedByAdmin).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await appState.refreshFromBackend();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isAccountApproved
                    ? const [Color(0xFF7C3AED), Color(0xFFFF2E93)]
                    : [Colors.amber.shade800, Colors.deepOrange.shade700],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isAccountApproved ? Icons.stadium_rounded : Icons.hourglass_top_rounded,
                    color: Colors.white,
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
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isAccountApproved
                            ? 'Account Approved ✓ • ${approved.length} Live • ${pending.length} Pending'
                            : '⏳ Account Pending Admin Approval — Pull down to refresh status',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Colors.amber, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.pending_actions_rounded, color: Colors.amber),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Organizer Account Pending Approval',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Your KVK registration and Government ID application has been sent to the Admin Panel (pending_organizer_accounts database).\n\nYou can navigate through the app, but publishing new festival events is locked until an administrator approves your organizer account.',
                      style: TextStyle(fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await appState.refreshFromBackend();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Check Approval Status Now'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Pending Approvals Section
          Row(
            children: [
              const Icon(Icons.pending_actions_rounded, color: Colors.amber, size: 18),
              const SizedBox(width: 8),
              Text(
                'Pending Admin Approval (${pending.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (pending.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF10B981), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'All your festivals have been approved and published to the public Discover feed!',
                        style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...pending.map(
              (f) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.amber.withValues(alpha: 0.5)),
                ),
                child: ListTile(
                  onTap: () => _openFestivalDetails(f),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: buildFestivalBannerImage(
                        f.bannerImagePath,
                        fallbackWidget: Container(
                          color: Colors.amber.withValues(alpha: 0.2),
                          child: const Icon(Icons.hourglass_top_rounded, color: Colors.amber),
                        ),
                      ),
                    ),
                  ),
                  title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${f.city} • ${f.dates} • €${f.priceEur.toStringAsFixed(0)}\nStatus: Awaiting Admin Verification',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Pending',
                      style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  ),
                ),
              ),
            ),

          const SizedBox(height: 24),

          // Live Published Section
          Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 18),
              const SizedBox(width: 8),
              Text(
                'Live Published Festivals (${approved.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (approved.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'No published festivals yet. Submit a new event to publish!',
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                  ),
                ),
              ),
            )
          else
            ...approved.map(
              (f) => Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  onTap: () => _openFestivalDetails(f),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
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
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(f.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Public Live',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontWeight: FontWeight.bold,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    '${f.city} • ${f.dates} • €${f.priceEur.toStringAsFixed(0)} • ${f.ticketsSoldInApp} tickets reserved',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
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

    return RefreshIndicator(
      onRefresh: () async {
        await widget.appState.refreshFromBackend();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
        // Sleek Search Bar with Filter System (Festivals, Cities, Genres & Lineups)
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search festivals, artists, or cities...',
            hintStyle: ArcadeStyle.pixel(
              fontSize: 11,
              color: Colors.white54,
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: ArcadeStyle.cyan),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchCtrl.text.isNotEmpty)
                  IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.clear_rounded, color: ArcadeStyle.cyan, size: 20),
                  ),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Filter Festivals',
                      onPressed: () => _openSearchFilter(),
                      icon: Icon(
                        Icons.tune_rounded,
                        color: _searchFilter.hasActiveFilters ? ArcadeStyle.yellow : ArcadeStyle.cyan,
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
            fillColor: ArcadeStyle.background,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: _searchFilter.hasActiveFilters ? ArcadeStyle.yellow : ArcadeStyle.cyan,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(color: ArcadeStyle.cyanBright, width: 2),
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
                    color: ArcadeStyle.cyan,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 14),

        // Simple Genre Pills matching Figma + Filter Pill
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildVibePill(
                context,
                label: 'All Fest.',
                isSelected: _selectedGenreFilter == null,
                onTap: () => setState(() => _selectedGenreFilter = null),
              ),
              _buildVibePill(
                context,
                label: 'Music',
                isSelected: _selectedGenreFilter == 'Music',
                onTap: () => setState(() {
                  _selectedGenreFilter =
                      _selectedGenreFilter == 'Music' ? null : 'Music';
                }),
              ),
              _buildVibePill(
                context,
                label: 'Arts',
                isSelected: _selectedGenreFilter == 'Arts',
                onTap: () => setState(() {
                  _selectedGenreFilter =
                      _selectedGenreFilter == 'Arts' ? null : 'Arts';
                }),
              ),
              _buildVibePill(
                context,
                label: 'Food',
                isSelected: _selectedGenreFilter == 'Food',
                onTap: () => setState(() {
                  _selectedGenreFilter =
                      _selectedGenreFilter == 'Food' ? null : 'Food';
                }),
              ),
              _buildVibePill(
                context,
                label: 'Filters',
                isSelected: _searchFilter.hasActiveFilters,
                onTap: () => _openSearchFilter(),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        if (filteredFestivals.isEmpty)
          Card(
            color: ArcadeStyle.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: ArcadeStyle.magenta, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.tune_rounded,
                    size: 40,
                    color: ArcadeStyle.cyan,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No festivals match your search & filters',
                    style: ArcadeStyle.pixel(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcadeStyle.yellow,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () {
                      setState(() {
                        _selectedGenreFilter = null;
                        _searchCtrl.clear();
                        _searchFilter.reset();
                      });
                    },
                    child: Text(
                      'Reset All Filters',
                      style: ArcadeStyle.pixel(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Scrollable Feed of Flashy Visual Festival Cards
        ...filteredFestivals.map(
          (fest) => _buildVisualFestivalThumbnailCard(context, fest),
        ),

        const SizedBox(height: 16),
      ],
    ),
  );
}

  Widget _buildVibePill(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? ArcadeStyle.yellow : ArcadeStyle.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? ArcadeStyle.yellow : ArcadeStyle.cyan,
              width: 1.2,
            ),
          ),
          child: Text(
            label,
            style: ArcadeStyle.pixel(
              fontSize: 11.5,
              color: isSelected ? Colors.black : Colors.white,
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
      padding: const EdgeInsets.only(bottom: 16),
      child: PixelCard(
        strokeColor: ArcadeStyle.magenta,
        strokeWidth: 2.8,
        fillColor: ArcadeStyle.background,
        stepSize: 6.0,
        padding: const EdgeInsets.all(12),
        onTap: () => _openFestivalDetails(festival),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. TOP: Festival Name on top of banner + Favorite Heart
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    festival.name,
                    style: ArcadeStyle.pixel(
                      fontSize: 13,
                      color: ArcadeStyle.yellow,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: () => widget.appState.toggleFavorite(festival.id),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: ArcadeStyle.magentaHot,
                      size: 20,
                      shadows: const [
                        Shadow(color: Color(0xFFFF04AD), blurRadius: 6),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 2. MIDDLE: Prominent Festival Banner Artwork (Full card width, tall and clear!)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: double.infinity,
                height: 140,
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
            const SizedBox(height: 10),

            // 3. BELOW THE BANNER: Dates, Location & Yellow Buy Button
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Dates
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: ArcadeStyle.cyanLight,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              festival.dates,
                              style: ArcadeStyle.pixel(
                                fontSize: 11,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Location
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 13,
                            color: ArcadeStyle.magentaHot,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              festival.city,
                              style: ArcadeStyle.pixel(
                                fontSize: 11,
                                color: Colors.white,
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
                const SizedBox(width: 10),

                // Yellow Buy Pill Button
                GestureDetector(
                  onTap: () => _openFestivalDetails(festival),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.yellow,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(color: Color(0x66FFCC00), blurRadius: 6),
                      ],
                    ),
                    child: Text(
                      '€${festival.priceEur.toInt()}-Buy',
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
                          color: ArcadeStyle.cyanLight,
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
    );
  }

  void _openTicketFullScreenModal(UserTicket ticket) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildTicketFullScreenView(ctx, ticket),
    );
  }

  Widget _buildTicketFullScreenView(BuildContext ctx, UserTicket ticket) {
    final theme = Theme.of(ctx);
    final isDark = theme.brightness == Brightness.dark;
    final fest = widget.appState.allFestivals.firstWhere(
      (f) => f.id == ticket.festivalId,
      orElse: () => widget.appState.allFestivals.first,
    );

    return Container(
      height: MediaQuery.of(ctx).size.height * 0.90,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131124) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(
          color: const Color(0xFF7C3AED).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          // Header Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFFFF2E93)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.confirmation_number_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Official Digital Pass',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Ticket Body
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              children: [
                // Top Visual Header Card
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [fest.primaryColor, fest.secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: fest.primaryColor.withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      if (fest.bannerImagePath != null)
                        Positioned.fill(
                          child: buildFestivalBannerImage(fest.bannerImagePath, fit: BoxFit.cover),
                        ),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: fest.bannerImagePath != null
                              ? LinearGradient(
                                  colors: [
                                    Colors.black.withValues(alpha: 0.8),
                                    Colors.black.withValues(alpha: 0.4),
                                  ],
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                )
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            ticket.dates,
                            style: ArcadeStyle.pixel(
                              fontSize: 11,
                              color: ArcadeStyle.yellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: ArcadeStyle.cyan.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: ArcadeStyle.cyan, width: 1),
                            ),
                            child: Text(
                              ticket.ticketId,
                              style: ArcadeStyle.pixel(
                                fontSize: 9,
                                color: ArcadeStyle.cyan,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        ticket.festivalName,
                        style: ArcadeStyle.pixel(
                          fontSize: 15,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

                const SizedBox(height: 24),

                // Large Central Retro Neon QR Code Section
                Center(
                  child: PixelCard(
                    strokeColor: ArcadeStyle.magentaHot,
                    strokeWidth: 2.2,
                    fillColor: const Color(0xFF0D0B18),
                    stepSize: 6.0,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CustomPaint(
                          size: const Size(200, 200),
                          painter: _TicketQrCodePainter(seed: ticket.ticketId.hashCode),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'HOLD NEAR GATE SCANNER',
                          style: ArcadeStyle.pixel(
                            fontSize: 10,
                            color: ArcadeStyle.cyan,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Attendee Details
                PixelCard(
                  strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.5),
                  strokeWidth: 1.5,
                  fillColor: const Color(0xFF131124),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Name',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: Colors.white70,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              ticket.ownerName,
                              style: ArcadeStyle.pixel(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 18, color: Colors.white12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Shuttle Pass',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: Colors.white70,
                            ),
                          ),
                          Text(
                            ticket.includesFreeShuttlePass ? 'Yes' : 'No',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: ticket.includesFreeShuttlePass ? ArcadeStyle.green : Colors.white60,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 18, color: Colors.white12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Reusable Cup',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: Colors.white70,
                            ),
                          ),
                          Text(
                            ticket.reusableCupTokenIncluded ? '1' : '0',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: ArcadeStyle.yellow,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Venue & Location Details Section at Bottom (Clickable to open Maps)
                PixelCard(
                  strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.6),
                  strokeWidth: 1.5,
                  fillColor: const Color(0xFF131124),
                  padding: const EdgeInsets.all(16),
                  onTap: () async {
                    final query = Uri.encodeComponent('${fest.name}, ${fest.venueAddress}, ${fest.city}');
                    final appleMapsUrl = Uri.parse('https://maps.apple.com/?q=$query');
                    final googleMapsUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
                    if (await canLaunchUrl(appleMapsUrl)) {
                      await launchUrl(appleMapsUrl, mode: LaunchMode.externalApplication);
                    } else if (await canLaunchUrl(googleMapsUrl)) {
                      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
                    }
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.location_on_rounded, color: ArcadeStyle.magentaHot, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Venue & Location',
                                style: ArcadeStyle.pixel(
                                  fontSize: 11,
                                  color: ArcadeStyle.yellow,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: ArcadeStyle.magenta.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: ArcadeStyle.magenta, width: 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Maps',
                                  style: ArcadeStyle.pixel(fontSize: 8, color: ArcadeStyle.magentaHot),
                                ),
                                const SizedBox(width: 3),
                                const Icon(Icons.open_in_new_rounded, size: 10, color: ArcadeStyle.magentaHot),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        fest.venueAddress,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${fest.city} • ${fest.publicTransportInfo}',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // TAB 2: TICKETS & SAVED FESTIVALS
  // ============================================================================
  Widget _buildSavedAndTicketsTab(BuildContext context) {
    final appState = widget.appState;
    final myTickets = appState.currentUserTickets;
    final pastTickets = appState.pastUserTickets;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Text(
          'My Tickets',
          style: ArcadeStyle.pixel(
            fontSize: 14,
            color: ArcadeStyle.yellow,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (myTickets.isEmpty)
          PixelCard(
            strokeColor: ArcadeStyle.cyan,
            strokeWidth: 2.0,
            fillColor: ArcadeStyle.background,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(
                  Icons.confirmation_number_outlined,
                  size: 40,
                  color: ArcadeStyle.cyan,
                  shadows: [
                    Shadow(color: Color(0xFF00FFFF), blurRadius: 10),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'No festival passes yet',
                  style: ArcadeStyle.pixel(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap any festival in Discover and click "Buy" to link your pass here.',
                  textAlign: TextAlign.center,
                  style: ArcadeStyle.pixel(
                    fontSize: 10,
                    color: Colors.white70,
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
                fillColor: ArcadeStyle.background,
                padding: const EdgeInsets.all(12),
                onTap: () => _openTicketFullScreenModal(tkt),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.magenta.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ArcadeStyle.magenta),
                      ),
                      child: const Icon(
                        Icons.qr_code_2_rounded,
                        color: ArcadeStyle.yellow,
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
                              color: ArcadeStyle.yellow,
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
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pass ID: ${tkt.ticketId}',
                            style: ArcadeStyle.pixel(
                              fontSize: 9,
                              color: ArcadeStyle.cyanLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: ArcadeStyle.cyan,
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
            color: ArcadeStyle.yellow,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (pastTickets.isEmpty)
          PixelCard(
            strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.4),
            strokeWidth: 1.5,
            fillColor: ArcadeStyle.background,
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Text(
                'No past event tickets yet.',
                textAlign: TextAlign.center,
                style: ArcadeStyle.pixel(
                  fontSize: 10,
                  color: Colors.white60,
                  height: 1.4,
                ),
              ),
            ),
          )
        else
          ...pastTickets.map(
            (tkt) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PixelCard(
                strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.6),
                strokeWidth: 1.8,
                fillColor: ArcadeStyle.background,
                padding: const EdgeInsets.all(12),
                onTap: () => _openTicketFullScreenModal(tkt),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.cyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5)),
                      ),
                      child: const Icon(
                        Icons.qr_code_2_rounded,
                        color: ArcadeStyle.cyan,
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
                                    color: Colors.white,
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
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pass ID: ${tkt.ticketId}',
                            style: ArcadeStyle.pixel(
                              fontSize: 9,
                              color: ArcadeStyle.cyanLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: ArcadeStyle.cyan,
                      size: 24,
                    ),
                  ],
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

class _TicketQrCodePainter extends CustomPainter {
  const _TicketQrCodePainter({required this.seed});
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final magentaPaint = Paint()
      ..color = ArcadeStyle.magentaHot
      ..style = PaintingStyle.fill;
    final cyanPaint = Paint()
      ..color = ArcadeStyle.cyan
      ..style = PaintingStyle.fill;
    final darkPaint = Paint()
      ..color = const Color(0xFF0D0B18)
      ..style = PaintingStyle.fill;

    final cellW = size.width / 16;
    final cellH = size.height / 16;
    final rnd = Random(seed);

    void drawMarker(double startX, double startY) {
      canvas.drawRect(Rect.fromLTWH(startX, startY, cellW * 4, cellH * 4), magentaPaint);
      canvas.drawRect(Rect.fromLTWH(startX + cellW, startY + cellH, cellW * 2, cellH * 2), darkPaint);
      canvas.drawRect(Rect.fromLTWH(startX + cellW * 1.3, startY + cellH * 1.3, cellW * 1.4, cellH * 1.4), cyanPaint);
    }

    drawMarker(0, 0);
    drawMarker(size.width - cellW * 4, 0);
    drawMarker(0, size.height - cellH * 4);

    for (int r = 0; r < 16; r++) {
      for (int c = 0; c < 16; c++) {
        final inTopLeft = r < 5 && c < 5;
        final inTopRight = r < 5 && c > 10;
        final inBottomLeft = r > 10 && c < 5;
        if (!inTopLeft && !inTopRight && !inBottomLeft) {
          if (rnd.nextDouble() > 0.45) {
            canvas.drawRect(
              Rect.fromLTWH(c * cellW + 0.5, r * cellH + 0.5, cellW - 1, cellH - 1),
              rnd.nextBool() ? cyanPaint : Paint()..color = ArcadeStyle.cyanLight,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TicketQrCodePainter oldDelegate) =>
      oldDelegate.seed != seed;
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
