import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/festival_models.dart';
import '../services/app_state.dart';
import '../services/sample_data.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';

class ProfileSecurityScreen extends StatefulWidget {
  const ProfileSecurityScreen({
    super.key,
    required this.appState,
  });

  final AppState appState;

  @override
  State<ProfileSecurityScreen> createState() => _ProfileSecurityScreenState();
}

class _ProfileSecurityScreenState extends State<ProfileSecurityScreen> {
  // 2-option toggle inside Profile: false = Visitor, true = Organizer
  bool _isOrganizerView = false;

  // Visitor Email OTP fields
  bool _showVisitorEmailOtpForm = false;
  final _visitorEmailInputCtrl =
      TextEditingController(text: 'maruf.visitor@fontys.nl');
  final _visitorOtpInputCtrl = TextEditingController();
  String? _visitorSentCode;
  String? _visitorAuthError;

  // Organizer Sign-in & KVK + Govt ID Verification fields
  String? _selectedOrganizerAuthMethod; // 'Google', 'Apple', 'Email (OTP)'
  bool _organizerEmailCodeVerified = false;
  final _orgAuthEmailCtrl = TextEditingController(text: 'contact@pulselive.nl');
  final _orgOtpCtrl = TextEditingController();
  String? _orgSentOtpCode;

  final _companyNameCtrl =
      TextEditingController(text: 'Pulse Live Events B.V.');
  final _kvkNumberCtrl = TextEditingController(text: '84920174');
  final _vatNumberCtrl = TextEditingController(text: 'NL863421098B01');
  final _orgPhoneCtrl = TextEditingController(text: '+31 40 851 9200');
  final _orgAddressCtrl = TextEditingController(
    text: 'Torenallee 20, Strijp-S, 5617 BC Eindhoven',
  );
  String _selectedGovIdType = 'Dutch / EU Passport';
  final _govIdNumberCtrl = TextEditingController(text: 'NW8492017');
  String? _uploadedGovIdFileName;
  String? _organizerFormError;

  @override
  void dispose() {
    _visitorEmailInputCtrl.dispose();
    _visitorOtpInputCtrl.dispose();
    _orgAuthEmailCtrl.dispose();
    _orgOtpCtrl.dispose();
    _companyNameCtrl.dispose();
    _kvkNumberCtrl.dispose();
    _vatNumberCtrl.dispose();
    _orgPhoneCtrl.dispose();
    _orgAddressCtrl.dispose();
    _govIdNumberCtrl.dispose();
    super.dispose();
  }

  void _openEditPersonalDetailsSheet() {
    final appState = widget.appState;
    final nameCtrl = TextEditingController(
      text: _isOrganizerView ? appState.organizerName : appState.visitorName,
    );
    final emailCtrl = TextEditingController(
      text: _isOrganizerView ? appState.organizerEmail : appState.visitorEmail,
    );
    final phoneCtrl = TextEditingController(
      text: _isOrganizerView ? appState.organizerPhone : appState.visitorPhone,
    );
    final addressCtrl = TextEditingController(
      text: _isOrganizerView
          ? appState.organizerAddress
          : appState.visitorAddress,
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ArcadeStyle.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: ArcadeStyle.cyan, width: 2),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'EDIT PERSONAL DETAILS',
                  style: ArcadeStyle.pixel(
                    fontSize: 12,
                    color: ArcadeStyle.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: nameCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Full Name / Business Name',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  prefixIcon: const Icon(Icons.person_outline_rounded, color: ArcadeStyle.cyan, size: 18),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: emailCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Email Address',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  prefixIcon: const Icon(Icons.email_outlined, color: ArcadeStyle.cyan, size: 18),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: phoneCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Phone Number',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  prefixIcon: const Icon(Icons.phone_outlined, color: ArcadeStyle.cyan, size: 18),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: addressCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Address',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  prefixIcon: const Icon(Icons.home_outlined, color: ArcadeStyle.cyan, size: 18),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                appState.updatePersonalDetails(
                  isOrganizer: _isOrganizerView,
                  name: nameCtrl.text,
                  email: emailCtrl.text,
                  phone: phoneCtrl.text,
                  address: addressCtrl.text,
                );
                Navigator.pop(ctx);
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: ArcadeStyle.cyan,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: ArcadeStyle.cyan.withValues(alpha: 0.4),
                      blurRadius: 8,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'SAVE CHANGES',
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
    );
  }

