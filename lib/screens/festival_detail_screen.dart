import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import 'companion_view.dart';
import '../widgets/festival_banner_image.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../widgets/digital_pass_sheet.dart';
import '../widgets/weather_forecast_card.dart';

class FestivalDetailScreen extends StatefulWidget {
  const FestivalDetailScreen({
    super.key,
    required this.appState,
    required this.festivalId,
    this.initialTab = 0,
  });

  final AppState appState;
  final String festivalId;
  final int initialTab;

  @override
  State<FestivalDetailScreen> createState() => _FestivalDetailScreenState();
}

class _FestivalDetailScreenState extends State<FestivalDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _hasLoadedVenueMap = false;

  @override
  void initState() {
    super.initState();
    _hasLoadedVenueMap = widget.initialTab == 1;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (_tabController.index == 1 && !_hasLoadedVenueMap) {
        // Defer Mapbox native mount slightly so the pill slide glides at 120fps
        Future.delayed(const Duration(milliseconds: 220), () {
          if (mounted && !_hasLoadedVenueMap) {
            setState(() => _hasLoadedVenueMap = true);
          }
        });
      }
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openTicketCheckoutSheet(Festival festival) {
    if (!widget.appState.isLoggedIn ||
        widget.appState.authSessionToken == null ||
        widget.appState.authSessionToken!.isEmpty) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sign In Required'),
          content: const Text(
            'Please sign in from the Profile tab to purchase a festival pass bound to your account.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    bool isSubmitting = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.confirmation_number_rounded, color: festival.primaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Get Festival Pass',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  festival.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${festival.dates} • ${festival.city}'),
                trailing: Text(
                  '€${festival.priceEur.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  Chip(
                    avatar: Icon(Icons.directions_bus_rounded, size: 16),
                    label: Text('Free Shuttle Pass'),
                  ),
                  Chip(
                    avatar: Icon(Icons.local_drink_rounded, size: 16),
                    label: Text('1x Reusable Cup Token'),
                  ),
                  Chip(
                    avatar: Icon(Icons.qr_code_2_rounded, size: 16),
                    label: Text('Instant QR Pass'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF2E93),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          setSheetState(() => isSubmitting = true);
                          final ticket = await widget.appState
                              .purchaseTicketForCurrentUser(festival);
                          if (!ctx.mounted) return;
                          if (ticket == null) {
                            setSheetState(() => isSubmitting = false);
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not save ticket to server. Please check your connection and try again.',
                                ),
                              ),
                            );
                            return;
                          }
                          Navigator.pop(ctx);
                          if (!mounted) return;
                          _openTicketFullScreenPreview(context, ticket, festival);
                        },
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.qr_code_2_rounded),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Text(
                      isSubmitting
                          ? 'Saving Pass...'
                          : 'Confirm Pass • €${festival.priceEur.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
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

  void _openTicketFullScreenPreview(
      BuildContext context, UserTicket ticket, Festival festival) {
    DigitalPassSheet.show(context, ticket: ticket, festival: festival);
  }







  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final festival = widget.appState.allFestivals.firstWhere(
          (f) => f.id == widget.festivalId,
          orElse: () => widget.appState.allFestivals.first,
        );
        final isFav = widget.appState.isFavorite(festival.id);
        final recommendation = widget.appState
            .getRecommendedFestivals()
            .where((r) => r.festival.id == festival.id)
            .firstOrNull;

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final activeTab = _tabController.index;
        final isMapTab = activeTab == 1;
        final topInset = MediaQuery.paddingOf(context).top;

        return Scaffold(
          backgroundColor: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
          extendBodyBehindAppBar: true,
          extendBody: isMapTab,
          body: Stack(
            children: [
              // Main 3-tab content: Map tab is true edge-to-edge fullscreen;
              // Info & Lineup tabs sit cleanly below the header.
              Positioned.fill(
                child: TabBarView(
                  controller: _tabController,
                  physics: isMapTab
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: topInset + 108),
                      child: _buildOverviewTab(context, festival, recommendation),
                    ),
                    _hasLoadedVenueMap
                        ? CompanionView(
                            appState: widget.appState,
                            festival: festival,
                            showFestivalSelector: false,
                            embeddedFullScreen: true,
                          )
                        : Center(
                            child: CircularProgressIndicator(
                              color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
                            ),
                          ),
                    Padding(
                      padding: EdgeInsets.only(top: topInset + 108),
                      child: _buildLineupTab(context, festival),
                    ),
                  ],
                ),
              ),

              // Top Header: floats transparently over the fullscreen Map,
              // solid background on Description & Lineup tabs.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  color: isMapTab
                      ? Colors.transparent
                      : (isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        isMapTab ? 8 : 4,
                        12,
                        isMapTab ? 4 : 8,
                      ),
                      child: isMapTab
                          ? Row(
                              children: [
                                Material(
                                  color: const Color(0xFF131124).withValues(alpha: 0.88),
                                  shape: CircleBorder(
                                    side: BorderSide(
                                      color: Colors.white.withValues(alpha: 0.22),
                                      width: 1.2,
                                    ),
                                  ),
                                  elevation: 6,
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => Navigator.of(context).pop(),
                                    child: const SizedBox(
                                      width: 42,
                                      height: 42,
                                      child: Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildIconPillTabBar(context, isDark, floating: true),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: 44,
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: Text(
                                          '<',
                                          style: ArcadeStyle.pixel(
                                            fontSize: 20,
                                            color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        onPressed: () => Navigator.of(context).pop(),
                                      ),
                                      Expanded(
                                        child: Text(
                                          festival.name,
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: ArcadeStyle.pixel(
                                            fontSize: 14,
                                            color: isDark
                                                ? ArcadeStyle.yellow
                                                : ArcadeStyle.daylightYellow,
                                            fontWeight: FontWeight.bold,
                                            shadows: isDark ? ArcadeStyle.yellowGlow : null,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            widget.appState.toggleFavorite(festival.id),
                                        icon: Icon(
                                          isFav
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: isFav
                                              ? (isDark
                                                  ? ArcadeStyle.magentaHot
                                                  : ArcadeStyle.daylightMagenta)
                                              : ArcadeStyle.magenta,
                                          size: 26,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: _buildIconPillTabBar(context, isDark),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: activeTab != 0
              ? null
              : SafeArea(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '€${festival.priceEur.toInt()}',
                          style: ArcadeStyle.pixel(
                            fontSize: 20,
                            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${festival.capacity - festival.ticketsSoldInApp} Ticket Left',
                          style: ArcadeStyle.pixel(
                            fontSize: 11,
                            color: isDark ? Colors.white : ArcadeStyle.daylightText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openTicketCheckoutSheet(festival),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.yellow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Buy',
                        style: ArcadeStyle.pixel(
                          fontSize: 15,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverviewTab(
    BuildContext context,
    Festival festival,
    RecommendationResult? recommendation,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        // 1. Stepped Pixel Card at top matching Figma
        PixelCard(
          strokeColor: ArcadeStyle.magenta,
          strokeWidth: 3.0,
          fillColor: Colors.transparent,
          stepSize: 7.0,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top: Festival Name on top of banner
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      festival.name,
                      style: ArcadeStyle.pixel(
                        fontSize: 13,
                        color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.appState.activeRole == UserRole.organizer ||
                      widget.appState.activeRole == UserRole.admin)
                    IconButton.filledTonal(
                      tooltip: 'Change Banner',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.photo_camera_rounded, size: 14),
                      onPressed: () async {
                        final picker = ImagePicker();
                        final img = await picker.pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 1200,
                          maxHeight: 800,
                          imageQuality: 75,
                        );
                        if (img != null) {
                          widget.appState.updateFestivalBanner(festival.id, img.path);
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Middle: Full-width Visual Artwork with rounded corners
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
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Bottom: Dates, Location & Buy Button
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 13,
                              color: isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightCyan,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                festival.dates,
                                style: ArcadeStyle.pixel(
                                  fontSize: 11,
                                  color: isDark ? Colors.white : ArcadeStyle.daylightText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 13,
                              color: isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                festival.city,
                                style: ArcadeStyle.pixel(
                                  fontSize: 11,
                                  color: isDark ? Colors.white : ArcadeStyle.daylightText,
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
                  GestureDetector(
                    onTap: () => _openTicketCheckoutSheet(festival),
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
            ],
          ),
        ),

        const SizedBox(height: 22),

        // 2. Festival Description Section
        Text(
          'Festival Description',
          style: ArcadeStyle.pixel(
            fontSize: 14,
            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          festival.tagline.isNotEmpty
              ? festival.tagline
              : '${festival.name} brings two unforgettable days of live music, great food, and festival energy. Discover new artists, enjoy the atmosphere, and make memories with your friends.',
          style: ArcadeStyle.body(
            fontSize: 13,
            color: isDark ? Colors.white : ArcadeStyle.daylightText,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 22),

        // 3. How to get there Box (Cyan border, transparent interior)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? ArcadeStyle.cyanBright : ArcadeStyle.daylightCyan,
              width: 1.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How to get there',
                style: ArcadeStyle.pixel(
                  fontSize: 13,
                  color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _openInExternalMaps(
                  festival.latitude,
                  festival.longitude,
                  festival.venueAddress,
                ),
                child: _buildPixelBullet(
                  '📍 Location · ${festival.venueAddress.trim().isNotEmpty ? festival.venueAddress : '${festival.city}, Netherlands'}',
                ),
              ),
              const SizedBox(height: 8),
              _buildPixelBullet(
                '🚆 Public transport · ${festival.publicTransportInfo.trim().isNotEmpty ? festival.publicTransportInfo : 'Trains and buses nearby'}',
              ),
              const SizedBox(height: 8),
              _buildPixelBullet(
                '🚌 Shuttle & Bikes · ${festival.festivalTransportOffer.trim().isNotEmpty ? festival.festivalTransportOffer : 'Festival shuttle & guarded bike parking'}',
              ),
              const SizedBox(height: 8),
              _buildPixelBullet('🅿 Parking · Guarded bike hub & park parking nearby'),
              const SizedBox(height: 14),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _tabController.animateTo(1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: (isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '⌖ Open venue map',
                          style: ArcadeStyle.pixel(
                            fontSize: 11,
                            color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                          size: 12,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // 4. Minimal Weather + AI Tips Section
        WeatherForecastCard(festival: festival),

        const SizedBox(height: 22),

        // 5. Green commitments Section (Clear Interactive Buttons)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🌱 Green commitments',
              style: ArcadeStyle.pixel(
                fontSize: 13,
                color: isDark ? ArcadeStyle.green : ArcadeStyle.daylightGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Small actions for a cleaner, safer festival.',
              style: ArcadeStyle.pixel(
                fontSize: 10,
                color: isDark ? ArcadeStyle.green : ArcadeStyle.daylightGreen,
              ),
            ),
            const SizedBox(height: 14),
            _buildGreenCommitmentTile(
              'Reuse & recycle',
              '100% circular cups & sorting points',
              Icons.recycling_rounded,
            ),
            _buildGreenCommitmentTile(
              'Refill water',
              'Free drinking water across the venue',
              Icons.water_drop_rounded,
            ),
            _buildGreenCommitmentTile(
              'Greener travel',
              'Zero-emission shuttles & bike hubs',
              Icons.directions_bus_rounded,
            ),
            _buildGreenCommitmentTile(
              'First aid & sensory',
              '24/7 Red Cross & calm chill space',
              Icons.medical_services_rounded,
            ),
          ],
        ),

        const SizedBox(height: 24),

        // 5. Big Action Button: Open Venue Map & Lineup
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _tabController.animateTo(1),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: ArcadeStyle.magenta,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Color(0x66CB30E0), blurRadius: 8),
                ],
              ),
              child: Center(
                child: Text(
                  'Open Venue Map & Lineup',
                  style: ArcadeStyle.pixel(
                    fontSize: 13,
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPixelBullet(String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text,
      style: ArcadeStyle.pixel(
        fontSize: 11,
        color: isDark ? Colors.white : ArcadeStyle.daylightText,
        height: 1.4,
      ),
    );
  }

  Widget _buildGreenCommitmentTile(String title, String subtitle, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final greenColor = isDark ? ArcadeStyle.green : ArcadeStyle.daylightGreen;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _showCommitmentDetailModal(
            title: title,
            subtitle: subtitle,
            fullDetail: '$title: $subtitle. Fully verified on Festival Buddy.',
            icon: icon,
            color: greenColor,
            sdgLabel: 'SDG Sustainable Festival',
          ),
          splashColor: greenColor.withValues(alpha: 0.2),
          highlightColor: greenColor.withValues(alpha: 0.1),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F1E15) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: greenColor.withValues(alpha: 0.7),
                width: 1.4,
              ),
              boxShadow: isDark
                  ? const [
                      BoxShadow(
                        color: Color(0x2234C759),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: greenColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: greenColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: ArcadeStyle.pixel(
                          fontSize: 11,
                          color: greenColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: ArcadeStyle.green,
                    size: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showCommitmentDetailModal({
    required String title,
    required String subtitle,
    required String fullDetail,
    required IconData icon,
    required Color color,
    required String sdgLabel,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          sdgLabel,
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                fullDetail,
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Got it!'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openInExternalMaps(double lat, double lng, String address) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.map_rounded, color: Color(0xFFFF2E93)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Open in Maps',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              address,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: ArcadeStyle.adaptiveCyan(context).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.directions_rounded,
                  color: ArcadeStyle.adaptiveCyan(context),
                ),
              ),
              title: const Text(
                'Open in Google Maps',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('https://maps.google.com/?q=$lat,$lng'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } else {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Could not open Google Maps')),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.apple_rounded, color: Colors.green),
              ),
              title: const Text(
                'Open in Apple Maps',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('maps://?q=$lat,$lng'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                final appleUri = Uri.parse('maps://?q=$lat,$lng');
                final fallbackUri = Uri.parse('https://maps.apple.com/?ll=$lat,$lng&q=${Uri.encodeComponent(address)}');
                if (await canLaunchUrl(appleUri)) {
                  await launchUrl(appleUri, mode: LaunchMode.externalApplication);
                } else if (await canLaunchUrl(fallbackUri)) {
                  await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
                } else {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Could not open Apple Maps')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconPillTabBar(
    BuildContext context,
    bool isDark, {
    bool floating = false,
  }) {
    final barBg = floating
        ? const Color(0xFF131124).withValues(alpha: 0.88)
        : (isDark ? const Color(0xFF1A1432) : const Color(0xFFEEEFF7));
    final barBorder = floating
        ? Colors.white.withValues(alpha: 0.22)
        : (isDark
            ? ArcadeStyle.cyan.withValues(alpha: 0.28)
            : const Color(0xFFD9DCEB));
    final activeColor = floating
        ? ArcadeStyle.cyan
        : (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan);
    final inactiveColor = floating
        ? Colors.white70
        : (isDark ? Colors.white70 : const Color(0xFF1B1931));

    const tooltips = ['Description', 'Venue & Map', 'Lineup'];
    const kinds = [
      _DetailTabIconKind.info,
      _DetailTabIconKind.pin,
      _DetailTabIconKind.music,
    ];

    return Container(
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: barBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: barBorder, width: 1.2),
      ),
      child: AnimatedBuilder(
        animation: _tabController.animation!,
        builder: (context, _) {
          final animVal = _tabController.animation!.value.clamp(0.0, 2.0);
          return Stack(
            children: [
              // Continuous 60/120fps sliding glowing pill indicator
              Align(
                alignment: Alignment(-1.0 + animVal, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / 3,
                  heightFactor: 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: activeColor.withValues(alpha: isDark ? 0.22 : 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: activeColor.withValues(alpha: 0.75),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: activeColor.withValues(alpha: 0.28),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: List.generate(3, (i) {
                  final proximity = (1.0 - (animVal - i).abs()).clamp(0.0, 1.0);
                  final iconColor = Color.lerp(inactiveColor, activeColor, proximity)!;
                  return Expanded(
                    child: Tooltip(
                      message: tooltips[i],
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _tabController.animateTo(
                          i,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                        ),
                        child: Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CustomPaint(
                              painter: _DetailTabIconPainter(
                                kind: kinds[i],
                                color: iconColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLineupTab(BuildContext context, Festival festival) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan;
    final secondary = isDark ? ArcadeStyle.magentaHot : ArcadeStyle.daylightMagenta;
    final textPrimary = isDark ? Colors.white : ArcadeStyle.daylightText;
    final textSecondary = isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary;

    if (festival.lineup.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: CustomPaint(
                  painter: _DetailTabIconPainter(
                    kind: _DetailTabIconKind.music,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'LINEUP COMING SOON',
                style: ArcadeStyle.pixel(
                  fontSize: 12,
                  color: textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Stage times and artists will appear here once announced.',
                textAlign: TextAlign.center,
                style: ArcadeStyle.body(fontSize: 12, color: textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        if (festival.genres.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: festival.genres.map((g) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: secondary.withValues(alpha: 0.5)),
                ),
                child: Text(
                  g,
                  style: ArcadeStyle.pixel(
                    fontSize: 9.5,
                    color: secondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],
        ...festival.lineup.map((slot) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ArcadeStyle.adaptiveCard(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CustomPaint(
                        painter: _DetailTabIconPainter(
                          kind: _DetailTabIconKind.music,
                          color: accent,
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
                          slot.artist,
                          style: ArcadeStyle.pixel(
                            fontSize: 12,
                            color: textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${slot.stageName} • ${slot.dayLabel}',
                          style: ArcadeStyle.body(
                            fontSize: 12,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: (isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      slot.timeRange,
                      style: ArcadeStyle.pixel(
                        fontSize: 9.5,
                        color: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightYellow,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

enum _DetailTabIconKind { info, pin, music }

/// Custom thin-stroke outline icons matching the minimalist reference pill bar:
/// 1) Info circle (i), 2) Teardrop location pin, 3) Open-head eighth note (♪).
class _DetailTabIconPainter extends CustomPainter {
  const _DetailTabIconPainter({
    required this.kind,
    required this.color,
  });

  final _DetailTabIconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (kind) {
      case _DetailTabIconKind.info:
        final c = Offset(s / 2, s / 2);
        canvas.drawCircle(c, s * 0.41, stroke);
        // Dot of 'i'
        canvas.drawCircle(Offset(s * 0.5, s * 0.34), s * 0.048, fill);
        // Stem of 'i'
        canvas.drawLine(
          Offset(s * 0.5, s * 0.47),
          Offset(s * 0.5, s * 0.67),
          stroke,
        );
        break;
      case _DetailTabIconKind.pin:
        final path = Path()
          ..moveTo(s * 0.5, s * 0.88)
          ..cubicTo(s * 0.5, s * 0.88, s * 0.16, s * 0.60, s * 0.16, s * 0.40)
          ..arcToPoint(
            Offset(s * 0.84, s * 0.40),
            radius: Radius.circular(s * 0.34),
            clockwise: true,
          )
          ..cubicTo(s * 0.84, s * 0.60, s * 0.5, s * 0.88, s * 0.5, s * 0.88)
          ..close();
        canvas.drawPath(path, stroke);
        canvas.drawCircle(Offset(s * 0.5, s * 0.40), s * 0.13, stroke);
        break;
      case _DetailTabIconKind.music:
        // Open-head eighth note (♪) matching the reference outline
        final headCenter = Offset(s * 0.38, s * 0.72);
        final headR = s * 0.145;
        canvas.drawCircle(headCenter, headR, stroke);
        final stemX = headCenter.dx + headR;
        final stemTopY = s * 0.18;
        final stem = Path()
          ..moveTo(stemX, headCenter.dy)
          ..lineTo(stemX, stemTopY)
          ..lineTo(s * 0.78, s * 0.30);
        canvas.drawPath(stem, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _DetailTabIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
