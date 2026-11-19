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

  /// Pixel Font Style using 'PressStart2P' with safe monospace fallback
  static TextStyle pixel({
    double fontSize = 12.5,
    Color color = Colors.white,
    FontWeight fontWeight = FontWeight.normal,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) {
    return TextStyle(
      fontFamily: 'PressStart2P',
      fontFamilyFallback: const ['Courier', 'monospace', 'Courier New'],
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing ?? -0.2,
      height: height ?? 1.3,
      shadows: shadows,
    );
  }

  /// Neon Glow Shadow for Cyan
  static List<Shadow> get cyanGlow => const [
        Shadow(color: Color(0xFF00FFFF), blurRadius: 4),
        Shadow(color: Color(0xAA00FFFF), blurRadius: 10),
      ];

  /// Neon Glow Shadow for Magenta
  static List<Shadow> get magentaGlow => const [
        Shadow(color: Color(0xFFFF04AD), blurRadius: 4),
        Shadow(color: Color(0xAAFF04AD), blurRadius: 12),
      ];

  /// Neon Glow Shadow for Yellow
  static List<Shadow> get yellowGlow => const [
        Shadow(color: Color(0xFFFFCC00), blurRadius: 4),
        Shadow(color: Color(0x88FFCC00), blurRadius: 8),
      ];
}
