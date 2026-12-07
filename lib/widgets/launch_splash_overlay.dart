import 'package:flutter/material.dart';
import '../theme/figma_assets.dart';
import 'festival_banner_image.dart';

/// Smooth Gmail-style cold-start splash overlay: matches the device's system
/// Light/Dark background, starts with the centered 108x108 Festival Buddy icon,
/// gently breathes/zooms in, then smoothly expands and cross-fades into the app.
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
      duration: const Duration(milliseconds: 620),
    );

    // Smooth continuous two-phase zoom without harsh velocity jumps:
    // 0..45%: gentle slow breath-in (1.0 -> 1.08)
    // 45..100%: smooth cubic zoom-in (1.08 -> 2.5)
    _iconScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.08)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.08, end: 2.5)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_controller);

    // Smooth early cross-fade during the second half so it dissolves seamlessly
    _overlayOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.48, 1.0, curve: Curves.easeInOut),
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
        width: 108,
        height: 108,
        child: buildFestivalBannerImage(
          FigmaAssets.buddyLogoDataUri,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
