import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import '../data/legal_documents.dart';
import '../models/festival_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../services/sample_data.dart';
import '../theme/arcade_style.dart';
import '../theme/pixel_border.dart';
import '../utils/festival_date_utils.dart';
import '../widgets/legal_consent_widgets.dart';
import '../widgets/mood_status_widgets.dart';
import '../widgets/avatar_crop_dialog.dart';
import '../widgets/festival_banner_image.dart';
import '../widgets/festival_date_dropdown_selector.dart';

enum _AuthViewMode { login, createAccount, forgotPassword }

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
  _AuthViewMode _authMode = _AuthViewMode.login;

  // Shared Log In controllers
  final _loginEmailCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();
  bool _obscureLoginPassword = true;

  // Shared Create Account controllers
  final _signupEmailCtrl = TextEditingController();
  final _signupPasswordCtrl = TextEditingController();
  final _signupRepeatPasswordCtrl = TextEditingController();
  final _signupVerifyCodeCtrl = TextEditingController();
  bool _obscureSignupPassword = true;
  bool _obscureSignupRepeatPassword = true;
  bool _awaitingSignupEmailCode = false;
  bool _acceptedVisitorPrivacy = false;
  bool _acceptedVisitorTerms = false;
  bool _acceptedOrgPrivacy = false;
  bool _acceptedOrgTerms = false;

  // Shared Forgot Password controllers
  final _forgotEmailCtrl = TextEditingController();
  final _forgotResetCodeCtrl = TextEditingController();
  final _forgotNewPasswordCtrl = TextEditingController();
  final _forgotConfirmPasswordCtrl = TextEditingController();
  bool _forgotCodeSent = false;

  // Inline auth status feedback
  bool _authLoading = false;
  String? _authError;
  String? _authSuccessMessage;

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

  void _handleSignOut(AppState appState) {
    setState(() {
      _authMode = _AuthViewMode.login;
      _awaitingSignupEmailCode = false;
      _forgotCodeSent = false;
      _organizerEmailCodeVerified = false;
      _orgSentOtpCode = null;
      _selectedOrganizerAuthMethod = null;
      _authError = null;
      _authSuccessMessage = null;
      _acceptedVisitorPrivacy = false;
      _acceptedVisitorTerms = false;
      _acceptedOrgPrivacy = false;
      _acceptedOrgTerms = false;
      _loginPasswordCtrl.clear();
    });
    appState.signOutToGuest();
  }

  // Organizer Sign-in & KVK + Govt ID Verification fields
  static const String _googleIosClientId =
      '999543167097-j76lfn6kirc5hjgr4mocgs5gm9shpi3v.apps.googleusercontent.com';
  bool _isGoogleLoading = false;

  Future<void> _handleGoogleSignIn(AppState appState, {required bool isOrg}) async {
    if (_isGoogleLoading) return;
    if (kIsWeb) {
      setState(() {
        _authError = 'Google Sign-In is enabled on iOS & Android mobile apps.';
      });
      return;
    }
    setState(() {
      _isGoogleLoading = true;
      _authError = null;
      _authSuccessMessage = null;
    });
    try {
      final googleSignIn = GoogleSignIn(
        clientId: Platform.isIOS ? _googleIosClientId : null,
        scopes: const ['email', 'profile'],
      );
      // Clear cached Google Play Services / iOS selection so the account picker always shows
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      final account = await googleSignIn.signIn();
      if (account == null) return; // User cancelled
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        if (mounted) {
          setState(() => _authError = 'Could not retrieve Google authentication token.');
        }
        return;
      }
      var res = await ApiService.authGoogleLogin(
        idToken: idToken,
        accessToken: accessToken,
        expectOrganizer: isOrg,
      );
      if (!mounted) return;
      if (res.needsConsent) {
        setState(() => _isGoogleLoading = false);
        final accepted = await showGoogleFirstTimeConsentSheet(
          context,
          isOrganizer: isOrg,
          email: res.email ?? account.email,
          displayName: res.name ?? account.displayName,
        );
        if (!mounted || !accepted) return;
        setState(() => _isGoogleLoading = true);
        res = await ApiService.authGoogleLogin(
          idToken: idToken,
          accessToken: accessToken,
          expectOrganizer: isOrg,
          acceptedConsent: true,
          acceptedPrivacyVersion: LegalDocuments.privacyVersion,
          acceptedTermsVersion: isOrg
              ? LegalDocuments.organizerTermsVersion
              : LegalDocuments.visitorTermsVersion,
        );
        if (!mounted) return;
      }
      if (!res.ok || res.token == null) {
        setState(() => _authError = res.error ?? 'Google sign-in failed.');
        return;
      }
      appState.authSessionToken = res.token;
      ApiService.activeAuthToken = res.token;
      if (isOrg) {
        appState.completeOrganizerLogin(
          method: 'Google',
          email: res.email ?? account.email,
          name: res.name ?? account.displayName ?? 'Organizer',
        );
        await appState.refreshFromBackend();
      } else {
        appState.completeVisitorSignIn(
          method: 'Google',
          email: res.email ?? account.email,
          name: res.name ?? account.displayName ?? 'Festival Visitor',
          username: res.username,
          avatarBase64: res.avatarBase64,
          moodIcon: res.moodIcon,
          moodLabel: res.moodLabel,
          skipBackendRegister: true,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _authError = 'Google Sign-In error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  String? _selectedOrganizerAuthMethod; // 'Google', 'Apple', 'Email & Password'
  bool _organizerEmailCodeVerified = false;
  final _orgAuthEmailCtrl = TextEditingController();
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

  @override
  void dispose() {
    _loginEmailCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _signupEmailCtrl.dispose();
    _signupPasswordCtrl.dispose();
    _signupRepeatPasswordCtrl.dispose();
    _signupVerifyCodeCtrl.dispose();
    _forgotEmailCtrl.dispose();
    _forgotResetCodeCtrl.dispose();
    _forgotNewPasswordCtrl.dispose();
    _forgotConfirmPasswordCtrl.dispose();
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

    final isDarkSheet = Theme.of(context).brightness == Brightness.dark;
    final sheetAccent = ArcadeStyle.adaptiveCyan(context);
    final sheetText = ArcadeStyle.adaptiveText(context);
    final sheetHint = ArcadeStyle.adaptiveTextSecondary(context);

    Widget buildSheetField(
      TextEditingController ctrl,
      String label,
      IconData icon,
    ) =>
        Container(
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: sheetAccent.withValues(alpha: 0.5),
              width: 1.2,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: TextField(
            controller: ctrl,
            style: ArcadeStyle.body(color: sheetText, fontSize: 13),
            decoration: InputDecoration(
              labelText: label,
              labelStyle: ArcadeStyle.body(color: sheetHint, fontSize: 11),
              prefixIcon: Icon(icon, color: sheetAccent, size: 18),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ArcadeStyle.adaptiveBackground(context),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: sheetAccent, width: 2),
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
                    color: ArcadeStyle.adaptiveYellow(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: sheetHint),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 14),
            buildSheetField(
              nameCtrl,
              'Full Name / Business Name',
              Icons.person_outline_rounded,
            ),
            const SizedBox(height: 10),
            buildSheetField(emailCtrl, 'Email Address', Icons.email_outlined),
            const SizedBox(height: 10),
            buildSheetField(phoneCtrl, 'Phone Number', Icons.phone_outlined),
            const SizedBox(height: 10),
            buildSheetField(addressCtrl, 'Address', Icons.home_outlined),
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
                  color: sheetAccent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: sheetAccent.withValues(alpha: 0.4),
                      blurRadius: 8,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'SAVE CHANGES',
                  style: ArcadeStyle.pixel(
                    fontSize: 10,
                    color: isDarkSheet ? Colors.black : Colors.white,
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
    DateTime startDate = DateTime.now().add(const Duration(days: 30));
    DateTime endDate = DateTime.now().add(const Duration(days: 31));
    bool isMultiDay = true;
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
                TextField(
                  controller: cityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'City *',
                    hintText: 'Eindhoven',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                FestivalDateDropdownSelector(
                  startDate: startDate,
                  endDate: endDate,
                  isMultiDay: isMultiDay,
                  onChanged: (selection) => setModalState(() {
                    startDate = selection.start;
                    endDate = selection.end;
                    isMultiDay = selection.isMultiDay;
                  }),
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
                        dates: FestivalDateUtils.formatDateRange(
                          startDate,
                          isMultiDay ? endDate : null,
                        ),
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
          Builder(
            builder: (context) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final visitorColor =
                  isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan;
              final organizerColor =
                  isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta;
              final inactiveColor = isDark
                  ? Colors.white60
                  : ArcadeStyle.daylightTextSecondary;

              return Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isDark
                            ? ArcadeStyle.cyan
                            : ArcadeStyle.daylightYellow)
                        .withValues(alpha: isDark ? 0.4 : 0.75),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isOrganizerView = false;
                            _authMode = _AuthViewMode.login;
                            _authError = null;
                            _authSuccessMessage = null;
                            _awaitingSignupEmailCode = false;
                            _forgotCodeSent = false;
                          });
                          appState.setProfileViewingOrganizer(false);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_isOrganizerView
                                ? visitorColor
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: !_isOrganizerView
                                ? [
                                    BoxShadow(
                                      color: visitorColor.withValues(alpha: 0.35),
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
                                    ? (isDark ? Colors.black : Colors.white)
                                    : inactiveColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'VISITOR',
                                style: ArcadeStyle.pixel(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: !_isOrganizerView
                                      ? (isDark ? Colors.black : Colors.white)
                                      : inactiveColor,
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
                          setState(() {
                            _isOrganizerView = true;
                            _authMode = _AuthViewMode.login;
                            _authError = null;
                            _authSuccessMessage = null;
                            _awaitingSignupEmailCode = false;
                            _forgotCodeSent = false;
                          });
                          appState.setProfileViewingOrganizer(true);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isOrganizerView
                                ? organizerColor
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: _isOrganizerView
                                ? [
                                    BoxShadow(
                                      color:
                                          organizerColor.withValues(alpha: 0.35),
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
                                color: _isOrganizerView
                                    ? Colors.white
                                    : inactiveColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'ORGANIZER',
                                style: ArcadeStyle.pixel(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _isOrganizerView
                                      ? Colors.white
                                      : inactiveColor,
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
            },
          ),
          const SizedBox(height: 18),
        ],

        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(anim),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey('${isLoggedIn}_${_isOrganizerView}_${_authMode.name}'),
            child: isVisitorLoggedIn
                ? _buildVisitorSection(context, appState)
                : isOrganizerLoggedIn
                    ? _buildOrganizerSection(context, appState)
                    : !_isOrganizerView
                        ? _buildVisitorSection(context, appState)
                        : _buildOrganizerSection(context, appState),
          ),
        ),
      ],
    );
  }

  Widget _buildAuthFeedbackBanner() {
    if (_authError == null && _authSuccessMessage == null) {
      return const SizedBox.shrink();
    }
    final isError = _authError != null;
    final borderColor =
        isError ? Colors.redAccent : ArcadeStyle.adaptiveCyan(context);
    final text = _authError ?? _authSuccessMessage!;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: borderColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        text,
        style: ArcadeStyle.pixel(
          color: borderColor,
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildAuthTextField({
    required TextEditingController controller,
    String? label,
    String? hint,
    required IconData icon,
    required Color accent,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    Iterable<String>? autofillHints,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
    bool autocorrect = true,
    bool enableSuggestions = true,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final field = Container(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        autofillHints: autofillHints,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        autocorrect: autocorrect,
        enableSuggestions: enableSuggestions,
        style: ArcadeStyle.body(
          color: ArcadeStyle.adaptiveText(context),
          fontSize: 13,
        ),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: accent, size: 19),
          suffixIcon: suffixIcon,
          hintText: hint,
          hintStyle: hint == null
              ? null
              : ArcadeStyle.body(
                  color: ArcadeStyle.adaptiveTextSecondary(context),
                  fontSize: 12,
                ),
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: ArcadeStyle.pixel(
            fontSize: 8,
            color: ArcadeStyle.adaptiveTextSecondary(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        field,
      ],
    );
  }

  Widget _buildSocialAuthRow({
    required String dividerLabel,
    required Color accent,
    required VoidCallback onGoogle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);
    final btnBg = isDark ? const Color(0xFF0D0A1E) : Colors.white;
    final btnText = isDark ? Colors.white : const Color(0xFF0F172A);

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: secondaryText.withValues(alpha: 0.25))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                dividerLabel,
                style: ArcadeStyle.pixel(
                  fontSize: 8,
                  color: secondaryText,
                ),
              ),
            ),
            Expanded(child: Divider(color: secondaryText.withValues(alpha: 0.25))),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: InkWell(
              onTap: _isGoogleLoading ? null : onGoogle,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: btnBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: _isGoogleLoading
                      ? [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'SIGNING IN...',
                            style: ArcadeStyle.pixel(
                              fontSize: 8.5,
                              color: btnText,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ]
                      : [
                          Icon(Icons.g_mobiledata_rounded, color: accent, size: 26),
                          const SizedBox(width: 4),
                          Text(
                            'GOOGLE',
                            style: ArcadeStyle.pixel(
                              fontSize: 8.5,
                              color: btnText,
                              fontWeight: FontWeight.bold,
                            ),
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

  Widget _buildUnifiedLoginCard(BuildContext context, AppState appState) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOrg = _isOrganizerView;
    final accent = isOrg
        ? (isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta)
        : (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan);
    final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);

    return PixelCard(
      strokeColor: accent,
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
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: accent.withValues(alpha: 0.6)),
                ),
                child: Icon(Icons.login_rounded, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isOrg ? 'ORGANIZER LOG IN' : 'VISITOR LOG IN',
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
            isOrg
                ? 'Log in to manage your festivals, ticket check-in, and organizer profile.'
                : 'Log in with your email and password, or continue with Google.',
            style: ArcadeStyle.body(fontSize: 11.5, color: secondaryText),
          ),
          const SizedBox(height: 14),
          _buildAuthFeedbackBanner(),
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAuthTextField(
                  controller: _loginEmailCtrl,
                  label: 'EMAIL ADDRESS',
                  icon: Icons.email_outlined,
                  accent: accent,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.email,
                    AutofillHints.username,
                  ],
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 10),
                _buildAuthTextField(
                  controller: _loginPasswordCtrl,
                  label: 'PASSWORD',
                  icon: Icons.lock_outline_rounded,
                  accent: accent,
                  obscureText: _obscureLoginPassword,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureLoginPassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 18,
                      color: secondaryText,
                    ),
                    onPressed: () => setState(
                      () => _obscureLoginPassword = !_obscureLoginPassword,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _forgotEmailCtrl.text = _loginEmailCtrl.text.trim();
                        _forgotCodeSent = false;
                        _authError = null;
                        _authSuccessMessage = null;
                        _authMode = _AuthViewMode.forgotPassword;
                      });
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Forgot password?',
                      style: ArcadeStyle.body(
                        fontSize: 11.5,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _authLoading
                      ? null
                      : () async {
                          final email = _loginEmailCtrl.text.trim();
                          final password = _loginPasswordCtrl.text;
                          if (email.isEmpty || !email.contains('@')) {
                            setState(() {
                              _authError = 'Please enter a valid email address.';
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
                          final err = await appState.loginWithBackend(
                            email: email,
                            password: password,
                            expectOrganizer: isOrg,
                          );
                          if (!mounted) return;
                          if (err == null) {
                            TextInput.finishAutofillContext(shouldSave: true);
                          }
                          setState(() {
                            _authLoading = false;
                            if (err != null) {
                              _authError = err;
                            }
                          });
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _authLoading ? 'LOGGING IN...' : 'LOG IN',
                      style: ArcadeStyle.pixel(
                        fontSize: 10,
                        color: (isOrg || !isDark) ? Colors.white : Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSocialAuthRow(
            dividerLabel: 'OR LOG IN WITH',
            accent: accent,
            onGoogle: () => _handleGoogleSignIn(appState, isOrg: isOrg),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "Don't have an account? ",
                style: ArcadeStyle.body(fontSize: 12, color: secondaryText),
              ),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _authError = null;
                    _authSuccessMessage = null;
                    _awaitingSignupEmailCode = false;
                    _signupVerifyCodeCtrl.clear();
                    _signupPasswordCtrl.clear();
                    _signupRepeatPasswordCtrl.clear();
                    _acceptedVisitorPrivacy = false;
                    _acceptedVisitorTerms = false;
                    _acceptedOrgPrivacy = false;
                    _acceptedOrgTerms = false;
                    _authMode = _AuthViewMode.createAccount;
                  });
                },
                child: Text(
                  'Create account',
                  style: ArcadeStyle.pixel(
                    fontSize: 9,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildForgotPasswordCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOrg = _isOrganizerView;
    final accent = isOrg
        ? (isDark ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta)
        : (isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan);
    final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);

    return PixelCard(
      strokeColor: accent,
      strokeWidth: 2,
      fillColor: Colors.transparent,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() {
              _authError = null;
              _authSuccessMessage = null;
              _forgotCodeSent = false;
              _authMode = _AuthViewMode.login;
            }),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 16, color: accent),
                const SizedBox(width: 6),
                Text(
                  'Back to Log in',
                  style: ArcadeStyle.pixel(
                    fontSize: 8.5,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'RESET PASSWORD',
            style: ArcadeStyle.pixel(
              fontSize: 11,
              color: ArcadeStyle.adaptiveYellow(context),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Enter your registered email to receive a 6-digit password reset code.',
            style: ArcadeStyle.body(fontSize: 11.5, color: secondaryText),
          ),
          const SizedBox(height: 14),
          _buildAuthFeedbackBanner(),
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAuthTextField(
                  controller: _forgotEmailCtrl,
                  label: 'EMAIL ADDRESS',
                  icon: Icons.email_outlined,
                  accent: accent,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.email,
                    AutofillHints.username,
                  ],
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 12),
                if (!_forgotCodeSent)
                  InkWell(
                    onTap: _authLoading
                        ? null
                        : () async {
                            final email = _forgotEmailCtrl.text.trim();
                            if (email.isEmpty || !email.contains('@')) {
                              setState(() {
                                _authError =
                                    'Please enter a valid email address.';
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
                                .requestPasswordReset(email);
                            if (!mounted) return;
                            setState(() {
                              _authLoading = false;
                              if (err != null) {
                                _forgotCodeSent = false;
                                _authError = err;
                              } else {
                                _forgotCodeSent = true;
                                _authSuccessMessage =
                                    'A 6-digit reset code was sent to $email. Check your inbox (and spam folder).';
                              }
                            });
                          },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _authLoading ? 'SENDING CODE...' : 'SEND RESET CODE',
                        style: ArcadeStyle.pixel(
                          fontSize: 9.5,
                          color: (isOrg || !isDark) ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  )
                else ...[
                  _buildAuthTextField(
                    controller: _forgotResetCodeCtrl,
                    label: '6-DIGIT RESET CODE',
                    icon: Icons.pin_rounded,
                    accent: accent,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                  ),
                  const SizedBox(height: 10),
                  _buildAuthTextField(
                    controller: _forgotNewPasswordCtrl,
                    label: 'NEW PASSWORD (9+ CHARS, A-Z & SYMBOL)',
                    icon: Icons.lock_outline_rounded,
                    accent: accent,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    autocorrect: false,
                    enableSuggestions: false,
                  ),
                  const SizedBox(height: 10),
                  _buildAuthTextField(
                    controller: _forgotConfirmPasswordCtrl,
                    label: 'REPEAT NEW PASSWORD',
                    icon: Icons.lock_reset_rounded,
                    accent: accent,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    autocorrect: false,
                    enableSuggestions: false,
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _authLoading
                        ? null
                        : () async {
                            final email = _forgotEmailCtrl.text.trim();
                            final code = _forgotResetCodeCtrl.text.trim();
                            final newPass = _forgotNewPasswordCtrl.text;
                            final confirmPass = _forgotConfirmPasswordCtrl.text;
                            if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                              setState(() {
                                _authError =
                                    'Please enter the 6-digit code sent to your email.';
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
                              email: email,
                              code: code,
                              newPassword: newPass,
                            );
                            if (!mounted) return;
                            if (err == null) {
                              TextInput.finishAutofillContext(shouldSave: true);
                            }
                            setState(() {
                              _authLoading = false;
                              if (err != null) {
                                _authError = err;
                              } else {
                                _loginEmailCtrl.text = email;
                                _loginPasswordCtrl.clear();
                                _forgotResetCodeCtrl.clear();
                                _forgotNewPasswordCtrl.clear();
                                _forgotConfirmPasswordCtrl.clear();
                                _forgotCodeSent = false;
                                _authSuccessMessage =
                                    'Password updated! Log in below with your new password.';
                                _authMode = _AuthViewMode.login;
                              }
                            });
                          },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _authLoading ? 'RESETTING...' : 'RESET PASSWORD',
                        style: ArcadeStyle.pixel(
                          fontSize: 9.5,
                          color: (isOrg || !isDark) ? Colors.white : Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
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

  Widget _buildVisitorCreateAccountCard(BuildContext context, AppState appState) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan;
    final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);

    return PixelCard(
      strokeColor: accent,
      strokeWidth: 2,
      fillColor: Colors.transparent,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() {
              _authError = null;
              _authSuccessMessage = null;
              _awaitingSignupEmailCode = false;
              _authMode = _AuthViewMode.login;
            }),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 16, color: accent),
                const SizedBox(width: 6),
                Text(
                  'Back to Log in',
                  style: ArcadeStyle.pixel(
                    fontSize: 8.5,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'CREATE VISITOR ACCOUNT',
            style: ArcadeStyle.pixel(
              color: ArcadeStyle.adaptiveYellow(context),
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create your account with email & password, or continue with Google.',
            style: ArcadeStyle.body(fontSize: 11.5, color: secondaryText),
          ),
          const SizedBox(height: 14),
          _buildAuthFeedbackBanner(),
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAuthTextField(
                  controller: _signupEmailCtrl,
                  label: 'EMAIL ADDRESS',
                  icon: Icons.email_outlined,
                  accent: accent,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.email,
                    AutofillHints.username,
                  ],
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 10),
                _buildAuthTextField(
                  controller: _signupPasswordCtrl,
                  label: 'PASSWORD (9+ CHARS, A-Z & SYMBOL)',
                  icon: Icons.lock_outline_rounded,
                  accent: accent,
                  obscureText: _obscureSignupPassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureSignupPassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 18,
                      color: secondaryText,
                    ),
                    onPressed: () => setState(
                      () => _obscureSignupPassword = !_obscureSignupPassword,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _buildAuthTextField(
                  controller: _signupRepeatPasswordCtrl,
                  label: 'REPEAT PASSWORD',
                  icon: Icons.lock_outline_rounded,
                  accent: accent,
                  obscureText: _obscureSignupRepeatPassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureSignupRepeatPassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 18,
                      color: secondaryText,
                    ),
                    onPressed: () => setState(
                      () => _obscureSignupRepeatPassword =
                          !_obscureSignupRepeatPassword,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                LegalConsentCheckboxes(
                  isOrganizer: false,
                  acceptedPrivacy: _acceptedVisitorPrivacy,
                  acceptedTerms: _acceptedVisitorTerms,
                  onPrivacyChanged: (v) => setState(() {
                    _acceptedVisitorPrivacy = v;
                    if (_authError?.contains('Privacy') == true ||
                        _authError?.contains('Terms') == true) {
                      _authError = null;
                    }
                  }),
                  onTermsChanged: (v) => setState(() {
                    _acceptedVisitorTerms = v;
                    if (_authError?.contains('Privacy') == true ||
                        _authError?.contains('Terms') == true) {
                      _authError = null;
                    }
                  }),
                  accent: accent,
                ),
                const SizedBox(height: 12),
                if (!_awaitingSignupEmailCode)
                  InkWell(
                    onTap: _authLoading
                        ? null
                        : () async {
                            final email = _signupEmailCtrl.text.trim();
                            final pass = _signupPasswordCtrl.text;
                            final repeat = _signupRepeatPasswordCtrl.text;
                            if (email.isEmpty || !email.contains('@')) {
                              setState(() {
                                _authError =
                                    'Please enter a valid email address.';
                                _authSuccessMessage = null;
                              });
                              return;
                            }
                            if (pass.isEmpty || pass != repeat) {
                              setState(() {
                                _authError =
                                    'Passwords must not be empty and must match.';
                                _authSuccessMessage = null;
                              });
                              return;
                            }
                            final pwErr = _validateStrongPassword(pass);
                            if (pwErr != null) {
                              setState(() {
                                _authError = pwErr;
                                _authSuccessMessage = null;
                              });
                              return;
                            }
                            if (!_acceptedVisitorPrivacy || !_acceptedVisitorTerms) {
                              setState(() {
                                _authError =
                                    'Please accept both the Privacy Notice and Visitor Terms & Conditions to create an account.';
                                _authSuccessMessage = null;
                              });
                              return;
                            }
                            setState(() {
                              _authLoading = true;
                              _authError = null;
                              _authSuccessMessage = null;
                            });
                            final sendErr = await appState
                                .requestEmailVerificationCode(
                                  email,
                                  expectOrganizer: false,
                                );
                            if (!mounted) return;
                            if (sendErr != null) {
                              setState(() {
                                _authLoading = false;
                                _awaitingSignupEmailCode = false;
                                _authError = sendErr;
                              });
                              return;
                            }
                            setState(() {
                              _authLoading = false;
                              _awaitingSignupEmailCode = true;
                              _authError = null;
                              _authSuccessMessage =
                                  'A 6-digit verification code was sent to $email. Check your inbox (and spam folder).';
                            });
                          },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _authLoading ? 'SENDING CODE...' : 'CREATE ACCOUNT',
                        style: ArcadeStyle.pixel(
                          fontSize: 9.5,
                          color: isDark ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  )
                else ...[
                  _buildAuthTextField(
                    controller: _signupVerifyCodeCtrl,
                    label: '6-DIGIT VERIFICATION CODE',
                    icon: Icons.pin_rounded,
                    accent: ArcadeStyle.magenta,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: _authLoading
                        ? null
                        : () async {
                            final code = _signupVerifyCodeCtrl.text.trim();
                            if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                              setState(() {
                                _authError =
                                    'Please enter the 6-digit code sent to your email.';
                                _authSuccessMessage = null;
                              });
                              return;
                            }
                            if (!_acceptedVisitorPrivacy || !_acceptedVisitorTerms) {
                              setState(() {
                                _authError =
                                    'Please accept both the Privacy Notice and Visitor Terms & Conditions to create an account.';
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
                                await appState.registerVisitorWithBackend(
                              email: _signupEmailCtrl.text.trim(),
                              password: _signupPasswordCtrl.text,
                              verificationCode: code,
                              acceptedPrivacyVersion:
                                  LegalDocuments.privacyVersion,
                              acceptedTermsVersion:
                                  LegalDocuments.visitorTermsVersion,
                            );
                            if (!mounted) return;
                            if (err == null) {
                              TextInput.finishAutofillContext(shouldSave: true);
                            }
                            setState(() {
                              _authLoading = false;
                              if (err != null) {
                                _authError = err;
                              } else {
                                _awaitingSignupEmailCode = false;
                                _authMode = _AuthViewMode.login;
                              }
                            });
                          },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: ArcadeStyle.magenta,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _authLoading
                            ? 'CREATING ACCOUNT...'
                            : 'VERIFY CODE & CREATE ACCOUNT',
                        style: ArcadeStyle.pixel(
                          fontSize: 9,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSocialAuthRow(
            dividerLabel: 'OR CREATE ACCOUNT WITH',
            accent: accent,
            onGoogle: () {
              setState(() => _authMode = _AuthViewMode.login);
              _handleGoogleSignIn(appState, isOrg: false);
            },
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // VISITOR SECTION: LOG IN / CREATE ACCOUNT / FORGOT PASSWORD -> PROFILE
  // ============================================================================
  Widget _buildVisitorSection(BuildContext context, AppState appState) {
    if (!appState.isVisitorAuthenticated) {
      if (_authMode == _AuthViewMode.forgotPassword) {
        return _buildForgotPasswordCard(context);
      }
      if (_authMode == _AuthViewMode.createAccount) {
        return _buildVisitorCreateAccountCard(context, appState);
      }
      return _buildUnifiedLoginCard(context, appState);
    }

    // Authenticated Visitor Profile View
    final isDarkVisitor = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProfileBanner(
          title: appState.visitorName.trim().isNotEmpty
              ? appState.visitorName
              : (appState.visitorUsername.trim().isNotEmpty
                  ? appState.visitorUsername
                  : appState.visitorEmail),
          subtitle: '',
          subtitleWidget: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (appState.visitorMoodLabel.isNotEmpty) ...[
                GlowingMoodChip(
                  iconKey: appState.visitorMoodIcon,
                  label: appState.visitorMoodLabel,
                ),
                const SizedBox(height: 6),
              ],
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => showMoodPickerDialog(context, appState),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isDarkVisitor
                            ? ArcadeStyle.cyan
                            : ArcadeStyle.daylightCyan)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (isDarkVisitor
                              ? ArcadeStyle.cyan
                              : ArcadeStyle.daylightCyan)
                          .withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_rounded,
                        size: 12,
                        color: isDarkVisitor
                            ? ArcadeStyle.cyan
                            : ArcadeStyle.daylightCyan,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        appState.visitorMoodLabel.isEmpty ? 'Mood' : 'Edit Mood',
                        style: ArcadeStyle.pixel(
                          fontSize: 9.5,
                          color: isDarkVisitor
                              ? ArcadeStyle.cyan
                              : ArcadeStyle.daylightCyan,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          icon: Icons.person_rounded,
          glowColor:
              isDarkVisitor ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan,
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
                label: 'Username',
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
          onTap: () => _handleSignOut(appState),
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
                  'LOG OUT',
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
  // ORGANIZER SECTION: LOG IN / CREATE ACCOUNT (3-STEP + SOCIAL) / FORGOT PW
  // ============================================================================
  Widget _buildOrganizerSection(BuildContext context, AppState appState) {
    if (!appState.isOrganizerAuthenticated) {
      if (_authMode == _AuthViewMode.forgotPassword) {
        return _buildForgotPasswordCard(context);
      }
      if (_authMode != _AuthViewMode.createAccount) {
        return _buildUnifiedLoginCard(context, appState);
      }

      final isDarkOrg = Theme.of(context).brightness == Brightness.dark;
      final step1Accent = isDarkOrg ? ArcadeStyle.cyan : ArcadeStyle.daylightCyan;
      final orgAccent =
          isDarkOrg ? ArcadeStyle.magenta : ArcadeStyle.daylightMagenta;
      final fieldTextColor = ArcadeStyle.adaptiveText(context);
      final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);
      return PixelCard(
        strokeColor: orgAccent,
        strokeWidth: 2,
        fillColor: Colors.transparent,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => setState(() {
                _authError = null;
                _authSuccessMessage = null;
                _authMode = _AuthViewMode.login;
              }),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_back_rounded,
                    size: 16,
                    color: orgAccent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Back to Log in',
                    style: ArcadeStyle.pixel(
                      fontSize: 8.5,
                      color: orgAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: orgAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: orgAccent.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Icon(
                    Icons.verified_user_rounded,
                    color: orgAccent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'CREATE ORGANIZER ACCOUNT',
                    style: ArcadeStyle.pixel(
                      color: ArcadeStyle.adaptiveYellow(context),
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'To prevent fraud, festival organizers must create credentials and verify Dutch KVK registration and Official Government ID:',
              style: ArcadeStyle.body(fontSize: 11, color: secondaryText),
            ),
            const SizedBox(height: 14),

            _buildAuthFeedbackBanner(),

            // Step 1: Email, Password, Repeat Password + Verification Code (0000)
            Text(
              'STEP 1: ACCOUNT CREDENTIALS *',
              style: ArcadeStyle.pixel(
                fontSize: 9,
                color: step1Accent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAuthTextField(
                    controller: _orgAuthEmailCtrl,
                    label: 'BUSINESS EMAIL ADDRESS',
                    icon: Icons.email_outlined,
                    accent: step1Accent,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [
                      AutofillHints.email,
                      AutofillHints.username,
                    ],
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    enableSuggestions: false,
                  ),
                  const SizedBox(height: 8),
                  _buildAuthTextField(
                    controller: _signupPasswordCtrl,
                    label: 'PASSWORD (9+ CHARS, A-Z & SYMBOL)',
                    icon: Icons.lock_outline_rounded,
                    accent: step1Accent,
                    obscureText: _obscureSignupPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    enableSuggestions: false,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureSignupPassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 18,
                        color: secondaryText,
                      ),
                      onPressed: () => setState(
                        () => _obscureSignupPassword = !_obscureSignupPassword,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildAuthTextField(
                    controller: _signupRepeatPasswordCtrl,
                    label: 'REPEAT PASSWORD',
                    icon: Icons.lock_outline_rounded,
                    accent: step1Accent,
                    obscureText: _obscureSignupRepeatPassword,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureSignupRepeatPassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 18,
                        color: secondaryText,
                      ),
                      onPressed: () => setState(
                        () => _obscureSignupRepeatPassword =
                            !_obscureSignupRepeatPassword,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildAuthTextField(
                    controller: _orgOtpCtrl,
                    hint: '6-digit code',
                    icon: Icons.pin_rounded,
                    accent: orgAccent,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _authLoading
                      ? null
                      : () async {
                          final email = _orgAuthEmailCtrl.text.trim();
                          if (email.isEmpty || !email.contains('@')) {
                            setState(() {
                              _authError = 'Enter your business email first.';
                              _authSuccessMessage = null;
                            });
                            return;
                          }
                          setState(() {
                            _authLoading = true;
                            _authError = null;
                            _authSuccessMessage = null;
                          });
                          final sendErr = await appState
                              .requestEmailVerificationCode(
                                email,
                                expectOrganizer: true,
                              );
                          if (!mounted) return;
                          if (sendErr != null) {
                            setState(() {
                              _authLoading = false;
                              _orgSentOtpCode = null;
                              _organizerEmailCodeVerified = false;
                              _authError = sendErr;
                            });
                            return;
                          }
                          setState(() {
                            _authLoading = false;
                            _orgSentOtpCode = 'sent';
                            _organizerEmailCodeVerified = false;
                            _authError = null;
                            _authSuccessMessage =
                                'A 6-digit verification code was sent to $email. Check your inbox (and spam folder).';
                          });
                        },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: step1Accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _authLoading ? 'SENDING...' : 'SEND CODE',
                      style: ArcadeStyle.pixel(
                        fontSize: 8,
                        color: isDarkOrg ? Colors.black : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: _authLoading
                      ? null
                      : () async {
                          final email = _orgAuthEmailCtrl.text.trim();
                          final code = _orgOtpCtrl.text.trim();
                          if (email.isEmpty || !email.contains('@')) {
                            setState(() {
                              _authError = 'Enter your business email first.';
                              _authSuccessMessage = null;
                            });
                            return;
                          }
                          if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                            setState(() {
                              _authError =
                                  'Please enter the 6-digit code sent to your email.';
                              _authSuccessMessage = null;
                            });
                            return;
                          }
                          setState(() {
                            _authLoading = true;
                            _authError = null;
                            _authSuccessMessage = null;
                          });
                          final verifyErr = await appState.verifyEmailCode(
                            email: email,
                            code: code,
                          );
                          if (!mounted) return;
                          setState(() {
                            _authLoading = false;
                            if (verifyErr == null) {
                              _organizerEmailCodeVerified = true;
                              _selectedOrganizerAuthMethod = 'Email & Password';
                              _authError = null;
                              _authSuccessMessage = 'Business email verified!';
                            } else {
                              _organizerEmailCodeVerified = false;
                              _authError = verifyErr;
                              _authSuccessMessage = null;
                            }
                          });
                        },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: _organizerEmailCodeVerified
                          ? Colors.greenAccent
                          : orgAccent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _organizerEmailCodeVerified ? 'VERIFIED ✓' : 'VERIFY',
                      style: ArcadeStyle.pixel(
                        fontSize: 8,
                        color: _organizerEmailCodeVerified
                            ? Colors.black
                            : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_orgSentOtpCode != null && !_organizerEmailCodeVerified)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Enter the 6-digit code from your email and tap VERIFY.',
                  style: ArcadeStyle.pixel(
                    fontSize: 8,
                    color: step1Accent,
                  ),
                ),
              ),

            const SizedBox(height: 18),

            // Step 2: Business & KVK Details
            Text(
              'STEP 2: BUSINESS & KVK REGISTRATION *',
              style: ArcadeStyle.pixel(fontSize: 9, color: step1Accent, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: step1Accent.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _companyNameCtrl,
                style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.business_rounded, color: step1Accent, size: 18),
                  labelText: 'Company / Brand Name',
                  labelStyle: ArcadeStyle.body(color: secondaryText, fontSize: 11),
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
                      border: Border.all(color: step1Accent.withValues(alpha: 0.5), width: 1.2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: TextField(
                      controller: _kvkNumberCtrl,
                      style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'KVK Number (8 digits)',
                        labelStyle: ArcadeStyle.body(color: secondaryText, fontSize: 10),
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
                      border: Border.all(color: step1Accent.withValues(alpha: 0.5), width: 1.2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: TextField(
                      controller: _vatNumberCtrl,
                      style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'VAT / BTW Number',
                        labelStyle: ArcadeStyle.body(color: secondaryText, fontSize: 10),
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
                border: Border.all(color: step1Accent.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _orgPhoneCtrl,
                style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.phone_outlined, color: step1Accent, size: 18),
                  labelText: 'Business Phone Number',
                  labelStyle: ArcadeStyle.body(color: secondaryText, fontSize: 11),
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
                border: Border.all(color: step1Accent.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _orgAddressCtrl,
                style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.location_on_outlined, color: step1Accent, size: 18),
                  labelText: 'Registered Business Address',
                  labelStyle: ArcadeStyle.body(color: secondaryText, fontSize: 11),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Step 3: Official Govt. ID Verification
            Text(
              'STEP 3: OFFICIAL GOVT. ID VERIFICATION *',
              style: ArcadeStyle.pixel(fontSize: 9, color: step1Accent, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: orgAccent.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedGovIdType,
                dropdownColor: isDarkOrg ? const Color(0xFF0D0A1E) : Colors.white,
                style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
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
                border: Border.all(color: orgAccent.withValues(alpha: 0.5), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: TextField(
                controller: _govIdNumberCtrl,
                style: ArcadeStyle.body(color: fieldTextColor, fontSize: 12),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.badge_rounded, color: orgAccent, size: 18),
                  labelText: 'Document / Passport Number',
                  labelStyle: ArcadeStyle.body(color: secondaryText, fontSize: 11),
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
                  color: isDarkOrg ? const Color(0xFF0D0A1E) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _uploadedGovIdFileName != null ? ArcadeStyle.adaptiveGreen(context) : orgAccent,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _uploadedGovIdFileName != null ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                      color: _uploadedGovIdFileName != null ? ArcadeStyle.adaptiveGreen(context) : orgAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _uploadedGovIdFileName != null
                            ? 'ID UPLOADED: $_uploadedGovIdFileName'
                            : 'UPLOAD OFFICIAL GOVT. ID SCAN *',
                        overflow: TextOverflow.ellipsis,
                        style: ArcadeStyle.pixel(
                          fontSize: 8,
                          color: _uploadedGovIdFileName != null
                              ? ArcadeStyle.adaptiveGreen(context)
                              : fieldTextColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),
            LegalConsentCheckboxes(
              isOrganizer: true,
              acceptedPrivacy: _acceptedOrgPrivacy,
              acceptedTerms: _acceptedOrgTerms,
              onPrivacyChanged: (v) => setState(() {
                _acceptedOrgPrivacy = v;
                if (_authError?.contains('Privacy') == true ||
                    _authError?.contains('Terms') == true) {
                  _authError = null;
                }
              }),
              onTermsChanged: (v) => setState(() {
                _acceptedOrgTerms = v;
                if (_authError?.contains('Privacy') == true ||
                    _authError?.contains('Terms') == true) {
                  _authError = null;
                }
              }),
              accent: orgAccent,
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _authLoading
                  ? null
                  : () async {
                      if (!_acceptedOrgPrivacy || !_acceptedOrgTerms) {
                        setState(() {
                          _authError =
                              'Please accept both the Privacy Notice and Organizer Terms & Conditions to create an organizer account.';
                          _authSuccessMessage = null;
                        });
                        return;
                      }
                      final isSocial = _selectedOrganizerAuthMethod == 'Google' ||
                          _selectedOrganizerAuthMethod == 'Apple';
                      if (!isSocial) {
                        final email = _orgAuthEmailCtrl.text.trim();
                        final pass = _signupPasswordCtrl.text;
                        final repeat = _signupRepeatPasswordCtrl.text;
                        if (email.isEmpty || !email.contains('@')) {
                          setState(() {
                            _authError =
                                'Please enter a valid business email in Step 1.';
                            _authSuccessMessage = null;
                          });
                          return;
                        }
                        if (pass.isEmpty || pass != repeat) {
                          setState(() {
                            _authError =
                                'Step 1 passwords must not be empty and must match.';
                            _authSuccessMessage = null;
                          });
                          return;
                        }
                        final pwErr = _validateStrongPassword(pass);
                        if (pwErr != null) {
                          setState(() {
                            _authError = pwErr;
                            _authSuccessMessage = null;
                          });
                          return;
                        }
                        if (!_organizerEmailCodeVerified) {
                          setState(() {
                            _authError =
                                'Please send and verify the 6-digit code sent to your business email in Step 1.';
                            _authSuccessMessage = null;
                          });
                          return;
                        }
                      }
                      if (_companyNameCtrl.text.trim().isEmpty ||
                          _kvkNumberCtrl.text.trim().length < 6 ||
                          _vatNumberCtrl.text.trim().isEmpty ||
                          _orgPhoneCtrl.text.trim().isEmpty ||
                          _orgAddressCtrl.text.trim().isEmpty ||
                          _govIdNumberCtrl.text.trim().isEmpty) {
                        setState(() {
                          _authError =
                              'Please complete all Business, KVK, and Govt. ID fields.';
                          _authSuccessMessage = null;
                        });
                        return;
                      }
                      if (_uploadedGovIdFileName == null) {
                        setState(() {
                          _authError =
                              'Please upload your Official Government ID scan in Step 3.';
                          _authSuccessMessage = null;
                        });
                        return;
                      }

                      if (isSocial) {
                        setState(() {
                          _authMode = _AuthViewMode.login;
                          _authError = null;
                          _authSuccessMessage = null;
                        });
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
                        return;
                      }

                      setState(() {
                        _authLoading = true;
                        _authError = null;
                        _authSuccessMessage = null;
                      });
                      final err = await appState.registerOrganizerWithBackend(
                        companyName: _companyNameCtrl.text,
                        email: _orgAuthEmailCtrl.text,
                        password: _signupPasswordCtrl.text,
                        verificationCode: _orgOtpCtrl.text.trim(),
                        phone: _orgPhoneCtrl.text,
                        businessAddress: _orgAddressCtrl.text,
                        kvkNumber: _kvkNumberCtrl.text,
                        vatNumber: _vatNumberCtrl.text,
                        govIdType: _selectedGovIdType,
                        govIdDocumentNumber: _govIdNumberCtrl.text,
                        govIdFileName: _uploadedGovIdFileName!,
                        acceptedPrivacyVersion: LegalDocuments.privacyVersion,
                        acceptedTermsVersion:
                            LegalDocuments.organizerTermsVersion,
                      );
                      if (!mounted) return;
                      if (err == null) {
                        TextInput.finishAutofillContext(shouldSave: true);
                      }
                      setState(() {
                        _authLoading = false;
                        if (err != null) {
                          _authError = err;
                        } else {
                          _authMode = _AuthViewMode.login;
                          _organizerEmailCodeVerified = false;
                          _orgSentOtpCode = null;
                        }
                      });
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
                      _authLoading
                          ? 'SUBMITTING APPLICATION...'
                          : 'SUBMIT APPLICATION FOR APPROVAL',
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
    final isDarkOrgProfile = Theme.of(context).brightness == Brightness.dark;
    final orgCyanAccent = ArcadeStyle.adaptiveCyan(context);
    final orgMagentaAccent = ArcadeStyle.adaptiveMagenta(context);
    final orgDividerColor =
        isDarkOrgProfile ? Colors.white12 : const Color(0xFFCBD5E1);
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
          glowColor: isAccountApproved ? orgCyanAccent : Colors.amber,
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
                  style: ArcadeStyle.body(
                    fontSize: 11,
                    color: ArcadeStyle.adaptiveTextSecondary(context),
                  ),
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
                  border: Border.all(color: orgCyanAccent.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 12, color: orgCyanAccent),
                    const SizedBox(width: 4),
                    Text(
                      'EDIT',
                      style: ArcadeStyle.pixel(fontSize: 8, color: orgCyanAccent),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PixelCard(
          strokeColor: orgMagentaAccent.withValues(alpha: 0.6),
          strokeWidth: 1.5,
          fillColor: Colors.transparent,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _buildDetailTile(
                icon: Icons.business_rounded,
                label: 'Business Name',
                value: appState.organizerName,
                iconColor: orgCyanAccent,
              ),
              Divider(color: orgDividerColor, height: 1),
              _buildDetailTile(
                icon: Icons.numbers_rounded,
                label: 'KVK & VAT Number',
                value: 'KVK: ${kvk?.kvkNumber ?? "84920174"} • VAT: ${kvk?.vatNumber ?? "NL863421098B01"}',
                iconColor: ArcadeStyle.adaptiveYellow(context),
              ),
              Divider(color: orgDividerColor, height: 1),
              _buildDetailTile(
                icon: Icons.verified_user_outlined,
                label: 'Govt. ID Verification',
                value: '${kvk?.govIdType ?? "Passport"} (${kvk?.govIdDocumentNumber ?? "NW8492017"}) • ${isAccountApproved ? "Approved ✓" : "Pending Admin Review"}',
                iconColor: isAccountApproved
                    ? ArcadeStyle.adaptiveGreen(context)
                    : Colors.amber,
              ),
              Divider(color: orgDividerColor, height: 1),
              _buildDetailTile(
                icon: Icons.email_outlined,
                label: 'Business Email',
                value: appState.organizerEmail,
                iconColor: orgMagentaAccent,
              ),
              Divider(color: orgDividerColor, height: 1),
              _buildDetailTile(
                icon: Icons.phone_outlined,
                label: 'Phone Number',
                value: appState.organizerPhone,
                iconColor: orgCyanAccent,
              ),
              Divider(color: orgDividerColor, height: 1),
              _buildDetailTile(
                icon: Icons.location_on_outlined,
                label: 'Business Address',
                value: appState.organizerAddress,
                iconColor: orgMagentaAccent,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: () => _handleSignOut(appState),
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
                  'LOG OUT',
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
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 92,
      );
      if (picked != null && mounted) {
        final rawBytes = await picked.readAsBytes();
        if (!mounted) return;
        final croppedBytes = await AvatarCropDialog.show(context, rawBytes);
        if (croppedBytes == null || !mounted) return;
        widget.appState.setVisitorAvatar(base64Encode(croppedBytes));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile picture updated! Visible to friends and on the map.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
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
    Widget? subtitleWidget,
    String? badge,
    required IconData icon,
    Color glowColor = ArcadeStyle.magenta,
    String? avatarBase64,
    VoidCallback? onTapAvatar,
  }) {
    final Uint8List? avatarBytes = decodeBase64Cached(avatarBase64);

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
                    boxShadow: [
                      BoxShadow(
                        color: glowColor.withValues(alpha: 0.35),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: glowColor, width: 2.0),
                  ),
                  child: avatarBytes != null
                      ? ClipOval(
                          child: Image.memory(
                            avatarBytes,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                        )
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
                if (subtitleWidget != null)
                  subtitleWidget
                else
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
