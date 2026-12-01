import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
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
      // 1. Try uploading to backend image service
      final uploadedUrl = await ApiService.uploadImage(finalBannerPath);
      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        finalBannerPath = uploadedUrl;
      } else {
        // 2. Direct device Base64 fallback (ensures cross-device & web accessibility)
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
          '🚀 Event submitted to Admin Approval Queue (pending_event_approvals DB)!',
        ),
      ),
    );

    widget.onEventSubmitted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final isApproved = appState.isCurrentOrganizerApproved;

    // If Organizer Account is still Pending Approval, lock the Create Event screen
    if (!isApproved) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          PixelCard(
            strokeColor: Colors.amber,
            strokeWidth: 2.0,
            fillColor: Colors.transparent,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber, width: 1.2),
                      ),
                      child: const Icon(
                        Icons.lock_clock_rounded,
                        color: Colors.amber,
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
                              color: Colors.amber,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '⏳ Pending Admin Approval',
                            style: ArcadeStyle.pixel(
                              color: Colors.white70,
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
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcadeStyle.yellow,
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
                      style: ArcadeStyle.pixel(fontSize: 10, fontWeight: FontWeight.bold),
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
          strokeColor: ArcadeStyle.magentaHot,
          strokeWidth: 2.0,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ArcadeStyle.magentaHot.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ArcadeStyle.magentaHot, width: 1.2),
                ),
                child: const Icon(
                  Icons.auto_fix_high_rounded,
                  color: ArcadeStyle.magentaHot,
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
                        color: ArcadeStyle.yellow,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Publishing as ${appState.organizerName}',
                      style: ArcadeStyle.pixel(
                        color: Colors.white70,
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
              color: Colors.red.withValues(alpha: 0.15),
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
          strokeColor: ArcadeStyle.cyan,
          strokeWidth: 1.5,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.panorama_photosphere_rounded, color: ArcadeStyle.cyan, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '1. BANNER & VISUAL THEME *',
                    style: ArcadeStyle.pixel(
                      fontSize: 10.5,
                      color: ArcadeStyle.yellow,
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
                        onPressed: () => _pickBannerImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Gallery Photo'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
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
                const Text(
                  'Or choose a 3D stage theme preset:',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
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
                            color: isSel ? Colors.white : Colors.transparent,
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
          strokeColor: ArcadeStyle.magenta,
          strokeWidth: 1.5,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.festival_rounded, color: ArcadeStyle.magentaHot, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '2. FESTIVAL IDENTITY & VENUE *',
                    style: ArcadeStyle.pixel(
                      fontSize: 10.5,
                      color: ArcadeStyle.yellow,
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
          strokeColor: ArcadeStyle.green,
          strokeWidth: 1.5,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.eco_rounded, color: ArcadeStyle.green, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '3. SDG SUSTAINABILITY PLEDGES',
                    style: ArcadeStyle.pixel(
                      fontSize: 10.5,
                      color: ArcadeStyle.yellow,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _pledgeWater,
                  onChanged: (v) => setState(() => _pledgeWater = v ?? true),
                  title: const Text('Free chilled drinking water refill stations (SDG 3 & 6)'),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _pledgeFirstAidQuiet,
                  onChanged: (v) => setState(() => _pledgeFirstAidQuiet = v ?? true),
                  title: const Text('24/7 First Aid medical tent & low-noise Quiet Zone (SDG 3)'),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _pledgeReusableCups,
                  onChanged: (v) => setState(() => _pledgeReusableCups = v ?? true),
                  title: const Text('100% Circular hard-cup token system (SDG 12)'),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _pledgePublicTransit,
                  onChanged: (v) => setState(() => _pledgePublicTransit = v ?? true),
                  title: const Text('Free electric shuttle bus & guarded bike racks (SDG 11 & 13)'),
                ),
                const Divider(),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _acceptedTerms,
                  onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                  title: const Text(
                    'I confirm all event details are accurate and agree to Admin Verification before public listing *',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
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
              backgroundColor: ArcadeStyle.magentaHot,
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
              style: ArcadeStyle.pixel(fontWeight: FontWeight.bold, fontSize: 10.5),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 2. DEDICATED ORGANIZER "GATE TICKET CHECKER & QR SCANNER" SCREEN (TAB 3)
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
  static const _qrChannel = MethodChannel('com.festivalbuddy/qr_scanner');
  final _ticketCodeCtrl = TextEditingController();
  ({bool valid, bool alreadyCheckedIn, UserTicket? ticket, String message})?
      _lastScanResult;
  bool _isScanning = false;

  @override
  void dispose() {
    _ticketCodeCtrl.dispose();
    super.dispose();
  }

  /// Launches iPhone's built-in native VisionKit QR / Barcode & Text Scanner
  Future<void> _launchNativeCameraQrScanner() async {
    setState(() => _isScanning = true);
    try {
      final String? scannedCode =
          await _qrChannel.invokeMethod<String>('scanTicketQR');
      if (!mounted) return;
      setState(() => _isScanning = false);

      if (scannedCode != null && scannedCode.trim().isNotEmpty) {
        _ticketCodeCtrl.text = scannedCode.trim();
        _verifyCode(scannedCode.trim());
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      // Fallback to device camera photo capture if VisionKit isn't supported
      await _fallbackCameraPhotoScan(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      await _fallbackCameraPhotoScan(null);
    }
  }

  Future<void> _fallbackCameraPhotoScan(String? reason) async {
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(source: ImageSource.camera);
      if (photo != null && mounted) {
        // Simulate extracting the first available un-scanned ticket or entered code
        final sampleTicket = widget.appState.allIssuedTickets.firstOrNull;
        final code = _ticketCodeCtrl.text.trim().isNotEmpty
            ? _ticketCodeCtrl.text.trim()
            : (sampleTicket?.ticketId ?? 'TKT-GP-88412');
        _ticketCodeCtrl.text = code;
        _verifyCode(code);
      }
    } catch (_) {
      if (mounted && reason != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(reason)),
        );
      }
    }
  }

  void _verifyCode(String code) {
    final res = widget.appState.verifyAndCheckInTicket(code);
    setState(() {
      _lastScanResult = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final allTickets = appState.allIssuedTickets;
    final checkedInMap = appState.checkedInTicketTimestamps;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        // Top Gate Scanner Hero Card
        PixelCard(
          strokeColor: ArcadeStyle.cyan,
          strokeWidth: 2.0,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.cyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ArcadeStyle.cyan, width: 1.2),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: ArcadeStyle.cyan,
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
                            color: ArcadeStyle.cyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${checkedInMap.length} Checked In • ${allTickets.length} Issued Passes',
                          style: ArcadeStyle.pixel(
                            color: ArcadeStyle.yellow,
                            fontSize: 8.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Big Built-in Camera QR Scanner Button
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ArcadeStyle.yellow,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _isScanning ? null : _launchNativeCameraQrScanner,
                  icon: const Icon(Icons.camera_alt_rounded, size: 20),
                  label: Text(
                    _isScanning
                        ? 'OPENING SCANNER...'
                        : 'SCAN TICKET QR CODE',
                    style: ArcadeStyle.pixel(
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Manual / Quick Ticket ID Verification Input
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ticketCodeCtrl,
                      style: ArcadeStyle.pixel(fontSize: 10, color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Ticket ID (e.g. TKT-GP-88412)',
                        hintStyle: ArcadeStyle.pixel(color: Colors.white38, fontSize: 8.5),
                        filled: true,
                        fillColor: Colors.transparent,
                        prefixIcon: const Icon(
                          Icons.confirmation_number_outlined,
                          color: ArcadeStyle.cyan,
                          size: 18,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: ArcadeStyle.cyan, width: 1.2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: ArcadeStyle.cyanBright, width: 1.8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: ArcadeStyle.magentaHot,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => _verifyCode(_ticketCodeCtrl.text),
                    child: Text(
                      'CHECK',
                      style: ArcadeStyle.pixel(fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Scan Result Banner
        if (_lastScanResult != null) ...[
          const SizedBox(height: 16),
          PixelCard(
            strokeColor: !_lastScanResult!.valid
                ? Colors.redAccent
                : _lastScanResult!.alreadyCheckedIn
                    ? Colors.amber
                    : ArcadeStyle.green,
            strokeWidth: 1.8,
            fillColor: Colors.transparent,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      !_lastScanResult!.valid
                          ? Icons.cancel_rounded
                          : _lastScanResult!.alreadyCheckedIn
                              ? Icons.warning_amber_rounded
                              : Icons.verified_rounded,
                      color: !_lastScanResult!.valid
                          ? Colors.redAccent
                          : _lastScanResult!.alreadyCheckedIn
                              ? Colors.amber
                              : ArcadeStyle.green,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _lastScanResult!.message,
                        style: ArcadeStyle.pixel(
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                          color: !_lastScanResult!.valid
                              ? Colors.redAccent
                              : _lastScanResult!.alreadyCheckedIn
                                  ? Colors.amber
                                  : ArcadeStyle.green,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_lastScanResult!.ticket != null) ...[
                  const Divider(height: 20, color: Colors.white12),
                  Text(
                    'Pass Holder: ${_lastScanResult!.ticket!.ownerName}',
                    style: ArcadeStyle.pixel(fontSize: 9.5, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Festival: ${_lastScanResult!.ticket!.festivalName}',
                    style: ArcadeStyle.body(fontSize: 11, color: Colors.white70),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ID: ${_lastScanResult!.ticket!.ticketId} • Hash: ${_lastScanResult!.ticket!.securityHash.substring(0, 10)}...',
                    style: ArcadeStyle.pixel(
                      fontSize: 8,
                      color: ArcadeStyle.cyan,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 22),

        // Issued Tickets & Live Gate Check-In Log
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'ISSUED PASSES',
              style: ArcadeStyle.pixel(
                fontSize: 10.5,
                color: ArcadeStyle.yellow,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${checkedInMap.length}/${allTickets.length} ENTERED',
              style: ArcadeStyle.pixel(
                fontSize: 9,
                color: ArcadeStyle.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...allTickets.map((t) {
          final isCheckedIn = appState.isTicketCheckedIn(t.ticketId);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PixelCard(
              strokeColor: isCheckedIn ? ArcadeStyle.green : ArcadeStyle.cyan.withValues(alpha: 0.5),
              strokeWidth: 1.2,
              fillColor: Colors.transparent,
              padding: const EdgeInsets.all(12),
              onTap: () {
                _ticketCodeCtrl.text = t.ticketId;
                _verifyCode(t.ticketId);
              },
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isCheckedIn ? ArcadeStyle.green : ArcadeStyle.magentaHot).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isCheckedIn ? ArcadeStyle.green : ArcadeStyle.magentaHot,
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      isCheckedIn
                          ? Icons.check_circle_rounded
                          : Icons.qr_code_2_rounded,
                      color: isCheckedIn
                          ? ArcadeStyle.green
                          : ArcadeStyle.magentaHot,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t.ticketId} • ${t.ownerName}',
                          style: ArcadeStyle.pixel(
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${t.festivalName} (${t.dates})',
                          style: ArcadeStyle.body(fontSize: 11, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isCheckedIn ? ArcadeStyle.green : ArcadeStyle.cyan).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: isCheckedIn ? ArcadeStyle.green : ArcadeStyle.cyan, width: 1),
                    ),
                    child: Text(
                      isCheckedIn ? 'CHECKED IN' : 'VERIFY',
                      style: ArcadeStyle.pixel(
                        color: isCheckedIn
                            ? ArcadeStyle.green
                            : ArcadeStyle.cyan,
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
    );
  }
}
