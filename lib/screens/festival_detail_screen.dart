import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import 'companion_view.dart';
import '../widgets/festival_banner_image.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';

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
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    _tabController.addListener(() {
      if (_tabController.index == 1 && !_hasLoadedVenueMap) {
        setState(() => _hasLoadedVenueMap = true);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openTicketCheckoutSheet(Festival festival) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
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
                onPressed: () {
                  final ticket =
                      widget.appState.purchaseTicketForCurrentUser(festival);
                  Navigator.pop(ctx);
                  _openTicketFullScreenPreview(context, ticket, festival);
                },
                icon: const Icon(Icons.qr_code_2_rounded),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Text(
                    'Confirm Pass • €${festival.priceEur.toStringAsFixed(0)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openTicketFullScreenPreview(
      BuildContext context, UserTicket ticket, Festival festival) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;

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
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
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
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Pass Purchased Successfully!',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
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
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [festival.primaryColor, festival.secondaryColor],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: festival.primaryColor.withValues(alpha: 0.3),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'OFFICIAL DIGITAL PASS',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              Text(
                                ticket.dates,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            ticket.festivalName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 24,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pass ID: ${ticket.ticketId}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 20,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            CustomPaint(
                              size: const Size(200, 200),
                              painter: _DetailTicketQrPainter(seed: ticket.ticketId.hashCode),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'READY TO SCAN AT GATE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.grey.shade700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.location_on_rounded, color: Color(0xFFFF2E93), size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Venue & Location Details',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            festival.venueAddress,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${festival.city} • ${festival.publicTransportInfo}',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12.5,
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
      },
    );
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

        return Scaffold(
          backgroundColor: ArcadeStyle.background,
          appBar: AppBar(
            backgroundColor: ArcadeStyle.background,
            elevation: 0,
            leading: IconButton(
              icon: Text(
                '<',
                style: ArcadeStyle.pixel(
                  fontSize: 20,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              festival.name,
              style: ArcadeStyle.pixel(
                fontSize: 14,
                color: ArcadeStyle.yellow,
                fontWeight: FontWeight.bold,
                shadows: ArcadeStyle.yellowGlow,
              ),
            ),
            centerTitle: true,
            actions: [
              IconButton(
                onPressed: () => widget.appState.toggleFavorite(festival.id),
                icon: Icon(
                  isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: isFav ? ArcadeStyle.magentaHot : ArcadeStyle.magenta,
                  size: 26,
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(38),
              child: TabBar(
                controller: _tabController,
                indicatorColor: ArcadeStyle.yellow,
                labelColor: ArcadeStyle.yellow,
                unselectedLabelColor: Colors.white60,
                labelStyle: ArcadeStyle.pixel(fontSize: 11, fontWeight: FontWeight.bold),
                unselectedLabelStyle: ArcadeStyle.pixel(fontSize: 11),
                tabs: const [
                  Tab(text: 'Description'),
                  Tab(text: 'Venue & Lineup'),
                ],
              ),
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildOverviewTab(context, festival, recommendation),
              _hasLoadedVenueMap
                  ? CompanionView(
                      appState: widget.appState,
                      festival: festival,
                      showFestivalSelector: false,
                    )
                  : const Center(
                      child: CircularProgressIndicator(color: ArcadeStyle.cyan),
                    ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: const BoxDecoration(
                color: ArcadeStyle.background,
                border: Border(
                  top: BorderSide(
                    color: Colors.white12,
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
                            color: ArcadeStyle.yellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${festival.capacity - festival.ticketsSoldInApp} Ticket Left',
                          style: ArcadeStyle.pixel(
                            fontSize: 11,
                            color: Colors.white,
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        // 1. Stepped Pixel Card at top matching Figma
        PixelCard(
          strokeColor: ArcadeStyle.magenta,
          strokeWidth: 3.0,
          fillColor: ArcadeStyle.background,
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
                        color: ArcadeStyle.yellow,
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
            ],
          ),
        ),

        const SizedBox(height: 22),

        // 2. Festival Description Section
        Text(
          'Festival Description',
          style: ArcadeStyle.pixel(
            fontSize: 14,
            color: ArcadeStyle.yellow,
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
            color: Colors.white,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 22),

        // 3. How to get there Box (Cyan border, dark interior)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ArcadeStyle.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ArcadeStyle.cyanBright,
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
                  color: ArcadeStyle.yellow,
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
                child: _buildPixelBullet('📍 Location · ${festival.city}, Netherlands'),
              ),
              const SizedBox(height: 8),
              _buildPixelBullet('🚆 Public transport · Trains and buses nearby'),
              const SizedBox(height: 8),
              _buildPixelBullet('🚌 Festival shuttle · Available from Eindhoven Station'),
              const SizedBox(height: 8),
              _buildPixelBullet('🅿 Parking · Limited spaces available'),
              const SizedBox(height: 14),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _tabController.animateTo(1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.yellow.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ArcadeStyle.yellow, width: 1.2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '⌖ Open venue map',
                          style: ArcadeStyle.pixel(
                            fontSize: 11,
                            color: ArcadeStyle.yellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_ios_rounded, color: ArcadeStyle.yellow, size: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // 4. Green commitments Section (Clear Interactive Buttons)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🌱 Green commitments',
              style: ArcadeStyle.pixel(
                fontSize: 13,
                color: ArcadeStyle.green,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Small actions for a cleaner, safer festival.',
              style: ArcadeStyle.pixel(
                fontSize: 10,
                color: ArcadeStyle.green,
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
    return Text(
      text,
      style: ArcadeStyle.pixel(
        fontSize: 11,
        color: Colors.white,
        height: 1.4,
      ),
    );
  }

  Widget _buildGreenCommitmentTile(String title, String subtitle, IconData icon) {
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
            color: ArcadeStyle.green,
            sdgLabel: 'SDG Sustainable Festival',
          ),
          splashColor: ArcadeStyle.green.withValues(alpha: 0.2),
          highlightColor: ArcadeStyle.green.withValues(alpha: 0.1),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F1E15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: ArcadeStyle.green.withValues(alpha: 0.7),
                width: 1.4,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x2234C759),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: ArcadeStyle.green, size: 20),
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
                          color: ArcadeStyle.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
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
                  color: Colors.blue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.directions_rounded, color: Colors.blue),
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
}

class _DetailTicketQrPainter extends CustomPainter {
  const _DetailTicketQrPainter({required this.seed});
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E1B4B)
      ..style = PaintingStyle.fill;

    final cellW = size.width / 16;
    final cellH = size.height / 16;
    final rnd = Random(seed);

    void drawMarker(double startX, double startY) {
      canvas.drawRect(Rect.fromLTWH(startX, startY, cellW * 4, cellH * 4), paint);
      final whitePaint = Paint()..color = Colors.white;
      canvas.drawRect(Rect.fromLTWH(startX + cellW, startY + cellH, cellW * 2, cellH * 2), whitePaint);
      canvas.drawRect(Rect.fromLTWH(startX + cellW * 1.5, startY + cellH * 1.5, cellW, cellH), paint);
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
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(c * cellW + 1, r * cellH + 1, cellW - 2, cellH - 2),
                const Radius.circular(2),
              ),
              paint,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DetailTicketQrPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
