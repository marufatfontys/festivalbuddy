import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/api_service.dart';
import '../theme/arcade_style.dart';

enum NetworkQuality { online, weak, offline }

/// Monitors live connectivity to FestivalBuddy's backend (`/api/health`) and
/// displays a compact, tappable indicator pill in the top AppBar whenever the
/// connection is offline or weak/slow.
class NetworkStatusIndicator extends StatefulWidget {
  const NetworkStatusIndicator({
    super.key,
    this.onBackOnline,
  });

  final VoidCallback? onBackOnline;

  @override
  State<NetworkStatusIndicator> createState() => _NetworkStatusIndicatorState();
}

class _NetworkStatusIndicatorState extends State<NetworkStatusIndicator>
    with WidgetsBindingObserver {
  NetworkQuality _quality = NetworkQuality.online;
  int? _lastLatencyMs;
  bool _checking = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkConnectivity();
    _timer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _checkConnectivity(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkConnectivity();
    }
  }

  Future<void> _checkConnectivity() async {
    if (_checking) return;
    _checking = true;
    final sw = Stopwatch()..start();
    NetworkQuality nextQuality = NetworkQuality.offline;
    int? latency;

    try {
      final uri = Uri.parse('${ApiService.baseUrl}/api/health');
      final res = await http.get(uri).timeout(const Duration(seconds: 5));
      sw.stop();
      latency = sw.elapsedMilliseconds;
      if (res.statusCode >= 200 && res.statusCode < 500) {
        nextQuality = latency >= 1500
            ? NetworkQuality.weak
            : NetworkQuality.online;
      } else {
        nextQuality = NetworkQuality.weak;
      }
    } catch (_) {
      sw.stop();
      nextQuality = NetworkQuality.offline;
      latency = null;
    } finally {
      _checking = false;
    }

    if (!mounted) return;
    final wasOffline = _quality == NetworkQuality.offline;
    if (_quality != nextQuality || _lastLatencyMs != latency) {
      setState(() {
        _quality = nextQuality;
        _lastLatencyMs = latency;
      });
    }
    if (wasOffline && nextQuality == NetworkQuality.online) {
      widget.onBackOnline?.call();
    }
  }

  void _showStatusDialog() {
    final isOffline = _quality == NetworkQuality.offline;
    final accent = isOffline ? const Color(0xFFFF3B6B) : const Color(0xFFF59E0B);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF131124) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: accent.withValues(alpha: 0.7), width: 1.5),
        ),
        title: Row(
          children: [
            Icon(
              isOffline
                  ? Icons.wifi_off_rounded
                  : Icons.signal_cellular_alt_1_bar_rounded,
              color: accent,
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isOffline ? 'No Internet Connection' : 'Low Signal Detected',
                style: ArcadeStyle.pixel(
                  fontSize: 12.5,
                  color: isDark ? Colors.white : ArcadeStyle.daylightText,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isOffline
                  ? 'You are currently offline. Some live features will pause until signal returns.'
                  : 'Your connection is slow (${_lastLatencyMs ?? 1500} ms). Live updates and maps may load slowly.',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white70 : Colors.black87,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            _statusRow(
              Icons.check_circle_rounded,
              const Color(0xFF10B981),
              'Works offline: Saved Digital QR Tickets, Favorites, Profile & saved AI Chat history.',
              isDark,
            ),
            const SizedBox(height: 8),
            _statusRow(
              Icons.info_rounded,
              accent,
              'Needs connection: Friend/Group Chat, Live Location, Weather & AI Buddy replies, New Tickets.',
              isDark,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              await _checkConnectivity();
            },
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(IconData icon, Color color, String text, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white70 : Colors.black87,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: anim, child: child),
      ),
      child: _quality == NetworkQuality.online
          ? const SizedBox.shrink(key: ValueKey('net_online'))
          : Padding(
              key: ValueKey('net_${_quality.name}'),
              padding: const EdgeInsets.only(right: 4),
              child: Tooltip(
                message: _quality == NetworkQuality.offline
                    ? 'Offline — tap for details'
                    : 'Low signal — tap for details',
                child: InkWell(
                  onTap: _showStatusDialog,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (_quality == NetworkQuality.offline
                              ? const Color(0xFFFF3B6B)
                              : const Color(0xFFF59E0B))
                          .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _quality == NetworkQuality.offline
                            ? const Color(0xFFFF3B6B)
                            : const Color(0xFFF59E0B),
                        width: 1.3,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _quality == NetworkQuality.offline
                              ? Icons.wifi_off_rounded
                              : Icons.signal_cellular_alt_1_bar_rounded,
                          size: 14,
                          color: _quality == NetworkQuality.offline
                              ? const Color(0xFFFF3B6B)
                              : const Color(0xFFF59E0B),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _quality == NetworkQuality.offline ? 'OFFLINE' : 'LOW',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                            color: _quality == NetworkQuality.offline
                                ? const Color(0xFFFF3B6B)
                                : const Color(0xFFF59E0B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
