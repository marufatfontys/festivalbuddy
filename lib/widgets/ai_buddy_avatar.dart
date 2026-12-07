import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/arcade_style.dart';

/// Transparent pixel-art Buddy sprite that walks Mario-style left and right
/// along the ground, emits rising musical notes (♪ ♪ ♪) while walking, and
/// stops 3 times each way (corner, middle, corner) to wave with a retro
/// pixel speech bubble beside it. Tapping opens AI chat.
class AnimatedAiBuddy extends StatefulWidget {
  const AnimatedAiBuddy({
    super.key,
    this.onTap,
    this.size = 44,
    this.userRole = 'guest',
    this.userName,
  });

  final VoidCallback? onTap;
  final double size;

  /// 'visitor', 'organizer' or 'guest' — used to personalize Gemini bubbles.
  final String userRole;
  final String? userName;

  @override
  State<AnimatedAiBuddy> createState() => _AnimatedAiBuddyState();
}

/// One patrol segment: either walking between two positions or waving at a stop.
class _PatrolSegment {
  const _PatrolSegment.walk(this.length, this.from, this.to)
      : bubbleSide = 0,
        isStop = false;
  const _PatrolSegment.stop(this.length, this.from, this.bubbleSide)
      : to = from,
        isStop = true;

  final double length;
  final double from;
  final double to;
  final bool isStop;

  /// +1 = bubble on Buddy's right, -1 = on Buddy's left.
  final int bubbleSide;
}

