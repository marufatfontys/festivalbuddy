import 'package:flutter/material.dart';
import '../theme/figma_assets.dart';
import 'festival_banner_image.dart';

/// Gmail-style cold-start splash overlay: matches the device's system
/// Light/Dark background, starts with the centered 120x120 Festival Buddy icon
/// matching the native LaunchScreen, slowly zooms in, then zooms further and
/// fades out to reveal the app underneath.
class LaunchSplashOverlay extends StatefulWidget {
  const LaunchSplashOverlay({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<LaunchSplashOverlay> createState() => _LaunchSplashOverlayState();
}

class _LaunchSplashOverlayState extends State<LaunchSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _iconScale;
  late final Animation<double> _overlayOpacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );

    // Stage 1 (0..55%): gentle slow zoom 1.0 -> 1.18
    // Stage 2 (55..100%): fast zoom-in 1.18 -> 4.2 into the app
    _iconScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 4.2)
            .chain(CurveTween(curve: Curves.easeInExpo)),
        weight: 45,
      ),
    ]).animate(_controller);

    // Fade out during the final zoom-in burst
    _overlayOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.62, 1.0, curve: Curves.easeOut),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFinished();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final bgColor = platformDark ? Colors.black : Colors.white;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return IgnorePointer(
          child: Opacity(
            opacity: _overlayOpacity.value,
            child: Container(
              color: bgColor,
              alignment: Alignment.center,
              child: Transform.scale(
                scale: _iconScale.value,
                child: child,
              ),
            ),
          ),
        );
      },
      child: SizedBox(
        width: 120,
        height: 120,
        child: buildFestivalBannerImage(
          FigmaAssets.buddyLogoDataUri,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
