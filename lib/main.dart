import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'screens/main_shell.dart';
import 'screens/web_admin_dashboard.dart';
import 'services/app_state.dart';
import 'theme/figma_assets.dart';

const String kMapboxAccessToken =
    'pk.eyJ1IjoibWFydWZhdGZvbnR5cyIsImEiOiJjbXdiOWwybmMwZGw0MnhzZngxN2QxdHN2In0.neL9Qhxoz56PBPy1UQa1Yg';

Future<void> _loadDynamicFonts() async {
  try {
    final fontLoader = FontLoader('PressStart2P');
    final fontBytes = base64Decode(FigmaAssets.pressStart2PBase64);
    fontLoader.addFont(Future.value(ByteData.view(fontBytes.buffer)));
    await fontLoader.load();
  } catch (e) {
    debugPrint('Dynamic font loader warning: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MapboxOptions.setAccessToken(kMapboxAccessToken);
  await _loadDynamicFonts();
  runApp(FestivalBuddyApp());
}

class FestivalBuddyApp extends StatefulWidget {
  FestivalBuddyApp({super.key, AppState? appState})
      : appState = appState ?? AppState();

  final AppState appState;

  @override
  State<FestivalBuddyApp> createState() => _FestivalBuddyAppState();
}

class _FestivalBuddyAppState extends State<FestivalBuddyApp> {
  @override
  void initState() {
    super.initState();
    _loadDynamicFonts();
  }
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final isDark = widget.appState.isHighContrastNightMode;

        final colorScheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C3AED),
          primary: isDark ? const Color(0xFFA855F7) : const Color(0xFF6D28D9),
          secondary: const Color(0xFFFF2E93),
          tertiary: isDark ? const Color(0xFF00E5FF) : const Color(0xFF0D9488),
          brightness: isDark ? Brightness.dark : Brightness.light,
        );

        return MaterialApp(
          title: 'Festival Buddy',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: colorScheme,
            fontFamily: 'PressStart2P',
            fontFamilyFallback: const ['Courier', 'monospace', 'Courier New'],
            textTheme: Typography.material2021().white.apply(
              fontFamily: 'PressStart2P',
              bodyColor: Colors.white,
              displayColor: Colors.white,
            ),
            scaffoldBackgroundColor: const Color(0xFF080713),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF080713),
              foregroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
            ),
            cardTheme: CardThemeData(
              elevation: 0,
              color: const Color(0xFF131124),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(
                  color: Color(0xFFCB30E0),
                  width: 1.5,
                ),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: const Color(0xFF080713),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(
                  color: Color(0xFF00FFFF),
                  width: 1.8,
                ),
              ),
            ),
          ),
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(widget.appState.textScale),
              ),
              child: child!,
            );
          },
          home: kIsWeb
              ? WebAdminDashboardScreen(appState: widget.appState)
              : MainShellScreen(appState: widget.appState),
        );
      },
    );
  }
}