class _AnimatedAiBuddyState extends State<AnimatedAiBuddy>
    with TickerProviderStateMixin {
  late final AnimationController _patrolController;
  late final AnimationController _stepController;
  late final AnimationController _notesController;
  bool _isPressed = false;

  // Walk → stop (middle, bubble right) → walk → stop (right corner, bubble
  // left) → walk → stop (middle, bubble left) → walk → stop (left corner,
  // bubble right). Lengths sum to 1.0.
  static const _walk = 0.16;
  static const _stop = 0.09;
  static const List<_PatrolSegment> _segments = [
    _PatrolSegment.walk(_walk, 0.0, 0.5),
    _PatrolSegment.stop(_stop, 0.5, 1),
    _PatrolSegment.walk(_walk, 0.5, 1.0),
    _PatrolSegment.stop(_stop, 1.0, -1),
    _PatrolSegment.walk(_walk, 1.0, 0.5),
    _PatrolSegment.stop(_stop, 0.5, -1),
    _PatrolSegment.walk(_walk, 0.5, 0.0),
    _PatrolSegment.stop(_stop, 0.0, 1),
  ];

  // ── Speech bubble messages ────────────────────────────────────────────────
  static const List<String> _staticMessages = [
    'Hey! Need help? 👋',
    "Lost? I've got the map 🗺️",
    'Your tickets live here 🎟️',
    "Who's on next? Ask me!",
    "Rain or shine? I'll check ☀️",
    'Tap me for festival tips ✨',
  ];

  final math.Random _rng = math.Random();
  final List<String> _queue = List.of(_staticMessages);
  final List<String> _seen = [];
  int _shownCount = 0;
  bool _fetching = false;
  int _activeStop = -1;
  String _currentMessage = _staticMessages.first;

  @override
  void initState() {
    super.initState();
    // 30s full cycle with 4 stops (each ~2.7s of waving + bubble).
    _patrolController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();

    // Crisp Mario-style leg stride cadence
    _stepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..repeat();

    // Continuous rising ♪ ♪ ♪ notes cycle (like Zzz)
    _notesController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _patrolController.dispose();
    _stepController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Called once each time Buddy arrives at a stop: picks the next unique line.
  void _advanceMessage() {
    if (_queue.isEmpty) {
      // Out of lines and Gemini hasn't delivered: reshuffle the static ones,
      // avoiding an immediate repeat of the last line.
      final pool = List.of(_staticMessages)..shuffle(_rng);
      if (pool.first == _currentMessage) pool.add(pool.removeAt(0));
      _queue.addAll(pool);
    }
    _currentMessage = _queue.removeAt(0);
    _seen.add(_currentMessage);
    _shownCount++;

    // Once the user is about to have seen all 6 static lines, prefetch a
    // fresh personalized batch from Gemini so the next ones are unique.
    if (_shownCount >= _staticMessages.length - 2 && _queue.length <= 2) {
      _fetchGeminiBubbles();
    }
  }

  Future<void> _fetchGeminiBubbles() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final lines = await ApiService.fetchBuddyBubbles(
        userRole: widget.userRole,
        userName: widget.userName,
        count: 6,
        avoid: _seen,
      );
      final fresh = lines
          .where((l) => l.length <= 40 && !_seen.contains(l) && !_queue.contains(l))
          .toList();
      if (fresh.isNotEmpty && mounted) _queue.addAll(fresh);
    } finally {
      _fetching = false;
    }
  }

  /// Computes horizontal position (0..1), pose, wave progress, and bubble info.
  ({
    double pos,
    _BuddyPose pose,
    double wave,
    double blink,
    int segment,
    int bubbleSide,
  }) _evaluatePatrol(double t) {
    var start = 0.0;
    for (var i = 0; i < _segments.length; i++) {
      final seg = _segments[i];
      final end = start + seg.length;
      if (t < end || i == _segments.length - 1) {
        final local = ((t - start) / seg.length).clamp(0.0, 1.0);
        if (!seg.isStop) {
          final pos = seg.from + (seg.to - seg.from) * local;
          return (
            pos: pos,
            pose: seg.to > seg.from ? _BuddyPose.walkRight : _BuddyPose.walkLeft,
            wave: 0.0,
            blink: 0.0,
            segment: i,
            bubbleSide: 0,
          );
        }
        final blink = (local > 0.25 && local < 0.45)
            ? math.sin(((local - 0.25) / 0.20) * math.pi)
            : 0.0;
        return (
          pos: seg.from,
          pose: _BuddyPose.frontWave,
          wave: local,
          blink: blink,
          segment: i,
          bubbleSide: seg.bubbleSide,
        );
      }
      start = end;
    }
    return (
      pos: 0.0,
      pose: _BuddyPose.frontWave,
      wave: 0.0,
      blink: 0.0,
      segment: 0,
      bubbleSide: 0,
    );
  }

  /// Smooth 60/120fps spring pop-in and clean fade/scale-out while keeping
  /// the crisp retro pixel-art bubble look.
  ({double scale, double opacity}) _bubbleAnim(double local) {
    const enterEnd = 0.14;
    const exitStart = 0.86;
    if (local < enterEnd) {
      final t = (local / enterEnd).clamp(0.0, 1.0);
      return (
        scale: Curves.easeOutBack.transform(t),
        opacity: Curves.easeOut.transform(t).clamp(0.0, 1.0),
      );
    }
    if (local > exitStart) {
      final t = ((local - exitStart) / (1.0 - exitStart)).clamp(0.0, 1.0);
      final ease = Curves.easeInCubic.transform(t);
      return (
        scale: 1.0 - 0.18 * ease,
        opacity: (1.0 - ease).clamp(0.0, 1.0),
      );
    }
    return (scale: 1.0, opacity: 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatarWidth = widget.size * (20 / 17);
    const edgePadding = 14.0;
    const noteHeadroom = 14.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final travelWidth =
            (totalWidth - avatarWidth - edgePadding * 2).clamp(0.0, double.infinity);

        return SizedBox(
          width: totalWidth,
          height: widget.size + noteHeadroom,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _patrolController,
              _stepController,
              _notesController,
            ]),
            builder: (context, _) {
              final state = _evaluatePatrol(_patrolController.value);
              final leftOffset = edgePadding + travelWidth * state.pos;
              final stepPhase = _stepController.value;
              final notesT = _notesController.value;
              final isWalking = state.pose != _BuddyPose.frontWave;

              // Arriving at a new stop → next unique message.
              if (state.bubbleSide != 0 && state.segment != _activeStop) {
                _activeStop = state.segment;
                _advanceMessage();
              } else if (state.bubbleSide == 0) {
                _activeStop = -1;
              }

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (state.bubbleSide != 0)
                    _buildBubble(
                      side: state.bubbleSide,
                      leftOffset: leftOffset,
                      avatarWidth: avatarWidth,
                      totalWidth: totalWidth,
                      local: state.wave,
                      isDark: isDark,
                    ),

                  // Rising ♪ ♪ ♪ music notes while walking (like Zzz snoring)
                  if (isWalking)
                    ..._buildMusicNotes(
                      leftOffset: leftOffset,
                      avatarWidth: avatarWidth,
                      notesT: notesT,
                      facingRight: state.pose == _BuddyPose.walkRight,
                      isDark: isDark,
                    ),

                  // Grounded Buddy sprite (anchored at bottom: 0 — never floating)
                  Positioned(
                    left: leftOffset,
                    bottom: 0,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _isPressed = true),
                      onTapCancel: () => setState(() => _isPressed = false),
                      onTapUp: (_) => setState(() => _isPressed = false),
                      onTap: widget.onTap,
                      child: AnimatedScale(
                        scale: _isPressed ? 0.90 : 1.0,
                        duration: const Duration(milliseconds: 110),
                        curve: Curves.easeOutBack,
                        child: SizedBox(
                          width: avatarWidth,
                          height: widget.size,
                          child: CustomPaint(
                            painter: _MarioBuddyPainter(
                              pose: state.pose,
                              stepPhase: stepPhase,
                              wave: state.wave,
                              blink: state.blink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildBubble({
    required int side,
    required double leftOffset,
    required double avatarWidth,
    required double totalWidth,
    required double local,
    required bool isDark,
  }) {
    final anim = _bubbleAnim(local);
    if (anim.scale <= 0 || anim.opacity <= 0) return const SizedBox.shrink();

    const gap = 2.0;
    const px = 2.0; // retro pixel unit
    final onRight = side > 0;
    final maxWidth = (onRight
            ? totalWidth - (leftOffset + avatarWidth + gap) - 6
            : leftOffset - gap - 6)
        .clamp(60.0, 190.0);

    final fill = isDark ? const Color(0xFF1B1230) : Colors.white;
    final border = isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightText;
    final shadow = isDark
        ? ArcadeStyle.magentaHot.withValues(alpha: 0.85)
        : ArcadeStyle.daylightCyan.withValues(alpha: 0.85);
    final textColor = isDark ? Colors.white : ArcadeStyle.daylightText;

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: CustomPaint(
        painter: _PixelBubblePainter(
          fill: fill,
          border: border,
          shadow: shadow,
          tailOnLeft: onRight, // tail points back toward Buddy
          px: px,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            (onRight ? _PixelBubblePainter.tailWidth(px) : 0) + 9,
            7,
            (onRight ? 0 : _PixelBubblePainter.tailWidth(px)) + 9 + px,
            7 + px,
          ),
          child: Text(
            _currentMessage,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor,
              fontSize: 10,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );

    return Positioned(
      left: onRight ? leftOffset + avatarWidth + gap : null,
      right: onRight ? null : totalWidth - leftOffset + gap,
      bottom: widget.size * 0.30,
      child: IgnorePointer(
        child: Opacity(
          opacity: anim.opacity,
          child: Transform.scale(
            scale: anim.scale,
            alignment: onRight ? Alignment.bottomLeft : Alignment.bottomRight,
            child: bubble,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMusicNotes({
    required double leftOffset,
    required double avatarWidth,
    required double notesT,
    required bool facingRight,
    required bool isDark,
  }) {
    const symbols = ['♪', '♫', '♪'];
    final colors = isDark
        ? [ArcadeStyle.cyan, ArcadeStyle.magentaHot, ArcadeStyle.yellow]
        : [
            ArcadeStyle.daylightCyan,
            ArcadeStyle.daylightMagenta,
            ArcadeStyle.daylightYellow,
          ];

    return List.generate(3, (i) {
      final p = (notesT + i / 3.0) % 1.0;
      // Trail behind the headphones as Buddy walks
      final trailDir = facingRight ? -1.0 : 1.0;
      final baseX = leftOffset + (facingRight ? 6.0 : avatarWidth - 16.0);
      final x = baseX + trailDir * (p * 18.0) + math.sin(p * math.pi * 2) * 3.0;
      final bottom = widget.size * 0.68 + p * 22.0;
      final opacity = (p < 0.2 ? p / 0.2 : (1.0 - p) / 0.8).clamp(0.0, 1.0);

      return Positioned(
        left: x,
        bottom: bottom,
        child: IgnorePointer(
          child: Opacity(
            opacity: opacity,
            child: Text(
              symbols[i],
              style: TextStyle(
                fontSize: 12 + (i % 2) * 2,
                fontWeight: FontWeight.w800,
                color: colors[i],
                height: 1.0,
              ),
            ),
          ),
        ),
      );
    });
  }
}

enum _BuddyPose { walkRight, walkLeft, frontWave }

class _MarioBuddyPainter extends CustomPainter {
  _MarioBuddyPainter({
    required this.pose,
    required this.stepPhase,
    required this.wave,
    required this.blink,
  });

  final _BuddyPose pose;
  final double stepPhase;
  final double wave;
  final double blink;

  static const int _cols = 20;
  static const int _rows = 17;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / _cols;
    final ch = size.height / _rows;

    // Flip horizontally when walking left
    if (pose == _BuddyPose.walkLeft) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    void px(int x, int y, Color color, {int w = 1, int h = 1}) {
      final paint = Paint()
        ..color = color
        ..isAntiAlias = false;
      canvas.drawRect(
        Rect.fromLTWH(
          x * cw,
          y * ch,
          w * cw + 0.3,
          h * ch + 0.3,
        ),
        paint,
      );
    }

    const outline = Color(0xFF0F0A14);
    const cyan = Color(0xFF00F0FF);
    const pink = Color(0xFFFF0088);
    const yellow = Color(0xFFFFE600);

    if (pose == _BuddyPose.frontWave) {
      // === FRONT-FACING WAVE & BLINK POSE ===
      // Antennas
      px(4, 0, outline, w: 3, h: 3);
      px(5, 1, cyan);
      px(5, 3, outline);

      px(13, 0, outline, w: 3, h: 3);
      px(14, 1, cyan);
      px(14, 3, outline);

      // Headphone band
      px(6, 3, outline, w: 8, h: 2);
      px(4, 4, outline, w: 2, h: 2);
      px(14, 4, outline, w: 2, h: 2);
      px(3, 5, outline, w: 2, h: 3);
      px(15, 5, outline, w: 2, h: 3);

      // Body outline
      px(6, 5, outline, w: 3, h: 2);
      px(11, 5, outline, w: 3, h: 2);
      px(8, 6, outline, w: 4, h: 2);
      px(5, 7, outline, w: 10, h: 7);
      px(3, 8, outline, w: 14, h: 6);
      // Planted feet outline (grounded on row 15-16)
      px(3, 14, outline, w: 3, h: 2);
      px(6, 14, outline, w: 3, h: 3);
      px(11, 14, outline, w: 3, h: 3);
      px(14, 14, outline, w: 3, h: 2);

      // Cyan body fill
      px(7, 6, cyan, w: 1, h: 2);
      px(12, 6, cyan, w: 1, h: 2);
      px(6, 7, cyan, w: 8, h: 7);
      px(4, 9, cyan, w: 12, h: 5);
      px(4, 14, cyan, w: 2, h: 1);
      px(7, 14, cyan, w: 2, h: 2);
      px(11, 14, cyan, w: 2, h: 2);
      px(14, 14, cyan, w: 2, h: 1);

      // Earcups
      px(1, 7, outline, w: 3, h: 7);
      px(0, 8, outline, w: 2, h: 5);
      px(1, 9, pink, w: 1, h: 3);
      px(2, 8, yellow, w: 1, h: 5);

      px(16, 7, outline, w: 3, h: 7);
      px(18, 8, outline, w: 2, h: 5);
      px(18, 9, pink, w: 1, h: 3);
      px(17, 8, yellow, w: 1, h: 5);

      // Waving pixel arm on the right side
      final waveUp = math.sin(wave * math.pi * 6) > 0;
      final wy = waveUp ? 6 : 8;
      px(17, wy, outline, w: 3, h: 3);
      px(18, wy + 1, cyan, w: 1, h: 1);

      // Blinking front eyes
      if (blink < 0.55) {
        px(7, 9, outline, w: 1, h: 2);
        px(12, 9, outline, w: 1, h: 2);
      } else {
        px(7, 10, outline, w: 1, h: 1);
        px(12, 10, outline, w: 1, h: 1);
      }

      // Pink cheeks & smile
      px(5, 11, pink, w: 2, h: 1);
      px(13, 11, pink, w: 2, h: 1);
      px(8, 11, outline);
      px(9, 12, outline, w: 2, h: 1);
      px(11, 11, outline);
    } else {
      // === MARIO-STYLE SIDEWAYS WALKING POSE (facing right; flipped for left) ===
      // 3-step stride frame: 0 = stride open, 1 = passing, 2 = stride opposite
      final frame = (stepPhase * 4).floor() % 4;
      final bodyBob = (frame == 1 || frame == 3) ? 1 : 0; // grounded 1px walk step

      // Antennas (leaning slightly forward)
      px(7, 0 + bodyBob, outline, w: 3, h: 3);
      px(8, 1 + bodyBob, cyan);
      px(8, 3 + bodyBob, outline);

      px(12, 0 + bodyBob, outline, w: 3, h: 3);
      px(13, 1 + bodyBob, cyan);
      px(13, 3 + bodyBob, outline);

      // Headphone top band
      px(7, 3 + bodyBob, outline, w: 7, h: 2);
      px(6, 4 + bodyBob, outline, w: 2, h: 3);

      // Cyan head & torso outline
      px(6, 5 + bodyBob, outline, w: 8, h: 9);
      px(5, 7 + bodyBob, outline, w: 10, h: 7);

      // Cyan head & torso fill
      px(7, 6 + bodyBob, cyan, w: 6, h: 8);
      px(6, 8 + bodyBob, cyan, w: 8, h: 6);
      // Forward ear-horn
      px(11, 5 + bodyBob, outline, w: 2, h: 2);
      px(11, 6 + bodyBob, cyan, w: 1, h: 1);

      // Side-profile eye looking forward (right)
      px(12, 9 + bodyBob, outline, w: 1, h: 2);
      // Side pink cheek & cute smile
      px(10, 11 + bodyBob, pink, w: 2, h: 1);
      px(13, 11 + bodyBob, outline, w: 1, h: 1);
      px(12, 12 + bodyBob, outline, w: 1, h: 1);

      // Side headphone earcup (centered on side of head)
      px(6, 7 + bodyBob, outline, w: 4, h: 6);
      px(7, 8 + bodyBob, pink, w: 1, h: 4);
      px(8, 8 + bodyBob, yellow, w: 1, h: 4);

      // Grounded Mario-style walking legs (row 14..16, planted on bottom)
      if (frame == 0) {
        // Back leg trailing left, front leg stepping right
        px(5, 14, outline, w: 3, h: 3);
        px(6, 14, cyan, w: 1, h: 2);
        px(11, 14, outline, w: 4, h: 3);
        px(12, 14, cyan, w: 2, h: 2);
      } else if (frame == 1 || frame == 3) {
        // Passing stride: one planted, one lifted slightly
        px(8, 14, outline, w: 4, h: 3);
        px(9, 14, cyan, w: 2, h: 2);
        px(6, 13, outline, w: 3, h: 2);
        px(7, 13, cyan, w: 1, h: 1);
      } else {
        // Opposite stride
        px(6, 14, outline, w: 4, h: 3);
        px(7, 14, cyan, w: 2, h: 2);
        px(11, 14, outline, w: 3, h: 3);
        px(12, 14, cyan, w: 1, h: 2);
      }
    }

    if (pose == _BuddyPose.walkLeft) {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _MarioBuddyPainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.stepPhase != stepPhase ||
        oldDelegate.wave != wave ||
        oldDelegate.blink != blink;
  }
}

/// Floating AI Buddy welcome greeting shown right after an admin logs in.
/// Buddy waves in its front-facing pixel pose beside a crisp enterprise bubble,
/// greets "Welcome `<userName>`!", and smoothly disappears after a short pause.
class AiBuddyWelcomeGreeting extends StatefulWidget {
  const AiBuddyWelcomeGreeting({
    super.key,
    required this.userName,
    required this.isDark,
    this.onDismissed,
  });

  final String userName;
  final bool isDark;
  final VoidCallback? onDismissed;

  @override
  State<AiBuddyWelcomeGreeting> createState() => _AiBuddyWelcomeGreetingState();
}

class _AiBuddyWelcomeGreetingState extends State<AiBuddyWelcomeGreeting>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _waveController;
  late final AnimationController _notesController;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      reverseDuration: const Duration(milliseconds: 320),
    )..forward();

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _notesController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    Future.delayed(const Duration(milliseconds: 4200), _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted || _dismissing) return;
    _dismissing = true;
    await _entryController.reverse();
    if (mounted) {
      widget.onDismissed?.call();
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    _waveController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    final fade = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    final bgColor = widget.isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = widget.isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor =
        widget.isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const primaryAccent = Color(0xFF7C3AED);
    const secondaryAccent = Color(0xFFFF2E93);
    const spriteSize = 54.0;
    final spriteWidth = spriteSize * (20 / 17);

    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(curve),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(curve),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _dismiss,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: primaryAccent.withValues(alpha: 0.45),
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryAccent.withValues(
                        alpha: widget.isDark ? 0.28 : 0.16,
                      ),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: secondaryAccent.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(-4, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation:
                          Listenable.merge([_waveController, _notesController]),
                      builder: (context, _) {
                        final t = _waveController.value;
                        final notesT = _notesController.value;
                        final blink = (t > 0.25 && t < 0.45)
                            ? math.sin(((t - 0.25) / 0.20) * math.pi)
                            : 0.0;
                        return SizedBox(
                          width: spriteWidth + 16,
                          height: spriteSize + 14,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                left: 8,
                                bottom: 0,
                                child: SizedBox(
                                  width: spriteWidth,
                                  height: spriteSize,
                                  child: CustomPaint(
                                    painter: _MarioBuddyPainter(
                                      pose: _BuddyPose.frontWave,
                                      stepPhase: 0.0,
                                      wave: t,
                                      blink: blink,
                                    ),
                                  ),
                                ),
                              ),
                              ...List.generate(3, (i) {
                                final p = (notesT + i / 3.0) % 1.0;
                                final opacity =
                                    (p < 0.2 ? p / 0.2 : (1.0 - p) / 0.8)
                                        .clamp(0.0, 1.0);
                                final x = 4.0 +
                                    i * 18.0 +
                                    math.sin(p * math.pi * 2) * 3.0;
                                final bottom = spriteSize * 0.72 + p * 18.0;
                                const colors = [
                                  Color(0xFF00F0FF),
                                  Color(0xFFFF2E93),
                                  Color(0xFF7C3AED),
                                ];
                                const symbols = ['♪', '♫', '♪'];
                                return Positioned(
                                  left: x,
                                  bottom: bottom,
                                  child: Opacity(
                                    opacity: opacity,
                                    child: Text(
                                      symbols[i],
                                      style: TextStyle(
                                        fontSize: 12 + (i % 2) * 2,
                                        fontWeight: FontWeight.w800,
                                        color: colors[i],
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome ${widget.userName}!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Festival Buddy AI • Admin session active',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(Icons.close_rounded, size: 16, color: subColor),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


/// Retro 8-bit speech bubble: stepped (notched) corners, double outline,
/// hard pixel drop-shadow, and a diagonal stair-step tail pointing at Buddy.
class _PixelBubblePainter extends CustomPainter {
  _PixelBubblePainter({
    required this.fill,
    required this.border,
    required this.shadow,
    required this.tailOnLeft,
    required this.px,
  });

  final Color fill;
  final Color border;
  final Color shadow;
  final bool tailOnLeft;
  final double px;

  static double tailWidth(double px) => px * 4;

  Path _body(Rect r) {
    final p = px;
    return Path()
      ..addRect(Rect.fromLTRB(r.left + 2 * p, r.top, r.right - 2 * p, r.bottom))
      ..addRect(Rect.fromLTRB(r.left + p, r.top + p, r.right - p, r.bottom - p))
      ..addRect(Rect.fromLTRB(r.left, r.top + 2 * p, r.right, r.bottom - 2 * p));
  }

  /// Diagonal stair tail: each column steps outward and one pixel lower.
  Path _tail(Rect body, {double inset = 0}) {
    final p = px;
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final top = body.bottom - 7 * p + i * p + inset;
      final bottom = body.bottom - 3 * p + i * p - inset;
      if (bottom <= top) continue;
      final double x = tailOnLeft ? body.left - (i + 1) * p : body.right + i * p;
      path.addRect(Rect.fromLTRB(x, top, x + p, bottom));
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = px;
    final tw = tailWidth(p);
    final body = Rect.fromLTRB(
      tailOnLeft ? tw : 0,
      0,
      size.width - (tailOnLeft ? 0 : tw) - p,
      size.height - p,
    );
    final paint = Paint()..isAntiAlias = false;

    // Hard pixel drop shadow
    canvas.save();
    canvas.translate(p, p);
    paint.color = shadow;
    canvas.drawPath(_body(body), paint);
    canvas.drawPath(_tail(body), paint);
    canvas.restore();

    // Outer outline + tail outline
    paint.color = border;
    canvas.drawPath(_body(body), paint);
    canvas.drawPath(_tail(body), paint);

    // Fill (gap between outer and inner line), incl. tail interior
    paint.color = fill;
    canvas.drawPath(_body(body.deflate(p)), paint);
    canvas.drawPath(_tail(body, inset: p), paint);
    // Open the outline where the tail joins the body
    final joinX = tailOnLeft ? body.left : body.right - p;
    canvas.drawRect(
      Rect.fromLTRB(joinX, body.bottom - 6 * p, joinX + p, body.bottom - 4 * p),
      paint,
    );

    // Inner thin outline (classic double-border look)
    paint.color = border.withValues(alpha: 0.55);
    canvas.drawPath(_body(body.deflate(2 * p)), paint);
    paint.color = fill;
    canvas.drawPath(_body(body.deflate(2.5 * p)), paint);
  }

  @override
  bool shouldRepaint(covariant _PixelBubblePainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.shadow != shadow ||
      old.tailOnLeft != tailOnLeft ||
      old.px != px;
}
