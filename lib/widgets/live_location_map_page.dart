import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mbx;
import 'package:url_launcher/url_launcher.dart';
import '../theme/arcade_style.dart';

class LiveLocationMapPage extends StatefulWidget {
  const LiveLocationMapPage({
    super.key,
    required this.title,
    required this.targetLat,
    required this.targetLng,
    this.subtitle,
  });

  final String title;
  final double targetLat;
  final double targetLng;
  final String? subtitle;

  @override
  State<LiveLocationMapPage> createState() => _LiveLocationMapPageState();
}

class _LiveLocationMapPageState extends State<LiveLocationMapPage> {
  mbx.MapboxMap? _mapboxMap;
  mbx.CircleAnnotationManager? _circleManager;
  mbx.PolylineAnnotationManager? _polylineManager;

  Position? _myPos;
  double? _distanceMeters;
  int? _walkMinutes;
  List<mbx.Position> _routeCoords = [];
  bool _loadingRoute = true;

  @override
  void initState() {
    super.initState();
    _loadLocationAndRoute();
  }

  Future<void> _loadLocationAndRoute() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        _myPos = pos;
        _distanceMeters = Geolocator.distanceBetween(
          pos.latitude,
          pos.longitude,
          widget.targetLat,
          widget.targetLng,
        );
        _walkMinutes = math.max(1, (_distanceMeters! / 80).round());

        // Fetch walking directions polyline via OSRM
        try {
          final uri = Uri.parse(
            'https://router.project-osrm.org/route/v1/foot/'
            '${pos.longitude},${pos.latitude};'
            '${widget.targetLng},${widget.targetLat}'
            '?overview=full&geometries=geojson',
          );
          final resp = await http.get(uri).timeout(const Duration(seconds: 6));
          if (resp.statusCode == 200) {
            final data = jsonDecode(resp.body) as Map<String, dynamic>;
            final routes = data['routes'] as List<dynamic>?;
            if (routes != null && routes.isNotEmpty) {
              final r0 = routes.first as Map<String, dynamic>;
              final dist = (r0['distance'] as num?)?.toDouble();
              final dur = (r0['duration'] as num?)?.toDouble();
              if (dist != null) _distanceMeters = dist;
              if (dur != null) _walkMinutes = math.max(1, (dur / 60).round());
              final geom = r0['geometry'] as Map<String, dynamic>?;
              final coords = geom?['coordinates'] as List<dynamic>?;
              if (coords != null && coords.isNotEmpty) {
                _routeCoords = coords
                    .map((c) => mbx.Position(
                          (c[0] as num).toDouble(),
                          (c[1] as num).toDouble(),
                        ))
                    .toList();
              }
            }
          }
        } catch (_) {}

        if (_routeCoords.isEmpty) {
          _routeCoords = [
            mbx.Position(pos.longitude, pos.latitude),
            mbx.Position(widget.targetLng, widget.targetLat),
          ];
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _loadingRoute = false);
      _renderAnnotations();
    }
  }

  Future<void> _onMapCreated(mbx.MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;
    await mapboxMap.setCamera(
      mbx.CameraOptions(
        center: mbx.Point(
          coordinates: mbx.Position(widget.targetLng, widget.targetLat),
        ),
        zoom: 15.2,
      ),
    );
    _polylineManager =
        await mapboxMap.annotations.createPolylineAnnotationManager();
    _circleManager =
        await mapboxMap.annotations.createCircleAnnotationManager();
    await _renderAnnotations();
  }

  Future<void> _renderAnnotations() async {
    if (_circleManager == null || _polylineManager == null) return;
    await _circleManager!.deleteAll();
    await _polylineManager!.deleteAll();

    if (_routeCoords.length >= 2) {
      await _polylineManager!.create(
        mbx.PolylineAnnotationOptions(
          geometry: mbx.LineString(coordinates: _routeCoords),
          lineColor: const Color(0xFF00E5FF).toARGB32(),
          lineWidth: 5.0,
          lineOpacity: 0.92,
        ),
      );
    }

    // Target (friend) pin
    await _circleManager!.create(
      mbx.CircleAnnotationOptions(
        geometry: mbx.Point(
          coordinates: mbx.Position(widget.targetLng, widget.targetLat),
        ),
        circleRadius: 11.0,
        circleColor: const Color(0xFFFF2E93).toARGB32(),
        circleStrokeColor: Colors.white.toARGB32(),
        circleStrokeWidth: 3.0,
      ),
    );

    // My location pin
    if (_myPos != null) {
      await _circleManager!.create(
        mbx.CircleAnnotationOptions(
          geometry: mbx.Point(
            coordinates: mbx.Position(_myPos!.longitude, _myPos!.latitude),
          ),
          circleRadius: 9.0,
          circleColor: const Color(0xFF22C55E).toARGB32(),
          circleStrokeColor: Colors.white.toARGB32(),
          circleStrokeWidth: 2.5,
        ),
      );

      final midLat = (_myPos!.latitude + widget.targetLat) / 2;
      final midLng = (_myPos!.longitude + widget.targetLng) / 2;
      final dist = _distanceMeters ?? 500;
      final zoom = dist < 300
          ? 16.0
          : dist < 1000
              ? 14.5
              : dist < 4000
                  ? 12.8
                  : 11.0;
      await _mapboxMap?.flyTo(
        mbx.CameraOptions(
          center: mbx.Point(coordinates: mbx.Position(midLng, midLat)),
          zoom: zoom,
        ),
        mbx.MapAnimationOptions(duration: 700),
      );
    }
  }

  Future<void> _openAppleMaps() async {
    final url = Uri.parse(
      'https://maps.apple.com/?daddr=${widget.targetLat},${widget.targetLng}&dirflg=w',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openGoogleMaps() async {
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${widget.targetLat},${widget.targetLng}&travelmode=walking',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  String _formatDistance() {
    if (_distanceMeters == null) return 'Locating your position...';
    final d = _distanceMeters!;
    final distStr =
        d >= 1000 ? '${(d / 1000).toStringAsFixed(2)} km' : '${d.round()} m';
    return '$distStr • ~${_walkMinutes ?? 1} min walk';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
              Text(
                widget.subtitle!,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF22C55E)),
              ),
          ],
        ),
      ),
      body: Stack(
        children: [
          if (!kIsWeb)
            mbx.MapWidget(
              styleUri: isDark
                  ? mbx.MapboxStyles.DARK
                  : mbx.MapboxStyles.MAPBOX_STREETS,
              onMapCreated: _onMapCreated,
            )
          else
            Center(
              child: Text(
                '${widget.targetLat.toStringAsFixed(5)}, ${widget.targetLng.toStringAsFixed(5)}',
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF141226).withValues(alpha: 0.94)
                    : Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: ArcadeStyle.cyan.withValues(alpha: 0.5),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 14,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.directions_walk_rounded,
                        color: Color(0xFF00E5FF),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _loadingRoute
                              ? 'Calculating walking directions...'
                              : _formatDistance(),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openAppleMaps,
                          icon: const Icon(Icons.map_rounded, size: 18),
                          label: const Text('Apple Maps'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF7C3AED),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _openGoogleMaps,
                          icon: const Icon(Icons.navigation_rounded, size: 18),
                          label: const Text('Google Maps'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
