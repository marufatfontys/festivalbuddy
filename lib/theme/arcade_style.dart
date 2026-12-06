import 'package:flutter/material.dart';

/// Arcade & Cyber theme constants and pixel text helpers from Figma design
class ArcadeStyle {
  // Brand Neon Colors
  static const Color background = Color(0xFF080713);
  static const Color cyan = Color(0xFF00FFFF);
  static const Color cyanLight = Color(0xFFA6FFFF);
  static const Color cyanBright = Color(0xFF1AFFE5);
  static const Color magenta = Color(0xFFCB30E0);
  static const Color magentaHot = Color(0xFFFF3BCC);
  static const Color yellow = Color(0xFFFFCC00);
  static const Color green = Color(0xFF34C759);
  static const Color white = Colors.white;
  static const Color black = Colors.black;

  static const Color cardSurface = Color(0xFF131124);

  // Modern Pastel Arcade Light Theme Palette (second iteration — refined hierarchy & depth)
  static const Color daylightBackground = Color(0xFFF0EAF7); // Noticeable soft lavender background
  static const Color daylightCard = Color(0xFFFFFFFF); // Crisp white surfaces
  static const Color daylightText = Color(0xFF281C32); // Rich dark plum primary text
  static const Color daylightTextSecondary = Color(0xFF75677D); // Muted purple-grey secondary
  static const Color daylightCyan = Color(0xFF008F9D); // Cyan accent & calendar icons
  static const Color daylightMagenta = Color(0xFFB52B82); // Refined magenta borders, hearts & pins
  static const Color daylightYellow = Color(0xFF281C32); // Dark plum headings
  static const Color daylightTicketYellow = Color(0xFFFFC928); // Yellow CTA & ticket prices
  static const Color daylightBorder = Color(0xFFE5D5E8); // Subtle lavender dividers & outlines
  static const Color daylightActiveNav = Color(0xFFE9E0F2); // Pale lavender active nav capsule
  static const Color daylightGreen = Color(0xFF047857); // Deep Emerald Green
  static const Color daylightPurple = Color(0xFF6D28D9); // Rich Royal Violet

  // Refined Multi-Layer Pastel Arcade Shadows (replaces neon glow in light mode)
  static const List<BoxShadow> daylightCardShadow = [
    BoxShadow(
      color: Color(0x14281C32), // subtle lavender-plum depth
      offset: Offset(0, 6),
      blurRadius: 18,
      spreadRadius: -2,
    ),
    BoxShadow(
      color: Color(0x0A281C32),
      offset: Offset(0, 2),
      blurRadius: 5,
    ),
  ];

  static const List<BoxShadow> daylightButtonShadow = [
    BoxShadow(
      color: Color(0x2BBE9100),
      offset: Offset(0, 4),
      blurRadius: 12,
      spreadRadius: -1,
    ),
  ];

  static const List<BoxShadow> daylightNavShadow = [
    BoxShadow(
      color: Color(0x1F281C32),
      offset: Offset(0, 8),
      blurRadius: 28,
      spreadRadius: -3,
    ),
    BoxShadow(
      color: Color(0x0D281C32),
      offset: Offset(0, 2),
      blurRadius: 8,
    ),
  ];

  static Color adaptiveBorder(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white12
        : daylightBorder;
  }

  static Color adaptiveCtaYellow(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? yellow
        : daylightTicketYellow;
  }

  static Color adaptiveBackground(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? background : daylightBackground;
  }

  static Color adaptiveCard(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? cardSurface : daylightCard;
  }

  static Color adaptiveText(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? Colors.white : daylightText;
  }

  static Color adaptiveTextSecondary(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? Colors.white60 : daylightTextSecondary;
  }

  static Color adaptiveCyan(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? cyan : daylightCyan;
  }

  static Color adaptiveMagenta(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? magentaHot : daylightMagenta;
  }

  static Color adaptiveYellow(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? yellow : daylightYellow;
  }

  static Color adaptiveGreen(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? green : daylightGreen;
  }

  static String activeFontFamily = 'Jersey10';

  /// Maps 'Futura' to the bundled 'Jost' geometric font so iOS, Android, and
  /// Web render identically instead of iOS substituting Apple's system Futura.
  static String get resolvedFontFamily =>
      activeFontFamily == 'Futura' ? 'Jost' : activeFontFamily;

  static List<String> get activeFontFallback =>
      const ['Helvetica Neue', 'Arial', 'sans-serif'];

  /// App Typography Style using the active user-selected font across the entire app
  static TextStyle pixel({
    double fontSize = 12.0,
    Color color = Colors.white,
    FontWeight fontWeight = FontWeight.normal,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) {
    final adjustedSize = (fontSize <= 9.0 ? fontSize + 1.5 : fontSize + 1.0) + 4.0;
    return TextStyle(
      fontFamily: resolvedFontFamily,
      fontFamilyFallback: activeFontFallback,
      fontSize: adjustedSize,
      color: color,
      fontWeight: fontWeight == FontWeight.normal ? FontWeight.w600 : fontWeight,
      letterSpacing: letterSpacing ?? 0.2,
      height: height ?? 1.35,
      shadows: shadows,
    );
  }

  /// Clean, readable body text style using the active font (+4 base size boost)
  static TextStyle body({
    double fontSize = 13.0,
    Color color = Colors.white,
    FontWeight fontWeight = FontWeight.normal,
    double? height,
  }) {
    return TextStyle(
      fontFamily: resolvedFontFamily,
      fontFamilyFallback: activeFontFallback,
      fontSize: fontSize + 4.0,
      color: color,
      fontWeight: fontWeight,
      height: height ?? 1.45,
      letterSpacing: 0.1,
    );
  }

  /// Neon Glow Shadow for Cyan (optimized for fast 60fps rendering without raster lag)
  static List<Shadow> get cyanGlow => const [
        Shadow(color: Color(0xAA00FFFF), blurRadius: 4),
      ];

  /// Neon Glow Shadow for Magenta
  static List<Shadow> get magentaGlow => const [
        Shadow(color: Color(0xAAFF04AD), blurRadius: 4),
      ];

  /// Neon Glow Shadow for Yellow
  static List<Shadow> get yellowGlow => const [
        Shadow(color: Color(0xAAFFCC00), blurRadius: 4),
      ];
}
