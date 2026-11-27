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

  // High-Contrast Daylight Accessible Palette (WCAG AA/AAA contrast that pops on light surfaces)
  static const Color daylightBackground = Color(0xFFF4F6F9);
  static const Color daylightCard = Colors.white;
  static const Color daylightText = Color(0xFF0F172A);
  static const Color daylightTextSecondary = Color(0xFF334155);
  static const Color daylightCyan = Color(0xFFB45309); // Deep Amber Gold (replaces blue in light mode)
  static const Color daylightMagenta = Color(0xFFBE185D); // Rich Deep Berry Magenta
  static const Color daylightYellow = Color(0xFFB45309); // Deep Burnt Amber Gold
  static const Color daylightTicketYellow = Color(0xFFFFCC00); // Ticket-purchase yellow for borders/icons/chips
  static const Color daylightGreen = Color(0xFF047857); // Deep Emerald Green
  static const Color daylightPurple = Color(0xFF6D28D9); // Rich Royal Violet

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
