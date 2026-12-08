import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../data/legal_documents.dart';
import '../theme/arcade_style.dart';

/// Opens a clean, scrollable full-document reader sheet for the Privacy Notice,
/// Visitor Terms & Conditions, or Organizer Terms & Conditions.
Future<void> showLegalDocumentSheet(
  BuildContext context,
  LegalDocType type,
) {
  final doc = LegalDocuments.get(type);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final accent = type == LegalDocType.organizerTerms
      ? ArcadeStyle.adaptiveMagenta(context)
      : ArcadeStyle.adaptiveCyan(context);
  final surface = isDark ? const Color(0xFF120F24) : const Color(0xFFFAF7FD);
  final primaryText = ArcadeStyle.adaptiveText(context);
  final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);
  final borderCol = isDark ? Colors.white12 : ArcadeStyle.daylightBorder;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: surface,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: accent, width: 1.8),
    ),
    builder: (sheetCtx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        builder: (_, scrollCtrl) {
          return Column(
            children: [
              // Drag pill
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: secondaryText.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
                child: Row(
                  children: [
                    Icon(
                      type == LegalDocType.privacyNotice
                          ? Icons.privacy_tip_rounded
                          : Icons.gavel_rounded,
                      color: accent,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.title,
                            style: ArcadeStyle.pixel(
                              fontSize: 11,
                              color: primaryText,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Last updated: ${doc.lastUpdated} • Version ${doc.version}',
                            style: ArcadeStyle.body(
                              fontSize: 10.5,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: secondaryText),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderCol),
              // Scrollable body
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                  itemCount: doc.sections.length,
                  itemBuilder: (_, idx) {
                    final sec = doc.sections[idx];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sec.heading,
                            style: ArcadeStyle.pixel(
                              fontSize: 10,
                              color: accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final p in sec.paragraphs) ...[
                            Text(
                              p,
                              style: ArcadeStyle.body(
                                fontSize: 11.5,
                                color: primaryText,
                                height: 1.48,
                              ),
                            ),
                            const SizedBox(height: 7),
                          ],
                          for (final b in sec.bullets) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 6, bottom: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '•  ',
                                    style: ArcadeStyle.body(
                                      fontSize: 12,
                                      color: accent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      b,
                                      style: ArcadeStyle.body(
                                        fontSize: 11.5,
                                        color: primaryText,
                                        height: 1.42,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (sec.tableRows.length > 1) ...[
                            const SizedBox(height: 4),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderCol),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  for (int r = 0; r < sec.tableRows.length; r++)
                                    Container(
                                      color: r == 0
                                          ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                                          : (r.isOdd
                                              ? (isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white)
                                              : (isDark ? Colors.transparent : const Color(0xFFF3EDF9))),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Text(
                                              sec.tableRows[r][0],
                                              style: ArcadeStyle.body(
                                                fontSize: 10.5,
                                                color: r == 0 ? accent : primaryText,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            flex: 6,
                                            child: Text(
                                              sec.tableRows[r].length > 1 ? sec.tableRows[r][1] : '',
                                              style: ArcadeStyle.body(
                                                fontSize: 10.5,
                                                color: r == 0 ? accent : secondaryText,
                                                fontWeight: r == 0 ? FontWeight.bold : FontWeight.normal,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              // Bottom Close button
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: (type == LegalDocType.organizerTerms || !isDark)
                          ? Colors.white
                          : Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: Text(
                      'CLOSE DOCUMENT',
                      style: ArcadeStyle.pixel(
                        fontSize: 9.5,
                        color: (type == LegalDocType.organizerTerms || !isDark)
                            ? Colors.white
                            : Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Reusable 2-checkbox legal consent block placed below Email & Password and
/// above the Create Account / Submit button on both Visitor and Organizer signup.
class LegalConsentCheckboxes extends StatelessWidget {
  const LegalConsentCheckboxes({
    super.key,
    required this.isOrganizer,
    required this.acceptedPrivacy,
    required this.acceptedTerms,
    required this.onPrivacyChanged,
    required this.onTermsChanged,
    required this.accent,
  });

  final bool isOrganizer;
  final bool acceptedPrivacy;
  final bool acceptedTerms;
  final ValueChanged<bool> onPrivacyChanged;
  final ValueChanged<bool> onTermsChanged;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : const Color(0xFFF6F1FB);
    final borderCol = (acceptedPrivacy && acceptedTerms)
        ? ArcadeStyle.adaptiveGreen(context).withValues(alpha: 0.7)
        : accent.withValues(alpha: 0.4);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: boxBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderCol, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCheckRow(
            context: context,
            value: acceptedPrivacy,
            onChanged: onPrivacyChanged,
            prefix: 'I have read and accept the ',
            linkLabel: 'Privacy Notice',
            suffix: ' *',
            onTapLink: () => showLegalDocumentSheet(context, LegalDocType.privacyNotice),
          ),
          const SizedBox(height: 6),
          _buildCheckRow(
            context: context,
            value: acceptedTerms,
            onChanged: onTermsChanged,
            prefix: 'I agree to the ',
            linkLabel: isOrganizer
                ? 'Organizer Terms & Conditions'
                : 'Visitor Terms & Conditions',
            suffix: ' *',
            onTapLink: () => showLegalDocumentSheet(
              context,
              isOrganizer ? LegalDocType.organizerTerms : LegalDocType.visitorTerms,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckRow({
    required BuildContext context,
    required bool value,
    required ValueChanged<bool> onChanged,
    required String prefix,
    required String linkLabel,
    required String suffix,
    required VoidCallback onTapLink,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = ArcadeStyle.adaptiveText(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 28,
          height: 28,
          child: Checkbox(
            value: value,
            onChanged: (v) => onChanged(v ?? false),
            activeColor: accent,
            checkColor: (isOrganizer || !isDark) ? Colors.white : Colors.black,
            side: BorderSide(color: accent, width: 1.5),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: ArcadeStyle.body(
                fontSize: 11,
                color: textColor,
                height: 1.35,
              ),
              children: [
                TextSpan(text: prefix),
                TextSpan(
                  text: linkLabel,
                  style: ArcadeStyle.body(
                    fontSize: 11,
                    color: accent,
                    fontWeight: FontWeight.bold,
                    height: 1.35,
                  ).copyWith(decoration: TextDecoration.underline),
                  recognizer: TapGestureRecognizer()..onTap = onTapLink,
                ),
                TextSpan(
                  text: suffix,
                  style: ArcadeStyle.body(
                    fontSize: 11,
                    color: ArcadeStyle.adaptiveMagenta(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// First-time Google Sign-In GDPR Article 6(1)(a) consent sheet.
/// Shown ONLY for brand-new Google accounts before creating any account row in SQLite.
/// Returning Google accounts bypass this completely and sign in with 1 tap.
Future<bool> showGoogleFirstTimeConsentSheet(
  BuildContext context, {
  required bool isOrganizer,
  required String email,
  String? displayName,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final accent = isOrganizer
      ? ArcadeStyle.adaptiveMagenta(context)
      : ArcadeStyle.adaptiveCyan(context);
  final surface = isDark ? const Color(0xFF141028) : Colors.white;
  final primaryText = ArcadeStyle.adaptiveText(context);
  final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);

  bool acceptedPrivacy = false;
  bool acceptedTerms = false;

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: surface,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: accent, width: 1.8),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final canContinue = acceptedPrivacy && acceptedTerms;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: secondaryText.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.verified_user_rounded, color: accent, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ONE LAST STEP TO CREATE ACCOUNT',
                        style: ArcadeStyle.pixel(
                          fontSize: 10.5,
                          color: primaryText,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Welcome${(displayName != null && displayName.trim().isNotEmpty) ? ', ${displayName.trim()}' : ''}! Before we create your Festival Buddy ${isOrganizer ? 'Organizer' : 'Visitor'} account for $email, please review and accept our policies:',
                  style: ArcadeStyle.body(
                    fontSize: 11.5,
                    color: secondaryText,
                    height: 1.42,
                  ),
                ),
                const SizedBox(height: 14),
                LegalConsentCheckboxes(
                  isOrganizer: isOrganizer,
                  acceptedPrivacy: acceptedPrivacy,
                  acceptedTerms: acceptedTerms,
                  onPrivacyChanged: (v) => setModalState(() => acceptedPrivacy = v),
                  onTermsChanged: (v) => setModalState(() => acceptedTerms = v),
                  accent: accent,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canContinue
                          ? accent
                          : secondaryText.withValues(alpha: 0.25),
                      foregroundColor: (isOrganizer || !isDark)
                          ? Colors.white
                          : Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: canContinue
                        ? () => Navigator.of(sheetCtx).pop(true)
                        : null,
                    child: Text(
                      'ACCEPT & CREATE ACCOUNT',
                      style: ArcadeStyle.pixel(
                        fontSize: 9.5,
                        color: canContinue
                            ? ((isOrganizer || !isDark) ? Colors.white : Colors.black)
                            : secondaryText,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                    child: Text(
                      'Cancel',
                      style: ArcadeStyle.body(
                        fontSize: 11.5,
                        color: secondaryText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  return result == true;
}
