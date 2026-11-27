import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'screens/main_shell.dart';
import 'screens/web_admin_dashboard.dart';
import 'services/app_state.dart';
import 'theme/arcade_style.dart';
import 'theme/figma_assets.dart';
import 'widgets/launch_splash_overlay.dart';

const String kMapboxAccessToken =
    'pk.eyJ1IjoibWFydWZhdGZvbnR5cyIsImEiOiJjbXdiOWwybmMwZGw0MnhzZngxN2QxdHN2In0.neL9Qhxoz56PBPy1UQa1Yg';

bool _fontsLoaded = false;

Future<void> _loadDynamicFonts() async {
  if (_fontsLoaded) return;
  try {
    final fontLoader = FontLoader('PressStart2P');
    final fontBytes = base64Decode(FigmaAssets.pressStart2PBase64);
    fontLoader.addFont(Future.value(ByteData.view(fontBytes.buffer)));
    await fontLoader.load();
    _fontsLoaded = true;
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
  bool _splashDone = false;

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
        ArcadeStyle.activeFontFamily = widget.appState.appFontFamily;
        final activeFont = ArcadeStyle.resolvedFontFamily;

        final darkTheme = ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          fontFamily: activeFont,
          fontFamilyFallback: ArcadeStyle.activeFontFallback,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF7C3AED),
            primary: const Color(0xFFA855F7),
            secondary: const Color(0xFFFF2E93),
            tertiary: const Color(0xFF00E5FF),
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: const Color(0xFF080713),
          textTheme: Typography.material2021().white.apply(
            fontFamily: activeFont,
            fontFamilyFallback: ArcadeStyle.activeFontFallback,
            fontSizeDelta: 4.0,
            bodyColor: Colors.white,
            displayColor: Colors.white,
          ),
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
        );

        final lightTheme = ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          fontFamily: activeFont,
          fontFamilyFallback: ArcadeStyle.activeFontFallback,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF6D28D9),
            primary: const Color(0xFF6D28D9),
            secondary: const Color(0xFFBE185D),
            tertiary: const Color(0xFFB45309),
            surface: Colors.white,
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: const Color(0xFFF4F6F9),
          textTheme: Typography.material2021().black.apply(
            fontFamily: activeFont,
            fontFamilyFallback: ArcadeStyle.activeFontFallback,
            fontSizeDelta: 4.0,
            bodyColor: const Color(0xFF0F172A),
            displayColor: const Color(0xFF0F172A),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFF4F6F9),
            foregroundColor: Color(0xFF0F172A),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
          ),
          cardTheme: CardThemeData(
            elevation: 1,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(
                color: Color(0xFFCBD5E1),
                width: 1.5,
              ),
            ),
          ),
          dialogTheme: DialogThemeData(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(
                color: Color(0xFF0284C7),
                width: 1.8,
              ),
            ),
          ),
        );

        return MaterialApp(
          title: 'Festival Buddy',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: TextScaler.linear(widget.appState.textScale),
              ),
              child: child!,
            );
          },
          home: Stack(
            children: [
              kIsWeb
                  ? WebAdminDashboardScreen(appState: widget.appState)
                  : MainShellScreen(appState: widget.appState),
              if (!_splashDone && !kIsWeb)
                LaunchSplashOverlay(
                  onFinished: () {
                    if (mounted) setState(() => _splashDone = true);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