  // Requirement #2: Publish Event with All Details, Venue Cover Image & Terms & Conditions
  void _openPublishEventSheet() {
    final nameCtrl = TextEditingController();
    final taglineCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final datesCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final transportCtrl = TextEditingController();
    String selectedGenre = SampleData.allGenres.first;
    int? selectedCoverIndex = 0; // Default or custom
    String? customUploadedCoverPath;
    bool acceptedTermsAndConditions = false; // Must be checked!
    String? publishError;

    const coverOptions = [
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

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ArcadeStyle.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: ArcadeStyle.magenta, width: 2),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.rocket_launch_rounded,
                          color: ArcadeStyle.magenta,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'PUBLISH FESTIVAL EVENT',
                          style: ArcadeStyle.pixel(
                            fontSize: 11,
                            color: ArcadeStyle.yellow,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'All event details, a Venue Cover Image, and Terms & Conditions acceptance are required.',
                  style: ArcadeStyle.body(fontSize: 11, color: Colors.white60),
                ),
                const SizedBox(height: 14),
                if (publishError != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent),
                    ),
                    child: Text(
                      publishError!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ),

                // 1. Mandatory Upload / Select Venue Cover Image
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '1. Upload Cover Image *',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () async {
                        final picker = ImagePicker();
                        final img = await picker.pickImage(source: ImageSource.gallery);
                        if (img != null) {
                          setModalState(() {
                            customUploadedCoverPath = img.path;
                            selectedCoverIndex = -1;
                          });
                        }
                      },
                      icon: const Icon(Icons.file_upload_outlined, size: 16),
                      label: Text(customUploadedCoverPath != null ? 'Change Photo' : 'Upload From Device'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (customUploadedCoverPath != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      children: [
                        SizedBox(
                          height: 120,
                          width: double.infinity,
                          child: kIsWeb
                              ? Image.network(customUploadedCoverPath!, fit: BoxFit.cover)
                              : Image.file(File(customUploadedCoverPath!), fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black87,
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
                              onPressed: () => setModalState(() {
                                customUploadedCoverPath = null;
                                selectedCoverIndex = 0;
                              }),
                            ),
                          ),
                        ),
                        const Positioned(
                          bottom: 8,
                          left: 8,
                          child: Chip(
                            backgroundColor: Colors.black87,
                            avatar: Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 16),
                            label: Text('Custom Cover Loaded', style: TextStyle(color: Colors.white, fontSize: 11)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                const Text(
                  'Or pick a venue style template:',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey),
                ),
                const SizedBox(height: 6),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.3,
                  ),
                  itemCount: coverOptions.length,
                  itemBuilder: (context, idx) {
                    final opt = coverOptions[idx];
                    final isSel = selectedCoverIndex == idx;
                    return GestureDetector(
                      onTap: () => setModalState(() {
                        selectedCoverIndex = idx;
                        customUploadedCoverPath = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [opt.c1, opt.c2]),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel ? Colors.white : Colors.transparent,
                            width: isSel ? 3 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(opt.icon, color: Colors.white, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                opt.label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isSel)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 14),
                const Text(
                  '2. Event Details *',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Festival Name *',
                    hintText: 'e.g., Eindhoven Neon Pulse',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: taglineCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short Tagline *',
                    hintText: 'e.g., 3 Days of Electronic & Light Art',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cityCtrl,
                        decoration: const InputDecoration(
                          labelText: 'City *',
                          hintText: 'Eindhoven',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: datesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Event Dates *',
                          hintText: '06–07 Sep',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedGenre,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Music Genre *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: SampleData.allGenres
                            .map(
                              (g) => DropdownMenuItem(
                                value: g,
                                child: Text(g, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => selectedGenre = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 105,
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Price (€) *',
                          hintText: '65',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: venueCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Exact Venue Address *',
                    hintText: 'Strijp-S Grounds, Eindhoven',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: transportCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Shuttle & Public Transport Info *',
                    hintText: 'Free shuttle from Central Station every 10m',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Mandatory Terms & Conditions Checkbox
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: acceptedTermsAndConditions,
                  onChanged: (v) => setModalState(
                    () => acceptedTermsAndConditions = v ?? false,
                  ),
                  title: const Text(
                    'I agree to the Festival Buddy Organizer Terms & Conditions (providing free drinking water, first aid, and verified event details). *',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF2E93),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      if (selectedCoverIndex == null) {
                        setModalState(() {
                          publishError =
                              'Please select a Venue Cover Image above.';
                        });
                        return;
                      }
                      if (nameCtrl.text.trim().isEmpty ||
                          taglineCtrl.text.trim().isEmpty ||
                          cityCtrl.text.trim().isEmpty ||
                          datesCtrl.text.trim().isEmpty ||
                          venueCtrl.text.trim().isEmpty ||
                          priceCtrl.text.trim().isEmpty ||
                          transportCtrl.text.trim().isEmpty) {
                        setModalState(() {
                          publishError =
                              'Please fill in all required event details (*).';
                        });
                        return;
                      }
                      if (!acceptedTermsAndConditions) {
                        setModalState(() {
                          publishError =
                              'You must check and accept the Terms & Conditions to publish.';
                        });
                        return;
                      }

                      final chosenCover = selectedCoverIndex != null && selectedCoverIndex! >= 0
                          ? coverOptions[selectedCoverIndex!]
                          : coverOptions.first;
                      widget.appState.createFestivalListing(
                        name: nameCtrl.text,
                        tagline: taglineCtrl.text,
                        dates: datesCtrl.text,
                        city: cityCtrl.text,
                        venueAddress: venueCtrl.text,
                        distanceKm: 8,
                        priceEur: double.tryParse(priceCtrl.text) ?? 65.0,
                        genres: [selectedGenre],
                        howToGetThere: transportCtrl.text,
                        publicTransportInfo: transportCtrl.text,
                        festivalTransportOffer:
                            'Free shuttle bus & guarded bike parking included.',
                        coverImageLabel: customUploadedCoverPath != null ? 'Uploaded Custom Banner' : chosenCover.label,
                        coverIcon: chosenCover.icon,
                        bannerImagePath: customUploadedCoverPath,
                        primaryColor: chosenCover.c1,
                        secondaryColor: chosenCover.c2,
                        ecoCommitments: const EcoCommitments(
                          freeDrinkingWater: true,
                          firstAidAndQuietZone: true,
                          publicTransportIncluded: true,
                          bicycleParking: true,
                          reusableCupsOnly: true,
                          recyclingStations: true,
                          renewableEnergy: true,
                          safeSpaceStewards: true,
                          localEcoPartners: true,
                        ),
                      );
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Event submitted for review! Awaiting admin approval before publishing to Discover.',
                          ),
                          backgroundColor: Color(0xFF7C3AED),
                        ),
                      );
                    },
                    icon: const Icon(Icons.publish_rounded),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 13),
                      child: Text(
                        'Publish Event',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final isVisitorLoggedIn = appState.isVisitorAuthenticated;
    final isOrganizerLoggedIn = appState.isOrganizerAuthenticated;
    final isLoggedIn = isVisitorLoggedIn || isOrganizerLoggedIn;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        // 2-Option Toggle: Visitor | Organizer (ONLY visible when signed out as Guest)
        if (!isLoggedIn) ...[
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.4), width: 1.5),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _isOrganizerView = false);
                      appState.setProfileViewingOrganizer(false);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_isOrganizerView ? ArcadeStyle.cyan : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: !_isOrganizerView
                            ? [
                                BoxShadow(
                                  color: ArcadeStyle.cyan.withValues(alpha: 0.4),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.person_rounded,
                            size: 16,
                            color: !_isOrganizerView
                                ? Colors.black
                                : (Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white60
                                    : ArcadeStyle.daylightTextSecondary),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'VISITOR',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: !_isOrganizerView
                                  ? Colors.black
                                  : (Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white60
                                      : ArcadeStyle.daylightTextSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _isOrganizerView = true);
                      appState.setProfileViewingOrganizer(true);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _isOrganizerView ? ArcadeStyle.magenta : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: _isOrganizerView
                            ? [
                                BoxShadow(
                                  color: ArcadeStyle.magenta.withValues(alpha: 0.4),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.stadium_rounded,
                            size: 16,
                            color: _isOrganizerView ? Colors.white : Colors.white60,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'ORGANIZER',
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _isOrganizerView ? Colors.white : Colors.white60,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        if (isVisitorLoggedIn)
          _buildVisitorSection(context, appState)
        else if (isOrganizerLoggedIn)
          _buildOrganizerSection(context, appState)
        else if (!_isOrganizerView)
          _buildVisitorSection(context, appState)
        else
          _buildOrganizerSection(context, appState),
      ],
    );
  }

  // ============================================================================
  // VISITOR SECTION: 3 SIGN-IN OPTIONS (GOOGLE / APPLE / EMAIL OTP) -> PROFILE
  // ============================================================================
  Widget _buildVisitorSection(BuildContext context, AppState appState) {
    if (!appState.isVisitorAuthenticated) {
      return PixelCard(
        strokeColor: ArcadeStyle.cyan,
        strokeWidth: 2,
        fillColor: Colors.transparent,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.cyan.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.6)),
                  ),
                  child: const Icon(Icons.login_rounded, color: ArcadeStyle.cyan, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'VISITOR SIGN IN',
                    style: ArcadeStyle.pixel(
                      color: ArcadeStyle.adaptiveYellow(context),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Currently browsing as Guest. Sign in with Google, Apple, or Email Verification Code for saved passes and custom alerts:',
              style: ArcadeStyle.body(
                fontSize: 11,
                color: ArcadeStyle.adaptiveTextSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            if (_visitorAuthError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.redAccent),
                ),
                child: Text(
                  _visitorAuthError!,
                  style: ArcadeStyle.pixel(
                    color: Colors.redAccent,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

            // Option 1: Google Sign-In
            InkWell(
              onTap: () {
                appState.completeVisitorSignIn(
                  method: 'Google',
                  email: 'maruf.google@gmail.com',
                  name: 'Maruf Ahmed',
                );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D0A1E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.7), width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.g_mobiledata_rounded, color: ArcadeStyle.cyan, size: 26),
                    const SizedBox(width: 8),
                    Text(
                      'CONTINUE WITH GOOGLE',
                      style: ArcadeStyle.pixel(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Option 2: Apple Sign-In
            InkWell(
              onTap: () {
                appState.completeVisitorSignIn(
                  method: 'Apple ID',
                  email: 'maruf.apple@icloud.com',
                  name: 'Maruf Ahmed',
                );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D0A1E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white38, width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.apple_rounded, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'CONTINUE WITH APPLE',
                      style: ArcadeStyle.pixel(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Option 3: Email with Verification Code
            InkWell(
              onTap: () => setState(
                () => _showVisitorEmailOtpForm = !_showVisitorEmailOtpForm,
              ),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D0A1E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ArcadeStyle.magenta.withValues(alpha: 0.7), width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.mark_email_read_rounded, color: ArcadeStyle.magenta, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'CONTINUE WITH EMAIL (CODE)',
                      style: ArcadeStyle.pixel(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),

            if (_showVisitorEmailOtpForm) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.6), width: 1.5),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      child: TextField(
                        controller: _visitorEmailInputCtrl,
                        style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                        decoration: InputDecoration(
                          hintText: 'Enter Email Address',
                          hintStyle: ArcadeStyle.body(color: Colors.white38, fontSize: 11),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      final code = appState.sendEmailVerificationCode(
                        _visitorEmailInputCtrl.text,
                      );
                      setState(() {
                        _visitorSentCode = code;
                        _visitorOtpInputCtrl.text = code;
                        _visitorAuthError = null;
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.cyan,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'SEND CODE',
                        style: ArcadeStyle.pixel(fontSize: 8, color: Colors.black, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              if (_visitorSentCode != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Code sent to email: $_visitorSentCode',
                  style: ArcadeStyle.pixel(fontSize: 8, color: ArcadeStyle.cyanLight),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ArcadeStyle.magenta.withValues(alpha: 0.6), width: 1.5),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: TextField(
                  controller: _visitorOtpInputCtrl,
                  style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.pin_rounded, color: ArcadeStyle.magenta, size: 18),
                    hintText: 'Enter 6-Digit Code',
                    hintStyle: ArcadeStyle.body(color: Colors.white38, fontSize: 11),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () {
                  if (!appState.verifyEmailOtpCode(_visitorOtpInputCtrl.text)) {
                    setState(() {
                      _visitorAuthError =
                          'Invalid verification code. Tap "SEND CODE" first.';
                    });
                    return;
                  }
                  appState.completeVisitorSignIn(
                    method: 'Email (Code Verified)',
                    email: _visitorEmailInputCtrl.text,
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.magenta,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: ArcadeStyle.magenta.withValues(alpha: 0.4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'VERIFY CODE & SIGN IN',
                    style: ArcadeStyle.pixel(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Authenticated Visitor Profile View
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProfileBanner(
          title: appState.visitorName,
          subtitle:
              '${appState.visitorEmail} • Signed in via ${appState.visitorAuthMethod}',
          icon: Icons.person_rounded,
          glowColor: ArcadeStyle.cyan,
          avatarBase64: appState.visitorAvatarBase64,
          onTapAvatar: _pickProfileAvatar,
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PERSONAL DETAILS',
              style: ArcadeStyle.pixel(
                fontSize: 10,
                color: ArcadeStyle.adaptiveYellow(context),
                fontWeight: FontWeight.bold,
              ),
            ),
            InkWell(
              onTap: _openEditPersonalDetailsSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: ArcadeStyle.adaptiveCyan(context).withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 12,
                      color: ArcadeStyle.adaptiveCyan(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'EDIT',
                      style: ArcadeStyle.pixel(
                        fontSize: 8,
                        color: ArcadeStyle.adaptiveCyan(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PixelCard(
          strokeColor: ArcadeStyle.cyan.withValues(alpha: 0.6),
          strokeWidth: 1.5,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _buildDetailTile(
                icon: Icons.alternate_email_rounded,
                label: 'Unique Community Username',
                value: appState.visitorUsername,
                iconColor: ArcadeStyle.adaptiveCyan(context),
              ),
              Divider(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white12
                    : const Color(0xFFCBD5E1),
                height: 1,
              ),
              _buildDetailTile(
                icon: Icons.badge_outlined,
                label: 'Full Name',
                value: appState.visitorName,
                iconColor: ArcadeStyle.adaptiveMagenta(context),
              ),
              Divider(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white12
                    : const Color(0xFFCBD5E1),
                height: 1,
              ),
              _buildDetailTile(
                icon: Icons.email_outlined,
                label: 'Email Address',
                value: appState.visitorEmail,
                iconColor: ArcadeStyle.adaptiveYellow(context),
              ),
              Divider(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white12
                    : const Color(0xFFCBD5E1),
                height: 1,
              ),
              _buildDetailTile(
                icon: Icons.phone_outlined,
                label: 'Phone Number',
                value: appState.visitorPhone,
                iconColor: ArcadeStyle.adaptiveCyan(context),
              ),
              Divider(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white12
                    : const Color(0xFFCBD5E1),
                height: 1,
              ),
              _buildDetailTile(
                icon: Icons.location_on_outlined,
                label: 'Address',
                value: appState.visitorAddress,
                iconColor: ArcadeStyle.adaptiveMagenta(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: appState.signOutToGuest,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.6), width: 1.5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18),
                const SizedBox(width: 8),
                Text(
                  'SIGN OUT TO GUEST VIEW',
                  style: ArcadeStyle.pixel(fontSize: 9, color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
  // ============================================================================
  // ORGANIZER SECTION: GOOGLE/APPLE/EMAIL OTP + KVK & GOVT ID VERIFICATION
  // ============================================================================
  Widget _buildOrganizerSection(BuildContext context, AppState appState) {
    if (!appState.isOrganizerAuthenticated) {
      return PixelCard(
        strokeColor: ArcadeStyle.magenta,
        strokeWidth: 2,
        fillColor: Colors.transparent,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: ArcadeStyle.magenta.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ArcadeStyle.magenta.withValues(alpha: 0.6)),
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: ArcadeStyle.magenta, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ORGANIZER VERIFICATION & SIGN IN',
                    style: ArcadeStyle.pixel(
                      color: ArcadeStyle.yellow,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'To prevent fraud, festival organizers must authenticate and verify Dutch KVK registration and Official Government ID:',
              style: ArcadeStyle.body(fontSize: 11, color: Colors.white70),
            ),
            const SizedBox(height: 16),

            if (_organizerFormError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.redAccent),
                ),
                child: Text(
                  _organizerFormError!,
                  style: ArcadeStyle.pixel(
                    color: Colors.redAccent,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

            // Step 1: 3 Sign-In Options (Google, Apple, Email with Verification Code)
            Text(
              'STEP 1: CHOOSE SIGN-IN METHOD',
              style: ArcadeStyle.pixel(fontSize: 9, color: ArcadeStyle.cyan, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _selectedOrganizerAuthMethod = 'Google';
                      _organizerEmailCodeVerified = true;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedOrganizerAuthMethod == 'Google'
                            ? ArcadeStyle.cyan.withValues(alpha: 0.2)
                            : const Color(0xFF0D0A1E),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _selectedOrganizerAuthMethod == 'Google' ? ArcadeStyle.cyan : Colors.white24,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.g_mobiledata_rounded, color: ArcadeStyle.cyan, size: 22),
                          const SizedBox(width: 4),
                          Text(
                            'GOOGLE',
                            style: ArcadeStyle.pixel(
                              fontSize: 8,
                              color: _selectedOrganizerAuthMethod == 'Google' ? ArcadeStyle.cyan : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _selectedOrganizerAuthMethod = 'Apple';
                      _organizerEmailCodeVerified = true;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedOrganizerAuthMethod == 'Apple'
                            ? Colors.white12
                            : const Color(0xFF0D0A1E),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _selectedOrganizerAuthMethod == 'Apple' ? Colors.white : Colors.white24,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.apple_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            'APPLE',
                            style: ArcadeStyle.pixel(
                              fontSize: 8,
                              color: _selectedOrganizerAuthMethod == 'Apple' ? Colors.white : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _selectedOrganizerAuthMethod = 'Email (OTP)';
                      _organizerEmailCodeVerified = false;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _selectedOrganizerAuthMethod == 'Email (OTP)'
                            ? ArcadeStyle.magenta.withValues(alpha: 0.2)
                            : const Color(0xFF0D0A1E),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _selectedOrganizerAuthMethod == 'Email (OTP)' ? ArcadeStyle.magenta : Colors.white24,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.mark_email_read_rounded, color: ArcadeStyle.magenta, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            'EMAIL',
                            style: ArcadeStyle.pixel(
                              fontSize: 8,
                              color: _selectedOrganizerAuthMethod == 'Email (OTP)' ? ArcadeStyle.magenta : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (_selectedOrganizerAuthMethod == 'Email (OTP)') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.6), width: 1.5),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      child: TextField(
                        controller: _orgAuthEmailCtrl,
                        style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                        decoration: InputDecoration(
                          hintText: 'Enter Business Email',
                          hintStyle: ArcadeStyle.body(color: Colors.white38, fontSize: 11),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      final code = appState.sendEmailVerificationCode(
                        _orgAuthEmailCtrl.text,
                      );
                      setState(() {
                        _orgSentOtpCode = code;
                        _orgOtpCtrl.text = code;
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.cyan,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'SEND CODE',
                        style: ArcadeStyle.pixel(fontSize: 8, color: Colors.black, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              if (_orgSentOtpCode != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Code sent to email: $_orgSentOtpCode',
                    style: ArcadeStyle.pixel(fontSize: 8, color: ArcadeStyle.cyanLight),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: ArcadeStyle.magenta.withValues(alpha: 0.6), width: 1.5),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      child: TextField(
                        controller: _orgOtpCtrl,
                        style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                        decoration: InputDecoration(
                          hintText: 'Enter 6-Digit Code',
                          hintStyle: ArcadeStyle.body(color: Colors.white38, fontSize: 11),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      if (appState.verifyEmailOtpCode(_orgOtpCtrl.text)) {
                        setState(() => _organizerEmailCodeVerified = true);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: _organizerEmailCodeVerified ? Colors.greenAccent : ArcadeStyle.magenta,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _organizerEmailCodeVerified ? 'VERIFIED ✓' : 'VERIFY',
                        style: ArcadeStyle.pixel(
                          fontSize: 8,
                          color: _organizerEmailCodeVerified ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 18),

            // Step 2: Business & KVK Details
            Text(
              'STEP 2: BUSINESS & KVK REGISTRATION *',
              style: ArcadeStyle.pixel(fontSize: 9, color: ArcadeStyle.cyan, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _companyNameCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.business_rounded, color: ArcadeStyle.cyan, size: 18),
                  labelText: 'Company / Brand Name',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: TextField(
                      controller: _kvkNumberCtrl,
                      style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'KVK Number (8 digits)',
                        labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 10),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: TextField(
                      controller: _vatNumberCtrl,
                      style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'VAT / BTW Number',
                        labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 10),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _orgPhoneCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.phone_outlined, color: ArcadeStyle.cyan, size: 18),
                  labelText: 'Business Phone Number',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _orgAddressCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.location_on_outlined, color: ArcadeStyle.cyan, size: 18),
                  labelText: 'Registered Business Address',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Step 3: Official Govt. ID Verification
            Text(
              'STEP 3: OFFICIAL GOVT. ID VERIFICATION *',
              style: ArcadeStyle.pixel(fontSize: 9, color: ArcadeStyle.cyan, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.magenta.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedGovIdType,
                dropdownColor: const Color(0xFF0D0A1E),
                style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                items: const [
                  DropdownMenuItem(value: 'Dutch / EU Passport', child: Text('Dutch / EU Passport')),
                  DropdownMenuItem(value: 'National Identity Card (ID)', child: Text('National Identity Card (ID)')),
                  DropdownMenuItem(value: 'Official Driver License', child: Text('Official Driver License')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedGovIdType = v);
                },
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ArcadeStyle.magenta.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _govIdNumberCtrl,
                style: ArcadeStyle.body(color: Colors.white, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.badge_rounded, color: ArcadeStyle.magenta, size: 18),
                  labelText: 'Document / Passport Number',
                  labelStyle: ArcadeStyle.body(color: Colors.white60, fontSize: 11),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () {
                setState(() {
                  _uploadedGovIdFileName = 'Official_Govt_ID_${_govIdNumberCtrl.text}_Scan.pdf';
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D0A1E),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _uploadedGovIdFileName != null ? Colors.greenAccent : ArcadeStyle.magenta,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _uploadedGovIdFileName != null ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                      color: _uploadedGovIdFileName != null ? Colors.greenAccent : ArcadeStyle.magenta,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _uploadedGovIdFileName != null
                          ? 'ID UPLOADED: $_uploadedGovIdFileName'
                          : 'UPLOAD OFFICIAL GOVT. ID SCAN *',
                      style: ArcadeStyle.pixel(
                        fontSize: 8,
                        color: _uploadedGovIdFileName != null ? Colors.greenAccent : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            InkWell(
              onTap: () {
                if (_selectedOrganizerAuthMethod == null) {
                  setState(() {
                    _organizerFormError = 'Please select Google, Apple, or Email sign-in in Step 1.';
                  });
                  return;
                }
                if (_selectedOrganizerAuthMethod == 'Email (OTP)' && !_organizerEmailCodeVerified) {
                  setState(() {
                    _organizerFormError = 'Please send and verify your 6-digit email code in Step 1.';
                  });
                  return;
                }
                if (_companyNameCtrl.text.trim().isEmpty ||
                    _kvkNumberCtrl.text.trim().length < 6 ||
                    _vatNumberCtrl.text.trim().isEmpty ||
                    _orgPhoneCtrl.text.trim().isEmpty ||
                    _orgAddressCtrl.text.trim().isEmpty ||
                    _govIdNumberCtrl.text.trim().isEmpty) {
                  setState(() {
                    _organizerFormError = 'Please complete all Business, KVK, and Govt. ID fields.';
                  });
                  return;
                }
                if (_uploadedGovIdFileName == null) {
                  setState(() {
                    _organizerFormError = 'Please upload your Official Government ID scan in Step 3.';
                  });
                  return;
                }

                appState.completeOrganizerRegistration(
                  authMethod: _selectedOrganizerAuthMethod!,
                  companyName: _companyNameCtrl.text,
                  email: _orgAuthEmailCtrl.text,
                  phone: _orgPhoneCtrl.text,
                  businessAddress: _orgAddressCtrl.text,
                  kvkNumber: _kvkNumberCtrl.text,
                  vatNumber: _vatNumberCtrl.text,
                  govIdType: _selectedGovIdType,
                  govIdDocumentNumber: _govIdNumberCtrl.text,
                  govIdFileName: _uploadedGovIdFileName!,
                );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: ArcadeStyle.magenta,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: ArcadeStyle.magenta.withValues(alpha: 0.5),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'SUBMIT APPLICATION FOR APPROVAL',
                      style: ArcadeStyle.pixel(fontSize: 8.5, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Signed-in Organizer Profile & Publish Event View
    final kvk = appState.organizerKvkVerification;
    final isAccountApproved = appState.isCurrentOrganizerApproved;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProfileBanner(
          title: appState.organizerName,
          subtitle: isAccountApproved
              ? 'KVK: ${kvk?.kvkNumber ?? "84920174"} • Approved by Admin ✓'
              : 'KVK: ${kvk?.kvkNumber ?? "84920174"} • Awaiting Admin Verification',
          badge: isAccountApproved ? 'VERIFIED ORGANIZER' : '⏳ PENDING ADMIN APPROVAL',
          icon: isAccountApproved ? Icons.stadium_rounded : Icons.hourglass_top_rounded,
          glowColor: isAccountApproved ? ArcadeStyle.cyan : Colors.amber,
        ),
        const SizedBox(height: 16),

        // Publish Section: Locked with Pending Approval Banner until Admin approves the organizer account!
        if (!isAccountApproved)
          PixelCard(
            strokeColor: Colors.amber,
            strokeWidth: 1.8,
            fillColor: Colors.transparent,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.lock_clock_rounded, color: Colors.amber, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'ACCOUNT PENDING APPROVAL',
                        style: ArcadeStyle.pixel(
                          color: Colors.amber,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Your organizer application is in the Admin Panel approval queue. You can explore the app, but publishing festivals unlocks once approved.',
                  style: ArcadeStyle.body(fontSize: 11, color: Colors.white70),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    await appState.refreshFromBackend();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            appState.isCurrentOrganizerApproved
                                ? '🎉 Account approved! You can now publish events.'
                                : 'Still awaiting Admin approval in the Web Admin Panel.',
                          ),
                        ),
                      );
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.7)),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.refresh_rounded, color: Colors.amber, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'CHECK APPROVAL STATUS',
                          style: ArcadeStyle.pixel(fontSize: 8, color: Colors.amber, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          InkWell(
            onTap: _openPublishEventSheet,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [ArcadeStyle.magenta, Color(0xFFFF2E93)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: ArcadeStyle.magenta.withValues(alpha: 0.5),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_photo_alternate_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'PUBLISH A NEW FESTIVAL EVENT',
                    style: ArcadeStyle.pixel(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'BUSINESS & IDENTITY DETAILS',
              style: ArcadeStyle.pixel(
                fontSize: 10,
                color: ArcadeStyle.yellow,
                fontWeight: FontWeight.bold,
              ),
            ),
            InkWell(
              onTap: _openEditPersonalDetailsSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.edit_outlined, size: 12, color: ArcadeStyle.cyan),
                    const SizedBox(width: 4),
                    Text(
                      'EDIT',
                      style: ArcadeStyle.pixel(fontSize: 8, color: ArcadeStyle.cyan),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PixelCard(
          strokeColor: ArcadeStyle.magenta.withValues(alpha: 0.6),
          strokeWidth: 1.5,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _buildDetailTile(
                icon: Icons.business_rounded,
                label: 'Business Name',
                value: appState.organizerName,
                iconColor: ArcadeStyle.cyan,
              ),
              const Divider(color: Colors.white12, height: 1),
              _buildDetailTile(
                icon: Icons.numbers_rounded,
                label: 'KVK & VAT Number',
                value: 'KVK: ${kvk?.kvkNumber ?? "84920174"} • VAT: ${kvk?.vatNumber ?? "NL863421098B01"}',
                iconColor: ArcadeStyle.yellow,
              ),
              const Divider(color: Colors.white12, height: 1),
              _buildDetailTile(
                icon: Icons.verified_user_outlined,
                label: 'Govt. ID Verification',
                value: '${kvk?.govIdType ?? "Passport"} (${kvk?.govIdDocumentNumber ?? "NW8492017"}) • ${isAccountApproved ? "Approved ✓" : "Pending Admin Review"}',
                iconColor: isAccountApproved ? Colors.greenAccent : Colors.amber,
              ),
              const Divider(color: Colors.white12, height: 1),
              _buildDetailTile(
                icon: Icons.email_outlined,
                label: 'Business Email',
                value: appState.organizerEmail,
                iconColor: ArcadeStyle.magenta,
              ),
              const Divider(color: Colors.white12, height: 1),
              _buildDetailTile(
                icon: Icons.phone_outlined,
                label: 'Phone Number',
                value: appState.organizerPhone,
                iconColor: ArcadeStyle.cyan,
              ),
              const Divider(color: Colors.white12, height: 1),
              _buildDetailTile(
                icon: Icons.location_on_outlined,
                label: 'Business Address',
                value: appState.organizerAddress,
                iconColor: ArcadeStyle.magenta,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: appState.signOutToGuest,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.6), width: 1.5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18),
                const SizedBox(width: 8),
                Text(
                  'SIGN OUT TO GUEST VIEW',
                  style: ArcadeStyle.pixel(fontSize: 9, color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickProfileAvatar() async {
    try {
      final picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 85,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        widget.appState.setVisitorAvatar(base64Encode(bytes));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile picture updated! Visible to friends and on the map.'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e')),
        );
      }
    }
  }

  Widget _buildProfileBanner({
    required String title,
    required String subtitle,
    String? badge,
    required IconData icon,
    Color glowColor = ArcadeStyle.magenta,
    String? avatarBase64,
    VoidCallback? onTapAvatar,
  }) {
    Uint8List? avatarBytes;
    if (avatarBase64 != null && avatarBase64.isNotEmpty) {
      try {
        avatarBytes = base64Decode(avatarBase64);
      } catch (_) {}
    }

    return PixelCard(
      strokeColor: glowColor,
      strokeWidth: 2,
      fillColor: Colors.transparent,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          GestureDetector(
            onTap: onTapAvatar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: glowColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: glowColor, width: 2.0),
                    boxShadow: [
                      BoxShadow(
                        color: glowColor.withValues(alpha: 0.35),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: avatarBytes != null
                      ? Image.memory(avatarBytes, fit: BoxFit.cover)
                      : Icon(
                          icon,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : ArcadeStyle.daylightText,
                          size: 28,
                        ),
                ),
                if (onTapAvatar != null)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.magentaHot,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFF131124), width: 1.5),
                      ),
                      child: const Icon(
                        Icons.camera_alt_rounded,
                        color: Colors.white,
                        size: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (badge != null && badge.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: ArcadeStyle.yellow.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: ArcadeStyle.yellow, width: 1),
                    ),
                    child: Text(
                      badge,
                      style: ArcadeStyle.pixel(
                        color: ArcadeStyle.yellow,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  title.toUpperCase(),
                  style: ArcadeStyle.pixel(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : ArcadeStyle.daylightText,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: ArcadeStyle.body(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : ArcadeStyle.daylightTextSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailTile({
    required IconData icon,
    required String label,
    required String value,
    Color iconColor = ArcadeStyle.cyan,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: iconColor.withValues(alpha: 0.4), width: 1),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: ArcadeStyle.pixel(
                    fontSize: 8,
                    color: isDark ? ArcadeStyle.cyanLight : ArcadeStyle.daylightCyan,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: ArcadeStyle.body(
                    fontSize: 12,
                    color: isDark ? Colors.white : ArcadeStyle.daylightText,
                    fontWeight: FontWeight.bold,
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
