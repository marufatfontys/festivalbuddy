import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models/festival_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../services/sample_data.dart';
import '../widgets/festival_banner_image.dart';
import '../widgets/festival_date_dropdown_selector.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../utils/festival_date_utils.dart';

// ============================================================================
// 1. DEDICATED ORGANIZER "CREATE EVENT STUDIO" SCREEN (BOTTOM NAV TAB 2)
// ============================================================================
class OrganizerCreateStudioScreen extends StatefulWidget {
  const OrganizerCreateStudioScreen({
    super.key,
    required this.appState,
    this.onEventSubmitted,
  });

  final AppState appState;
  final VoidCallback? onEventSubmitted;

  @override
  State<OrganizerCreateStudioScreen> createState() =>
      _OrganizerCreateStudioScreenState();
}

class _OrganizerCreateStudioScreenState
    extends State<OrganizerCreateStudioScreen> {
  final _nameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  DateTime _startDate = DateTime.now().add(const Duration(days: 30));
  DateTime _endDate = DateTime.now().add(const Duration(days: 31));
  bool _isMultiDay = true;
  final _venueCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: '69');
  final _capacityCtrl = TextEditingController(text: '3500');
  final _distanceCtrl = TextEditingController(text: '12');
  final _transportCtrl = TextEditingController();
  final _shuttleCtrl = TextEditingController(
    text: 'Free electric shuttle bus & guarded bike parking included.',
  );

  String _selectedGenre = SampleData.allGenres.first;
  int _selectedCoverIndex = 0;
  String? _customUploadedCoverPath;
  bool _isUploadingBanner = false;

  // SDG Sustainability Pledges
  bool _pledgeWater = true;
  bool _pledgeFirstAidQuiet = true;
  bool _pledgePublicTransit = true;
  final bool _pledgeBikeParking = true;
  bool _pledgeReusableCups = true;
  final bool _pledgeRecycling = true;
  final bool _pledgeRenewableEnergy = true;
  bool _acceptedTerms = false;
  String? _studioError;

  static const _coverOptions = [
    (
      label: 'Neon Laser Mainstage Cover',
      icon: Icons.wb_iridescent_rounded,
      c1: Color(0xFF7C3AED),
      c2: Color(0xFFFF2E93),
    ),
    (
      label: 'Sunset Waterfront Arena Cover',
      icon: Icons.wb_twilight_rounded,
      c1: Color(0xFFFF512F),
      c2: Color(0xFFDD2476),
    ),
    (
      label: 'Cyber Forest Stage Cover',
      icon: Icons.forest_rounded,
      c1: Color(0xFF00B4DB),
      c2: Color(0xFF6366F1),
    ),
    (
      label: 'Solar Meadow Dome Cover',
      icon: Icons.wb_sunny_rounded,
      c1: Color(0xFF10B981),
      c2: Color(0xFF3B82F6),
    ),
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _taglineCtrl.dispose();
    _cityCtrl.dispose();
    _venueCtrl.dispose();
    _priceCtrl.dispose();
    _capacityCtrl.dispose();
    _distanceCtrl.dispose();
    _transportCtrl.dispose();
    _shuttleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBannerImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final img = await picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 800,
        imageQuality: 75,
      );
      if (img != null && mounted) {
        setState(() {
          _customUploadedCoverPath = img.path;
          _selectedCoverIndex = -1;
        });
      }
    } catch (_) {}
  }

  Future<void> _submitEventForAdminApproval() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _cityCtrl.text.trim().isEmpty ||
        _venueCtrl.text.trim().isEmpty) {
      setState(() {
        _studioError =
            'Please fill in the Event Name, City, and Venue Address (*).';
      });
      return;
    }

    if (!_acceptedTerms) {
      setState(() {
        _studioError =
            'Please accept the Organizer Terms & SDG Verification Pledge to submit.';
      });
      return;
    }

    setState(() {
      _studioError = null;
      _isUploadingBanner = true;
    });

    String? finalBannerPath = _customUploadedCoverPath;
    if (finalBannerPath != null &&
        !finalBannerPath.startsWith('http') &&
        !finalBannerPath.startsWith('data:')) {
      final uploadedUrl = await ApiService.uploadImage(finalBannerPath);
      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        finalBannerPath = uploadedUrl;
      } else {
        try {
          final bytes = await File(finalBannerPath).readAsBytes();
          finalBannerPath = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        } catch (_) {}
      }
    }

    final chosenCover = _selectedCoverIndex >= 0
        ? _coverOptions[_selectedCoverIndex]
        : _coverOptions.first;

    final formattedDates = FestivalDateUtils.formatDateRange(
      _startDate,
      _isMultiDay ? _endDate : null,
    );

    widget.appState.createFestivalListing(
      name: _nameCtrl.text.trim(),
      tagline: _taglineCtrl.text.trim().isEmpty
          ? 'Verified Sustainable Music & Arts Festival'
          : _taglineCtrl.text.trim(),
      dates: formattedDates,
      city: _cityCtrl.text.trim(),
      venueAddress: _venueCtrl.text.trim(),
      distanceKm: int.tryParse(_distanceCtrl.text.trim()) ?? 15,
      priceEur: double.tryParse(_priceCtrl.text.trim()) ?? 69.0,
      genres: [_selectedGenre, 'Live Music'],
      howToGetThere: _transportCtrl.text.trim().isEmpty
          ? 'Direct public transit & shuttle access from Central Station.'
          : _transportCtrl.text.trim(),
      publicTransportInfo: _transportCtrl.text.trim().isEmpty
          ? 'NS Trains & local electric buses every 10 mins.'
          : _transportCtrl.text.trim(),
      festivalTransportOffer: _shuttleCtrl.text.trim(),
      coverImageLabel: finalBannerPath != null
          ? 'Uploaded Custom Banner'
          : chosenCover.label,
      coverIcon: chosenCover.icon,
      bannerImagePath: finalBannerPath,
      primaryColor: chosenCover.c1,
      secondaryColor: chosenCover.c2,
      ecoCommitments: EcoCommitments(
        freeDrinkingWater: _pledgeWater,
        firstAidAndQuietZone: _pledgeFirstAidQuiet,
        publicTransportIncluded: _pledgePublicTransit,
        bicycleParking: _pledgeBikeParking,
        reusableCupsOnly: _pledgeReusableCups,
        recyclingStations: _pledgeRecycling,
        renewableEnergy: _pledgeRenewableEnergy,
        safeSpaceStewards: true,
        localEcoPartners: true,
      ),
    );

    if (!mounted) return;
    setState(() {
      _isUploadingBanner = false;
      _nameCtrl.clear();
      _taglineCtrl.clear();
      _cityCtrl.clear();
      _startDate = DateTime.now().add(const Duration(days: 30));
      _endDate = DateTime.now().add(const Duration(days: 31));
      _isMultiDay = true;
      _venueCtrl.clear();
      _transportCtrl.clear();
      _customUploadedCoverPath = null;
      _selectedCoverIndex = 0;
      _acceptedTerms = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF10B981),
        content: Text(
          '🚀 Event submitted to Admin Approval Queue (bound to your organizer account)!',
        ),
      ),
    );

    widget.onEventSubmitted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final isApproved = appState.isCurrentOrganizerApproved;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 100% matched Visitor Panel light/dark adaptive palette
    final cardFill = ArcadeStyle.adaptiveCard(context);
    final textPrimary = ArcadeStyle.adaptiveText(context);
    final textSecondary = ArcadeStyle.adaptiveTextSecondary(context);
    final accentCyan = ArcadeStyle.adaptiveCyan(context);
    final accentMagenta = ArcadeStyle.adaptiveMagenta(context);
    final accentYellow = ArcadeStyle.adaptiveYellow(context);
    final accentGreen = ArcadeStyle.adaptiveGreen(context);
    final accentAmber = isDark ? Colors.amber : ArcadeStyle.daylightYellow;
    final borderCyan = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightTicketYellow;

    // If Organizer Account is still Pending Approval, lock the Create Event screen
    if (!isApproved) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          PixelCard(
            strokeColor: accentAmber,
            strokeWidth: 2.0,
            fillColor: cardFill,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accentAmber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: accentAmber, width: 1.2),
                      ),
                      child: Icon(
                        Icons.lock_clock_rounded,
                        color: accentAmber,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CREATE EVENT LOCKED',
                            style: ArcadeStyle.pixel(
                              color: accentAmber,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '⏳ Pending Admin Approval',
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
                const SizedBox(height: 16),
                Text(
                  'Your organizer account is awaiting verification by the Administrator on the Web Admin Panel.\n\nOnce approved, this page will unlock immediately so you can create and publish festival events.',
                  style: ArcadeStyle.body(
                    fontSize: 12.5,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark ? ArcadeStyle.yellow : ArcadeStyle.daylightTicketYellow,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: () async {
                      await appState.refreshFromBackend();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              appState.isCurrentOrganizerApproved
                                  ? '🎉 Account Approved! Create Event is now unlocked!'
                                  : 'Still awaiting Admin approval in the Web Admin Panel.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      'CHECK APPROVAL STATUS',
                      style: ArcadeStyle.pixel(
                        fontSize: 10,
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Unlocked Studio View for Approved Organizers
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        // Create Event Header Banner
        PixelCard(
          strokeColor: accentMagenta,
          strokeWidth: 2.0,
          fillColor: cardFill,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentMagenta.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentMagenta, width: 1.2),
                ),
                child: Icon(
                  Icons.auto_fix_high_rounded,
                  color: accentMagenta,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CREATE NEW FESTIVAL',
                      style: ArcadeStyle.pixel(
                        color: accentYellow,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Publishing as ${appState.organizerName}',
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
        const SizedBox(height: 18),

        if (_studioError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.redAccent),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.redAccent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _studioError!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Step 1: Cover Banner
        PixelCard(
          strokeColor: borderCyan,
          strokeWidth: 1.5,
          fillColor: cardFill,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.panorama_photosphere_rounded, color: accentCyan, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '1. BANNER & VISUAL THEME *',
                    style: ArcadeStyle.pixel(
                      fontSize: 10.5,
                      color: accentYellow,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: borderCyan.withValues(alpha: 0.7)),
                      ),
                      onPressed: () => _pickBannerImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Gallery Photo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        side: BorderSide(color: borderCyan.withValues(alpha: 0.7)),
                      ),
                      onPressed: () => _pickBannerImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Take Photo'),
                    ),
                  ),
                ],
              ),
              if (_customUploadedCoverPath != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      SizedBox(
                        height: 150,
                        width: double.infinity,
                        child: buildFestivalBannerImage(
                          _customUploadedCoverPath,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: Colors.black87),
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                          onPressed: () => setState(() {
                            _customUploadedCoverPath = null;
                            _selectedCoverIndex = 0;
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Or choose a 3D stage theme preset:',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.4,
                ),
                itemCount: _coverOptions.length,
                itemBuilder: (context, idx) {
                  final opt = _coverOptions[idx];
                  final isSel = _selectedCoverIndex == idx;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _selectedCoverIndex = idx;
                      _customUploadedCoverPath = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [opt.c1, opt.c2]),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSel
                              ? (isDark ? Colors.white : ArcadeStyle.daylightText)
                              : Colors.transparent,
                          width: isSel ? 2.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(opt.icon, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              opt.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Step 2: Festival Details
        PixelCard(
          strokeColor: accentMagenta,
          strokeWidth: 1.5,
          fillColor: cardFill,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.festival_rounded, color: accentMagenta, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '2. FESTIVAL IDENTITY & VENUE *',
                    style: ArcadeStyle.pixel(
                      fontSize: 10.5,
                      color: accentYellow,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Festival Name * (e.g. Eindhoven Cyber Sun)',
                  prefixIcon: Icon(Icons.celebration_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _taglineCtrl,
                decoration: const InputDecoration(
                  labelText: 'Short Tagline *',
                  prefixIcon: Icon(Icons.short_text_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'City * (e.g. Eindhoven)',
                  prefixIcon: Icon(Icons.location_city_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              FestivalDateDropdownSelector(
                startDate: _startDate,
                endDate: _endDate,
                isMultiDay: _isMultiDay,
                onChanged: (selection) => setState(() {
                  _startDate = selection.start;
                  _endDate = selection.end;
                  _isMultiDay = selection.isMultiDay;
                }),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _venueCtrl,
                decoration: const InputDecoration(
                  labelText: 'Exact Venue Address * (Auto-mapped to 3D GPS)',
                  prefixIcon: Icon(Icons.place_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Ticket Price (€) *',
                        prefixIcon: Icon(Icons.euro_rounded),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _capacityCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Max Capacity *',
                        prefixIcon: Icon(Icons.groups_rounded),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedGenre,
                decoration: const InputDecoration(
                  labelText: 'Primary Music Genre *',
                  prefixIcon: Icon(Icons.music_note_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: SampleData.allGenres
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedGenre = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _transportCtrl,
                decoration: const InputDecoration(
                  labelText: 'Public Transport Directions (NS Train / Bus)',
                  prefixIcon: Icon(Icons.train_rounded),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Step 3: SDG Sustainability Commitments
        PixelCard(
          strokeColor: accentGreen,
          strokeWidth: 1.5,
          fillColor: cardFill,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.eco_rounded, color: accentGreen, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '3. SDG SUSTAINABILITY PLEDGES',
                    style: ArcadeStyle.pixel(
                      fontSize: 10.5,
                      color: accentYellow,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: accentGreen,
                value: _pledgeWater,
                onChanged: (v) => setState(() => _pledgeWater = v ?? true),
                title: Text(
                  'Free chilled drinking water refill stations (SDG 3 & 6)',
                  style: TextStyle(color: textPrimary, fontSize: 13),
                ),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: accentGreen,
                value: _pledgeFirstAidQuiet,
                onChanged: (v) => setState(() => _pledgeFirstAidQuiet = v ?? true),
                title: Text(
                  '24/7 First Aid medical tent & low-noise Quiet Zone (SDG 3)',
                  style: TextStyle(color: textPrimary, fontSize: 13),
                ),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: accentGreen,
                value: _pledgeReusableCups,
                onChanged: (v) => setState(() => _pledgeReusableCups = v ?? true),
                title: Text(
                  '100% Circular hard-cup token system (SDG 12)',
                  style: TextStyle(color: textPrimary, fontSize: 13),
                ),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: accentGreen,
                value: _pledgePublicTransit,
                onChanged: (v) => setState(() => _pledgePublicTransit = v ?? true),
                title: Text(
                  'Free electric shuttle bus & guarded bike racks (SDG 11 & 13)',
                  style: TextStyle(color: textPrimary, fontSize: 13),
                ),
              ),
              const Divider(),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: accentMagenta,
                value: _acceptedTerms,
                onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                title: Text(
                  'I confirm all event details are accurate and agree to Admin Verification before public listing *',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: accentMagenta,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: _isUploadingBanner ? null : _submitEventForAdminApproval,
            icon: _isUploadingBanner
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.rocket_launch_rounded),
            label: Text(
              _isUploadingBanner
                  ? 'UPLOADING...'
                  : 'SUBMIT FESTIVAL FOR APPROVAL',
              style: ArcadeStyle.pixel(
                fontWeight: FontWeight.bold,
                fontSize: 10.5,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 2. REWORKED ORGANIZER "QR-ONLY GATE TICKET CHECKER" SCREEN (TAB 3)
// ============================================================================
class OrganizerTicketCheckScreen extends StatefulWidget {
  const OrganizerTicketCheckScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<OrganizerTicketCheckScreen> createState() =>
      _OrganizerTicketCheckScreenState();
}

class _OrganizerTicketCheckScreenState
    extends State<OrganizerTicketCheckScreen> {
  ({
    bool valid,
    String status,
    UserTicket? ticket,
    DateTime? checkedInAt,
    String message,
  })? _lastScanResult;
  bool _verifying = false;

  Future<void> _openQrTicketScanner() async {
    final scannedPayload = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _TicketQrCameraScannerSheet(),
    );
    if (!mounted || scannedPayload == null || scannedPayload.trim().isEmpty) {
      return;
    }

    setState(() => _verifying = true);
    final res = await widget.appState.verifyTicketQrRealtime(scannedPayload.trim());
    if (!mounted) return;
    setState(() {
      _verifying = false;
      _lastScanResult = res;
    });
  }

  String _formatClock(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activePasses = appState.activeOrganizerIssuedTickets;
    final checkedInCount = activePasses
        .where((t) => t.checkedInAt != null || appState.isTicketCheckedIn(t.ticketId))
        .length;

    // 100% matched Visitor Panel light/dark adaptive palette
    final cardFill = ArcadeStyle.adaptiveCard(context);
    final textPrimary = ArcadeStyle.adaptiveText(context);
    final textSecondary = ArcadeStyle.adaptiveTextSecondary(context);
    final accentCyan = ArcadeStyle.adaptiveCyan(context);
    final accentMagenta = ArcadeStyle.adaptiveMagenta(context);
    final accentYellow = ArcadeStyle.adaptiveYellow(context);
    final accentGreen = ArcadeStyle.adaptiveGreen(context);
    final accentAmber = isDark ? Colors.amber : ArcadeStyle.daylightYellow;
    final borderCyan = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightTicketYellow;

    return RefreshIndicator(
      onRefresh: () => appState.refreshFromBackend(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          // Top QR-Only Gate Scanner Hero Card
          PixelCard(
            strokeColor: borderCyan,
            strokeWidth: 2.0,
            fillColor: cardFill,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accentCyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderCyan, width: 1.2),
                      ),
                      child: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: accentCyan,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GATE TICKET CHECKER',
                            style: ArcadeStyle.pixel(
                              color: accentCyan,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '$checkedInCount Checked In • ${activePasses.length} Active Passes',
                            style: ArcadeStyle.pixel(
                              color: accentYellow,
                              fontSize: 8.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Scan a visitor\'s permanent Digital Pass QR code to verify their access token in real time against your published festivals.',
                  style: ArcadeStyle.body(
                    fontSize: 12,
                    color: textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),

                // Pure QR-Only Camera Scanner Button (no manual ticket input)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? ArcadeStyle.yellow
                          : ArcadeStyle.daylightTicketYellow,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    onPressed: _verifying ? null : _openQrTicketScanner,
                    icon: _verifying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.qr_code_scanner_rounded, size: 22),
                    label: Text(
                      _verifying
                          ? 'VERIFYING ACCESS TOKEN...'
                          : 'SCAN TICKET QR CODE',
                      style: ArcadeStyle.pixel(
                        fontWeight: FontWeight.bold,
                        fontSize: 10.5,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Live Real-Time Verification Result Card
          if (_lastScanResult != null) ...[
            const SizedBox(height: 16),
            Builder(builder: (_) {
              final res = _lastScanResult!;
              final isAlready = res.status == 'already_checked_in';
              final statusColor = res.valid
                  ? accentGreen
                  : (isAlready ? accentAmber : Colors.redAccent);
              final statusIcon = res.valid
                  ? Icons.verified_rounded
                  : (isAlready ? Icons.warning_amber_rounded : Icons.cancel_rounded);
              final checkedTimeText = res.checkedInAt != null
                  ? ' (Checked in at ${_formatClock(res.checkedInAt!)})'
                  : '';

              return PixelCard(
                strokeColor: statusColor,
                strokeWidth: 2.0,
                fillColor: cardFill,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(statusIcon, color: statusColor, size: 26),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${res.message}$checkedTimeText',
                            style: ArcadeStyle.pixel(
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (res.ticket != null) ...[
                      Divider(
                        height: 20,
                        color: isDark ? Colors.white12 : Colors.black12,
                      ),
                      Text(
                        'Pass Holder: ${res.ticket!.ownerName}',
                        style: ArcadeStyle.pixel(fontSize: 9.5, color: textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Festival: ${res.ticket!.festivalName} (${res.ticket!.dates})',
                        style: ArcadeStyle.body(fontSize: 12, color: textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ticket ID: ${res.ticket!.ticketId}',
                        style: ArcadeStyle.pixel(fontSize: 8.5, color: accentCyan),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],

          const SizedBox(height: 22),

          // Issued Passes Header (Strictly THIS organizer's own published events until 23:59 of last event day)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ISSUED PASSES',
                style: ArcadeStyle.pixel(
                  fontSize: 10.5,
                  color: accentYellow,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '$checkedInCount/${activePasses.length} ENTERED',
                style: ArcadeStyle.pixel(
                  fontSize: 9,
                  color: accentGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Active tickets for your published festivals remain listed here until 23:59 on the last day of each event.',
            style: ArcadeStyle.body(fontSize: 11.5, color: textSecondary),
          ),
          const SizedBox(height: 12),

          if (activePasses.isEmpty)
            PixelCard(
              strokeColor: borderCyan.withValues(alpha: 0.55),
              strokeWidth: 1.4,
              fillColor: cardFill,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.confirmation_number_outlined,
                    size: 32,
                    color: textSecondary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'NO ISSUED PASSES YET',
                    style: ArcadeStyle.pixel(
                      fontSize: 10,
                      color: textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'When visitors purchase tickets for your published festivals, they will appear here in real time.',
                    textAlign: TextAlign.center,
                    style: ArcadeStyle.body(fontSize: 12, color: textSecondary),
                  ),
                ],
              ),
            )
          else
            ...activePasses.map((t) {
              final checkedAt = t.checkedInAt ??
                  appState.checkedInTicketTimestamps[t.ticketId.toUpperCase()];
              final isCheckedIn = checkedAt != null;
              final badgeColor = isCheckedIn ? accentGreen : accentCyan;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PixelCard(
                  strokeColor: isCheckedIn
                      ? accentGreen
                      : borderCyan.withValues(alpha: 0.65),
                  strokeWidth: 1.3,
                  fillColor: cardFill,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: (isCheckedIn ? accentGreen : accentMagenta)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isCheckedIn ? accentGreen : accentMagenta,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          isCheckedIn
                              ? Icons.check_circle_rounded
                              : Icons.qr_code_2_rounded,
                          color: isCheckedIn ? accentGreen : accentMagenta,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${t.ownerName} • ${t.ticketId}',
                              style: ArcadeStyle.pixel(
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${t.festivalName} (${t.dates})',
                              style: ArcadeStyle.body(
                                fontSize: 11.5,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: badgeColor, width: 1),
                        ),
                        child: Text(
                          isCheckedIn
                              ? 'IN ${_formatClock(checkedAt)}'
                              : 'VALID',
                          style: ArcadeStyle.pixel(
                            color: badgeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. LIVE CAMERA QR SCANNER SHEET (MATCHES VISITOR QR FRIEND SCANNER LOGIC)
// ============================================================================
class _TicketQrCameraScannerSheet extends StatefulWidget {
  const _TicketQrCameraScannerSheet();

  @override
  State<_TicketQrCameraScannerSheet> createState() =>
      _TicketQrCameraScannerSheetState();
}

class _TicketQrCameraScannerSheetState
    extends State<_TicketQrCameraScannerSheet> {
  final MobileScannerController _scannerCtrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _captured = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _scannerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentCyan = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan;
    final bg = isDark ? const Color(0xFF0E0C1D) : Colors.white;
    final textColor = isDark ? Colors.white : ArcadeStyle.daylightText;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: accentCyan.withValues(alpha: 0.5),
          width: 1.5,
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
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Row(
              children: [
                Icon(Icons.qr_code_scanner_rounded, color: accentCyan),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'SCAN VISITOR TICKET QR',
                    style: ArcadeStyle.pixel(
                      fontSize: 11.5,
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Flashlight',
                  onPressed: () {
                    _scannerCtrl.toggleTorch();
                    setState(() => _torchOn = !_torchOn);
                  },
                  icon: Icon(
                    _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    color: _torchOn ? ArcadeStyle.yellow : textColor,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: textColor),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Text(
              'Point your camera at the visitor\'s Digital Pass QR code to verify their permanent access token.',
              style: ArcadeStyle.body(
                fontSize: 12,
                color: isDark ? Colors.white70 : ArcadeStyle.daylightTextSecondary,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _scannerCtrl,
                      onDetect: (capture) {
                        if (_captured) return;
                        for (final barcode in capture.barcodes) {
                          final raw = barcode.rawValue?.trim();
                          if (raw != null && raw.isNotEmpty) {
                            _captured = true;
                            Navigator.of(context).pop(raw);
                            return;
                          }
                        }
                      },
                    ),
                    // Crisp viewfinder frame overlay
                    Center(
                      child: Container(
                        width: 230,
                        height: 230,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: ArcadeStyle.cyan,
                            width: 3.0,
                          ),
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
}
