import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mbx;
import '../data/festival_mapbox_style_builder.dart';
import '../data/festival_site_blueprints.dart';
import '../main.dart' show kMapboxAccessToken;
import '../models/festival_models.dart';
import '../services/app_state.dart';

Future<({List<mbx.Position> coords, double distanceMeters, int walkMinutes})>
    _fetchWalkingRoute(
  double startLat,
  double startLng,
  double destLat,
  double destLng,
) async {
  double distanceMeters =
      Geolocator.distanceBetween(startLat, startLng, destLat, destLng);
  int walkMinutes = math.max(1, (distanceMeters / 80).round());
  List<mbx.Position> coords = [];

  // 1. Primary: Mapbox Directions Walking API
  try {
    final uri = Uri.parse(
      'https://api.mapbox.com/directions/v5/mapbox/walking/'
      '$startLng,$startLat;$destLng,$destLat'
      '?geometries=geojson&overview=full&access_token=$kMapboxAccessToken',
    );
    final resp = await http.get(uri).timeout(const Duration(seconds: 6));
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final routes = data['routes'] as List<dynamic>?;
      if (routes != null && routes.isNotEmpty) {
        final r0 = routes.first as Map<String, dynamic>;
        final dist = (r0['distance'] as num?)?.toDouble();
        final dur = (r0['duration'] as num?)?.toDouble();
        if (dist != null) distanceMeters = dist;
        if (dur != null) walkMinutes = math.max(1, (dur / 60).round());
        final rawCoords = (r0['geometry']?['coordinates'] as List<dynamic>?);
        if (rawCoords != null && rawCoords.isNotEmpty) {
          coords = rawCoords
              .map((c) => mbx.Position(
                    (c[0] as num).toDouble(),
                    (c[1] as num).toDouble(),
                  ))
              .toList();
        }
      }
    }
  } catch (_) {}

  // 2. Fallback: OSRM Foot Router
  if (coords.isEmpty) {
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/foot/'
        '$startLng,$startLat;$destLng,$destLat'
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
          if (dist != null) distanceMeters = dist;
          if (dur != null) walkMinutes = math.max(1, (dur / 60).round());
          final rawCoords = (r0['geometry']?['coordinates'] as List<dynamic>?);
          if (rawCoords != null && rawCoords.isNotEmpty) {
            coords = rawCoords
                .map((c) => mbx.Position(
                      (c[0] as num).toDouble(),
                      (c[1] as num).toDouble(),
                    ))
                .toList();
          }
        }
      }
    } catch (_) {}
  }

  // 3. Direct fallback line (always connects smoothly inside festival lawns)
  if (coords.isEmpty) {
    coords = [
      mbx.Position(startLng, startLat),
      mbx.Position(destLng, destLat),
    ];
  } else {
    // Ensure the line visually snaps right to the exact tapped stage/POI point
    coords.add(mbx.Position(destLng, destLat));
  }

  return (
    coords: coords,
    distanceMeters: distanceMeters,
    walkMinutes: walkMinutes,
  );
}

String _formatWalkDistance(double meters) {
  if (meters >= 1000) {
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
  return '${meters.round()} m';
}

const String kCustomFestivalMapboxStyleUri = mbx.MapboxStyles.DARK;

String _festivalMapStyleUri(Festival fest) =>
    getFestivalSiteBlueprint(fest).isNightTheme
        ? mbx.MapboxStyles.DARK
        : mbx.MapboxStyles.OUTDOORS;

mbx.Position _offsetMeters(
  double centerLat,
  double centerLng,
  double dxMeters,
  double dyMeters,
) {
  const double earthMetersPerDegLat = 111320.0;
  final double latRad = centerLat * math.pi / 180.0;
  final double metersPerDegLng =
      earthMetersPerDegLat * math.cos(latRad).clamp(0.1, 1.0);
  return mbx.Position(
    centerLng + (dxMeters / metersPerDegLng),
    centerLat + (dyMeters / earthMetersPerDegLat),
  );
}

/// Draws a Woov-style illustrated 2.5D festival stage / tent / gate / booth
/// with a bold high-contrast pill banner attached cleanly underneath.
Future<Uint8List> _generateIllustratedStructurePng(StructureSpec s) async {
  final tp = TextPainter(
    text: TextSpan(
      text: s.label.toUpperCase(),
      style: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
        color: s.bannerText,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final double w = math.max(tp.width + 52, 200.0);
  const double graphicH = 92.0;
  const double bannerH = 50.0;
  const double h = graphicH + bannerH + 14.0;
  final double cx = w / 2;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

  // Ground shadow under structure
  canvas.drawOval(
    Rect.fromCenter(center: Offset(cx, graphicH - 2), width: 112, height: 22),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
  );

  final strokeWhite = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0
    ..strokeJoin = StrokeJoin.round;

  final darkFill = Paint()..color = const Color(0xFF1E293B);
  final accentFill = Paint()..color = s.accentColor;

  switch (s.kind) {
    case StructureKind.mainStage:
      // Stage deck
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, graphicH - 12), width: 106, height: 18),
          const Radius.circular(4),
        ),
        darkFill,
      );
      // Side speaker towers
      canvas.drawRect(Rect.fromLTWH(cx - 50, 22, 14, 52), darkFill);
      canvas.drawRect(Rect.fromLTWH(cx + 36, 22, 14, 52), darkFill);
      // Glowing stage backdrop
      canvas.drawRect(Rect.fromLTWH(cx - 36, 26, 72, 42), accentFill);
      // Angled festival stage truss roof (Woov Reggae Land style)
      final roof = Path()
        ..moveTo(cx - 56, 26)
        ..lineTo(cx - 56, 10)
        ..lineTo(cx, 24)
        ..lineTo(cx + 56, 10)
        ..lineTo(cx + 56, 26)
        ..close();
      canvas.drawPath(roof, accentFill);
      canvas.drawPath(roof, strokeWhite);
      // Spotlight dots
      for (final ox in [-20.0, 0.0, 20.0]) {
        canvas.drawCircle(
          Offset(cx + ox, 34),
          4.5,
          Paint()..color = const Color(0xFFFEF08A),
        );
      }
      break;

    case StructureKind.tentStage:
      // Big festival dome / circus tent
      final dome = Path()
        ..moveTo(cx - 48, graphicH - 8)
        ..quadraticBezierTo(cx - 42, 18, cx, 14)
        ..quadraticBezierTo(cx + 42, 18, cx + 48, graphicH - 8)
        ..close();
      canvas.drawPath(dome, accentFill);
      canvas.drawPath(dome, strokeWhite);
      // Inner tent entrance arch
      final arch = Path()
        ..moveTo(cx - 18, graphicH - 8)
        ..quadraticBezierTo(cx, 38, cx + 18, graphicH - 8)
        ..close();
      canvas.drawPath(arch, darkFill);
      // Top flag
      canvas.drawLine(Offset(cx, 14), Offset(cx, 2), strokeWhite);
      final flag = Path()
        ..moveTo(cx, 2)
        ..lineTo(cx + 16, 7)
        ..lineTo(cx, 12)
        ..close();
      canvas.drawPath(flag, Paint()..color = const Color(0xFFFDE047));
      break;

    case StructureKind.pavilion:
      // Modern illuminated art/lounge pavilion
      final roof = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 34), width: 92, height: 22),
        const Radius.circular(10),
      );
      canvas.drawRect(Rect.fromLTWH(cx - 38, 42, 76, 32), darkFill);
      canvas.drawRect(Rect.fromLTWH(cx - 26, 48, 52, 22), accentFill);
      canvas.drawRRect(roof, accentFill);
      canvas.drawRRect(roof, strokeWhite);
      break;

    case StructureKind.entranceGate:
      // Festival Welcome Archway Gate
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(cx - 46, 20, 14, 54), const Radius.circular(4)),
        accentFill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(cx + 32, 20, 14, 54), const Radius.circular(4)),
        accentFill,
      );
      final beam = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 52, 16, 104, 20),
        const Radius.circular(6),
      );
      canvas.drawRRect(beam, darkFill);
      canvas.drawRRect(beam, strokeWhite);
      break;

    case StructureKind.booth:
      // Row of 3 striped food/market stalls
      for (int i = -1; i <= 1; i++) {
        final bx = cx + i * 32.0;
        canvas.drawRect(Rect.fromCenter(center: Offset(bx, 58), width: 26, height: 24), darkFill);
        final awning = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(bx, 42), width: 30, height: 14),
          const Radius.circular(4),
        );
        canvas.drawRRect(awning, accentFill);
        canvas.drawRRect(awning, strokeWhite);
      }
      break;
  }

  // Bold Woov-style pill label directly below the illustrated structure
  final pillRect = RRect.fromRectAndRadius(
    Rect.fromLTWH(4, graphicH - 2, w - 8, bannerH),
    const Radius.circular(12),
  );
  canvas.drawRRect(
    pillRect.shift(const Offset(0, 3)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  canvas.drawRRect(pillRect, Paint()..color = s.bannerBg);
  canvas.drawRRect(
    pillRect,
    Paint()
      ..color = s.accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2,
  );
  tp.paint(canvas, Offset((w - tp.width) / 2, graphicH - 2 + (bannerH - tp.height) / 2));

  final picture = recorder.endRecording();
  final img = await picture.toImage(w.toInt(), h.toInt());
  final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
  return byteData!.buffer.asUint8List();
}

/// STEP 2 (Top Layer): Populates illustrated stages, banners, and crisp circular POI icons
/// on a PointAnnotationManager created LAST with overlap allowed so nothing is ever hidden.
/// Returns the created annotations with their base scales so zoom-scaling can scale them smoothly.
Future<List<(mbx.PointAnnotation, double)>> _populateFestivalMarkers(
  mbx.PointAnnotationManager pointManager,
  Festival fest,
  FestivalSiteBlueprint bp,
  Map<String, MapPinPoint> annotationToMapPin,
  Map<String, mbx.Position> annotationToPosition, {
  required double iconScale,
}) async {
  // CRITICAL: prevent Mapbox from hiding nearby icons or banners!
  try {
    await pointManager.setIconAllowOverlap(true);
    await pointManager.setTextAllowOverlap(true);
    await pointManager.setIconIgnorePlacement(true);
  } catch (_) {}

  final lat = fest.latitude;
  final lng = fest.longitude;
  annotationToMapPin.clear();
  annotationToPosition.clear();
  final createdList = <(mbx.PointAnnotation, double)>[];

  // 1. Compact circular amenity icons (Water, Garbage/Recycling, First Aid, Toilets)
  for (final poi in bp.pois) {
    final pos = _offsetMeters(lat, lng, poi.dx, poi.dy);
    final iconBytes = await _generateIconMarkerPng(
      icon: poi.category.icon,
      color: poi.category.color,
    );
    final created = await pointManager.create(
      mbx.PointAnnotationOptions(
        geometry: mbx.Point(coordinates: pos),
        image: iconBytes,
        iconSize: iconScale,
      ),
    );
    annotationToMapPin[created.id] = MapPinPoint(
      id: poi.id,
      title: poi.title,
      category: poi.category,
      x: 0.5,
      y: 0.5,
      subtitle: poi.subtitle,
    );
    annotationToPosition[created.id] = pos;
    createdList.add((created, iconScale));
  }

  // 2. Illustrated 2.5D Stages, Tents, Entrances & Food Courts with bold pill banners
  final structureScale = iconScale * 1.28;
  for (final s in bp.structures) {
    final pos = _offsetMeters(lat, lng, s.dx, s.dy);
    final bytes = await _generateIllustratedStructurePng(s);
    final created = await pointManager.create(
      mbx.PointAnnotationOptions(
        geometry: mbx.Point(coordinates: pos),
        image: bytes,
        iconSize: structureScale,
      ),
    );
    annotationToMapPin[created.id] = MapPinPoint(
      id: '${fest.id}_${s.label}',
      title: s.label,
      category: MapPinCategory.stage,
      x: 0.5,
      y: 0.5,
      subtitle: s.subtitle,
    );
    annotationToPosition[created.id] = pos;
    createdList.add((created, structureScale));
  }

  return createdList;
}

Future<Uint8List> _generateIconMarkerPng({
  required IconData icon,
  required Color color,
  bool isStage = false,
}) async {
  const double size = 84;
  const Offset center = Offset(size / 2, size / 2);
  const double radius = 30;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // Subtle drop shadow
  canvas.drawCircle(
    const Offset(size / 2, size / 2 + 4),
    radius,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.40)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.0),
  );

  // Solid circular badge (Woov-style compact amenity icon)
  canvas.drawCircle(center, radius, Paint()..color = color);
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5,
  );

  if (isStage) {
    canvas.drawCircle(
      center,
      radius - 5,
      Paint()
        ..color = const Color(0xFFFFD700)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  // Crisp Material Vector Icon
  final textPainter = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontSize: 30,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        color: Colors.white,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  textPainter.paint(
    canvas,
    Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
  );

  final picture = recorder.endRecording();
  final img = await picture.toImage(size.toInt(), size.toInt());
  final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
  return byteData!.buffer.asUint8List();
}

Future<Uint8List> _generateAvatarMarkerPng({
  String? avatarBase64,
  Color borderColor = const Color(0xFF00E5FF),
  String fallbackInitial = '',
}) async {
  const double size = 104;
  const double radius = 40;
  const Offset center = Offset(size / 2, size / 2);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // Glow aura
  canvas.drawCircle(
    center,
    radius + 7,
    Paint()
      ..color = borderColor.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0),
  );

  // Base circle background
  canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF131124));

  bool drewPhoto = false;
  if (avatarBase64 != null && avatarBase64.isNotEmpty) {
    try {
      final bytes = base64Decode(avatarBase64);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final srcImg = frame.image;

      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius - 2)),
      );
      final srcRect = Rect.fromLTWH(
        0,
        0,
        srcImg.width.toDouble(),
        srcImg.height.toDouble(),
      );
      final dstRect = Rect.fromCircle(center: center, radius: radius - 2);
      canvas.drawImageRect(srcImg, srcRect, dstRect, Paint()..filterQuality = FilterQuality.high);
      canvas.restore();
      drewPhoto = true;
    } catch (_) {}
  }

  if (!drewPhoto) {
    canvas.drawCircle(center, radius - 2, Paint()..color = borderColor);
    if (fallbackInitial.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(
          text: fallbackInitial.toUpperCase(),
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
    } else {
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(Icons.person_rounded.codePoint),
          style: TextStyle(
            fontSize: 38,
            fontFamily: Icons.person_rounded.fontFamily,
            package: Icons.person_rounded.fontPackage,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
    }
  }

  // Crisp White + Neon Ring
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5,
  );
  canvas.drawCircle(
    center,
    radius + 2.5,
    Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5,
  );

  final picture = recorder.endRecording();
  final img = await picture.toImage(size.toInt(), size.toInt());
  final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
  return byteData!.buffer.asUint8List();
}

class CompanionView extends StatefulWidget {
  const CompanionView({
    super.key,
    required this.appState,
    required this.festival,
    this.showFestivalSelector = false,
    this.embeddedFullScreen = false,
  });

  final AppState appState;
  final Festival festival;
  final bool showFestivalSelector;
  final bool embeddedFullScreen;

  @override
  State<CompanionView> createState() => _CompanionViewState();
}

class _CompanionViewState extends State<CompanionView> {
  mbx.MapboxMap? _mapboxMap;
  mbx.MapboxMap? get activeMapboxMap => _mapboxMap;

  MapPinPoint? _selectedMapPin;
  PersonalSavedPin? _selectedPersonalPin;
  BuddyFriend? _selectedFriendPin;
  StreamSubscription<Position>? _positionSub;
  mbx.PointAnnotationManager? _pointManager;
  mbx.PointAnnotation? _userGpsAnnotation;
  mbx.CircleAnnotationManager? _circleManager;
  mbx.CircleAnnotation? _userCircleHalo;
  mbx.CircleAnnotation? _userCircleCore;

  final Map<String, MapPinPoint> _annotationToMapPin = {};
  final Map<String, PersonalSavedPin> _annotationToPersonalPin = {};
  final Map<String, BuddyFriend> _annotationToFriendPin = {};
  final List<mbx.PointAnnotation> _personalPinAnnotations = [];

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  void _listenToLiveLocation() async {
    _positionSub?.cancel();
    if (!widget.appState.isDeviceLocationEnabled) return;

    // Check & request location permission immediately if needed
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return;
      }
    } catch (_) {}

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (mounted) {
        _updateUserLiveMarker(pos.latitude, pos.longitude);
      }
    } catch (_) {}

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
      ),
    ).listen((pos) {
      if (mounted) {
        _updateUserLiveMarker(pos.latitude, pos.longitude);
      }
    });
  }

  void _updateUserLiveMarker(double lat, double lng) async {
    // 1. High visibility glowing circle puck
    if (_circleManager != null) {
      try {
        final pt = mbx.Point(coordinates: mbx.Position(lng, lat));
        if (_userCircleHalo != null && _userCircleCore != null) {
          _userCircleHalo!.geometry = pt;
          _userCircleCore!.geometry = pt;
          await _circleManager!.update(_userCircleHalo!);
          await _circleManager!.update(_userCircleCore!);
        } else {
          _userCircleHalo = await _circleManager!.create(
            mbx.CircleAnnotationOptions(
              geometry: pt,
              circleRadius: 18.0,
              circleColor: const Color(0x5500E5FF).toARGB32(),
              circleStrokeWidth: 2.0,
              circleStrokeColor: const Color(0xFF00E5FF).toARGB32(),
            ),
          );
          _userCircleCore = await _circleManager!.create(
            mbx.CircleAnnotationOptions(
              geometry: pt,
              circleRadius: 7.5,
              circleColor: const Color(0xFF00E5FF).toARGB32(),
              circleStrokeWidth: 2.5,
              circleStrokeColor: Colors.white.toARGB32(),
            ),
          );
        }
      } catch (_) {}
    }

    // 2. User Profile Picture Circle on the Map
    if (_pointManager != null) {
      try {
        final pt = mbx.Point(coordinates: mbx.Position(lng, lat));
        if (_userGpsAnnotation != null) {
          _userGpsAnnotation!.geometry = pt;
          await _pointManager!.update(_userGpsAnnotation!);
        } else {
          final avatarBytes = await _generateAvatarMarkerPng(
            avatarBase64: widget.appState.visitorAvatarBase64,
            borderColor: const Color(0xFF00E5FF),
          );
          _userGpsAnnotation = await _pointManager!.create(
            mbx.PointAnnotationOptions(
              geometry: pt,
              image: avatarBytes,
              iconSize: 0.65,
            ),
          );
        }
      } catch (_) {}
    }
  }

  bool _woovStyleRequested = false;
  bool _annotationsAttached = false;
  final Map<String, mbx.Position> _annotationToPosition = {};
  List<(mbx.PointAnnotation, double)> _scalableAnnotations = [];
  double _lastAppliedZoom = 16.3;
  bool _updatingZoomScale = false;

  void _handleInlineZoomScale(double zoom, double baseZoom) async {
    if (_pointManager == null || _scalableAnnotations.isEmpty || _updatingZoomScale) {
      return;
    }
    if ((zoom - _lastAppliedZoom).abs() < 0.14) return;
    _lastAppliedZoom = zoom;
    _updatingZoomScale = true;
    try {
      final factor = math.pow(2.0, (zoom - baseZoom) * 0.55).toDouble().clamp(0.45, 2.35);
      for (final (ann, baseScale) in _scalableAnnotations) {
        ann.iconSize = baseScale * factor;
        await _pointManager!.update(ann);
      }
    } catch (_) {} finally {
      _updatingZoomScale = false;
    }
  }

  void _onMapboxCreated(mbx.MapboxMap mapbox) async {
    _mapboxMap = mapbox;
    final lat = widget.festival.latitude;
    final lng = widget.festival.longitude;

    final bp = getFestivalSiteBlueprint(widget.festival);

    // Immediately focus on festival venue coordinates using the festival's unique blueprint camera
    mapbox.setCamera(
      mbx.CameraOptions(
        center: mbx.Point(coordinates: mbx.Position(lng, lat)),
        zoom: bp.zoom,
        pitch: bp.pitch,
        bearing: bp.bearing,
      ),
    );

    // Keep the edge-to-edge fullscreen map ultra-clean under the iOS status bar
    try {
      await mapbox.scaleBar.updateSettings(mbx.ScaleBarSettings(enabled: false));
      await mapbox.compass.updateSettings(
        mbx.CompassSettings(marginTop: 58, marginRight: 14),
      );
    } catch (_) {}

    // Load the festival's bespoke Woov-style Mapbox Studio Style Spec v8 JSON
    _woovStyleRequested = true;
    _annotationsAttached = false;
    try {
      await mapbox.loadStyleJson(buildWoovMapboxStyleJson(widget.festival, bp));
    } catch (_) {}

    // Fallback in case onStyleLoadedListener already fired or didn't re-emit
    await Future.delayed(const Duration(milliseconds: 550));
    if (mounted && !_annotationsAttached) {
      _annotationsAttached = true;
      await _attachInlineAnnotations(mapbox, bp);
    }
  }

  Future<void> _attachInlineAnnotations(
    mbx.MapboxMap mapbox,
    FestivalSiteBlueprint bp,
  ) async {
    final lat = widget.festival.latitude;
    final lng = widget.festival.longitude;

    // Enable native real-time GPS location puck on Mapbox
    if (widget.appState.isDeviceLocationEnabled) {
      try {
        await mapbox.location.updateSettings(
          mbx.LocationComponentSettings(
            enabled: true,
            pulsingEnabled: true,
            pulsingColor: const Color(0xFF00E5FF).toARGB32(),
            showAccuracyRing: true,
            accuracyRingColor: const Color(0x3300E5FF).toARGB32(),
            puckBearingEnabled: true,
          ),
        );
      } catch (_) {}
    }

    try {
      _circleManager = await mapbox.annotations.createCircleAnnotationManager();

      // TOP LAYER: PointAnnotationManager created on top of our Woov Mapbox Studio style!
      _pointManager = await mapbox.annotations.createPointAnnotationManager();
      _pointManager!.tapEvents(
        onTap: (annotation) {
          final mPin = _annotationToMapPin[annotation.id];
          if (mPin != null) {
            setState(() {
              _selectedMapPin = mPin;
              _selectedPersonalPin = null;
              _selectedFriendPin = null;
            });
            return;
          }
          final pPin = _annotationToPersonalPin[annotation.id];
          if (pPin != null) {
            setState(() {
              _selectedPersonalPin = pPin;
              _selectedMapPin = null;
              _selectedFriendPin = null;
            });
            return;
          }
          final fPin = _annotationToFriendPin[annotation.id];
          if (fPin != null) {
            setState(() {
              _selectedFriendPin = fPin;
              _selectedMapPin = null;
              _selectedPersonalPin = null;
            });
          }
        },
      );

      _lastAppliedZoom = bp.zoom;
      _scalableAnnotations = await _populateFestivalMarkers(
        _pointManager!,
        widget.festival,
        bp,
        _annotationToMapPin,
        _annotationToPosition,
        iconScale: 0.62,
      );

      // 3. Add Personal Pins (Car, Bike, Meetup, Tent) with vector icon badges
      await _refreshPersonalPinsOnMap();

      // 4. Add Friend Pins ONLY if they have real shared locations
      if (widget.appState.isDeviceLocationEnabled) {
        for (final friend in widget.appState.liveLocationFriends) {
          if (friend.sharedLocation != null && friend.sharedLocation!.isNotEmpty) {
            final fLat = lat + (friend.venueY - 0.5) * 0.005;
            final fLng = lng + (friend.venueX - 0.5) * 0.007;
            final iconBytes = await _generateAvatarMarkerPng(
              borderColor: friend.avatarColor,
              fallbackInitial: friend.name.characters.first,
            );
            final created = await _pointManager!.create(
              mbx.PointAnnotationOptions(
                geometry: mbx.Point(coordinates: mbx.Position(fLng, fLat)),
                image: iconBytes,
                iconSize: 0.65,
                textField: friend.name,
                textColor: Colors.white.toARGB32(),
                textSize: 11.0,
                textOffset: const [0.0, 1.8],
              ),
            );
            _annotationToFriendPin[created.id] = friend;
          }
        }
      }
    } catch (_) {}

    _listenToLiveLocation();
  }

  Future<void> _refreshPersonalPinsOnMap() async {
    if (_pointManager == null) return;
    try {
      for (final ann in _personalPinAnnotations) {
        await _pointManager!.delete(ann);
        _annotationToPersonalPin.remove(ann.id);
      }
      _personalPinAnnotations.clear();

      final lat = widget.festival.latitude;
      final lng = widget.festival.longitude;
      final myPins = widget.appState.getPersonalPins(widget.festival.id);
      for (final pPin in myPins) {
        final pLat = lat + (pPin.y - 0.5) * 0.005;
        final pLng = lng + (pPin.x - 0.5) * 0.007;
        final iconBytes = await _generateIconMarkerPng(
          icon: pPin.type.icon,
          color: pPin.type.color,
        );
        final created = await _pointManager!.create(
          mbx.PointAnnotationOptions(
            geometry: mbx.Point(coordinates: mbx.Position(pLng, pLat)),
            image: iconBytes,
            iconSize: 0.68,
          ),
        );
        _personalPinAnnotations.add(created);
        _annotationToPersonalPin[created.id] = pPin;
      }
    } catch (_) {}
  }

  void _openFullScreenMapModal(BuildContext context, Festival fest) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (ctx) => _FullScreenMapScreen(
          appState: widget.appState,
          festival: fest,
        ),
      ),
    );
  }
  void _unpinLocation(PersonalPinType type) {
    widget.appState.removePersonalPin(
      festivalId: widget.festival.id,
      type: type,
    );
    _refreshPersonalPinsOnMap();
    if (_selectedPersonalPin?.type == type) {
      setState(() => _selectedPersonalPin = null);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${type.label} unpinned from map.')),
    );
  }

  Future<void> _triggerPinSpot(PersonalPinType type, PersonalSavedPin? existing) async {
    if (existing != null) {
      setState(() {
        _selectedPersonalPin = existing;
        _selectedMapPin = null;
        _selectedFriendPin = null;
      });
      _mapboxMap?.flyTo(
        mbx.CameraOptions(
          center: mbx.Point(coordinates: mbx.Position(existing.longitude, existing.latitude)),
          zoom: 17.5,
          pitch: 50.0,
        ),
        mbx.MapAnimationOptions(duration: 800),
      );
      return;
    }

    if (!widget.appState.isDeviceLocationEnabled) {
      _showEnableLocationDialog(type);
      return;
    }

    final savedPin = await widget.appState.autoDetectAndPinSpot(
      festival: widget.festival,
      type: type,
    );

    if (savedPin != null) {
      await _refreshPersonalPinsOnMap();
      setState(() {
        _selectedPersonalPin = savedPin;
        _selectedMapPin = null;
        _selectedFriendPin = null;
      });
      _mapboxMap?.flyTo(
        mbx.CameraOptions(
          center: mbx.Point(coordinates: mbx.Position(savedPin.longitude, savedPin.latitude)),
          zoom: 17.5,
          pitch: 50.0,
        ),
        mbx.MapAnimationOptions(duration: 800),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${type.label}: ${savedPin.zoneLabel} pinned on map!'),
          ),
        );
      }
    }
  }

  void _showEnableLocationDialog(PersonalPinType type) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.location_disabled_rounded, color: Color(0xFFFF2E93)),
            SizedBox(width: 8),
            Expanded(child: Text('Device Location Required')),
          ],
        ),
        content: Text(
          'To auto-detect and pin your ${type.label} (or see where friends are), please enable location services on your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF2E93),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              widget.appState.setDeviceLocationEnabled(true);
              Navigator.pop(ctx);
              _triggerPinSpot(type, null);
            },
            icon: const Icon(Icons.location_on_rounded),
            label: Text('Enable & Pin ${type.label}'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fest = widget.festival;
    if (widget.embeddedFullScreen) {
      return _FullScreenMapScreen(
        appState: widget.appState,
        festival: fest,
        embedded: true,
      );
    }
    final personalPins = widget.appState.getPersonalPins(fest.id);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        // Event Location Card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF2E93).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFFFF2E93),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fest.venueAddress,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fest.city} • ${fest.distanceKm} km away • ${fest.latitude.toStringAsFixed(4)}° N, ${fest.longitude.toStringAsFixed(4)}° E',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Pure Interactive Vector Mapbox Canvas (Tapping opens Fullscreen)
        GestureDetector(
          onTap: () => _openFullScreenMapModal(context, fest),
          child: Container(
            height: 380,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Builder(builder: (_) {
                    final bp = getFestivalSiteBlueprint(widget.festival);
                    return mbx.MapWidget(
                      key: ValueKey('companion_mapbox_${widget.festival.id}_${bp.id}_${widget.festival.latitude}_${widget.festival.longitude}'),
                      styleUri: _festivalMapStyleUri(widget.festival),
                      viewport: mbx.CameraViewportState(
                        center: mbx.Point(coordinates: mbx.Position(widget.festival.longitude, widget.festival.latitude)),
                        zoom: bp.zoom,
                        pitch: bp.pitch,
                        bearing: bp.bearing,
                      ),
                      onMapCreated: _onMapboxCreated,
                      onCameraChangeListener: (ev) =>
                          _handleInlineZoomScale(ev.cameraState.zoom, bp.zoom),
                      onStyleLoadedListener: (_) {
                        if (_woovStyleRequested && !_annotationsAttached && _mapboxMap != null) {
                          _annotationsAttached = true;
                          _attachInlineAnnotations(_mapboxMap!, bp);
                        }
                      },
                    );
                  }),
                ),

                // Floating Header & Tap to Expand Indicator
                Positioned(
                  top: 12,
                  left: 14,
                  right: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              getFestivalSiteBlueprint(widget.festival).isNightTheme
                                  ? Icons.nightlight_round
                                  : Icons.wb_sunny_rounded,
                              color: getFestivalSiteBlueprint(widget.festival).isNightTheme
                                  ? const Color(0xFF00E5FF)
                                  : const Color(0xFFFBBF24),
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${widget.festival.name} • ${getFestivalSiteBlueprint(widget.festival).isNightTheme ? 'Night' : 'Day'} Park',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.open_in_full_rounded, color: Color(0xFF00E5FF), size: 12),
                            SizedBox(width: 4),
                            Text(
                              'Tap to open full screen',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Transparent Tap Interceptor so tapping the map expands to full screen
                Positioned.fill(
                  bottom: 52,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _openFullScreenMapModal(context, fest),
                    ),
                  ),
                ),

                // Share My Location Toggle at bottom right of minimized map
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: () async {
                      if (widget.appState.isSharingLocationWithFriends) {
                        await widget.appState.setLocationSharingWithFriends(false);
                        if (!context.mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Location sharing stopped.'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                        return;
                      }
                      final picked = await showModalBottomSheet<int?>(
                        context: context,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (sheetCtx) => SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Share Live Location For:',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                                ),
                                const SizedBox(height: 12),
                                ListTile(
                                  leading: const Icon(Icons.timer_outlined),
                                  title: const Text('15 minutes'),
                                  onTap: () => Navigator.pop(sheetCtx, 15),
                                ),
                                ListTile(
                                  leading: const Icon(Icons.timer_outlined),
                                  title: const Text('30 minutes'),
                                  onTap: () => Navigator.pop(sheetCtx, 30),
                                ),
                                ListTile(
                                  leading: const Icon(Icons.timer_outlined),
                                  title: const Text('1 hour'),
                                  onTap: () => Navigator.pop(sheetCtx, 60),
                                ),
                                ListTile(
                                  leading: const Icon(Icons.all_inclusive_rounded),
                                  title: const Text('Until I stop it'),
                                  onTap: () => Navigator.pop(sheetCtx, -1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (picked == null) return;
                      final durationMins = picked == -1 ? null : picked;
                      await widget.appState.setLocationSharingWithFriends(
                        true,
                        durationMinutes: durationMins,
                        updateDuration: true,
                      );
                      if (!context.mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            durationMins == null
                                ? 'Sharing live location until stopped.'
                                : 'Sharing live location for $durationMins minutes.',
                          ),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: widget.appState.isSharingLocationWithFriends
                            ? const Color(0xFF10B981).withValues(alpha: 0.92)
                            : const Color(0xFF131124).withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: widget.appState.isSharingLocationWithFriends
                              ? Colors.white
                              : Colors.white38,
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.appState.isSharingLocationWithFriends
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.appState.isSharingLocationWithFriends
                                ? 'Share My Location'
                                : 'Location Hidden',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Selected Pin Detail Popup
        if (_selectedMapPin != null) ...[
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _selectedMapPin!.category.color,
                child: Icon(
                  _selectedMapPin!.category.icon,
                  color: Colors.white,
                ),
              ),
              title: Text(
                _selectedMapPin!.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${_selectedMapPin!.subtitle} • ${_selectedMapPin!.statusBadge}',
              ),
            ),
          ),
        ],

        if (_selectedFriendPin != null) ...[
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _selectedFriendPin!.avatarColor,
                child: Text(
                  _selectedFriendPin!.name.characters.first,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                'Friend: ${_selectedFriendPin!.name} (${_selectedFriendPin!.username})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Live Location: ${_selectedFriendPin!.sharedLocation}\nGPS: ${_selectedFriendPin!.latitude.toStringAsFixed(4)}° N, ${_selectedFriendPin!.longitude.toStringAsFixed(4)}° E',
              ),
              isThreeLine: true,
            ),
          ),
        ],

        if (_selectedPersonalPin != null) ...[
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _selectedPersonalPin!.type.color,
                child: Icon(
                  _selectedPersonalPin!.type.icon,
                  color: Colors.white,
                ),
              ),
              title: Text(
                '${_selectedPersonalPin!.type.label}: ${_selectedPersonalPin!.zoneLabel}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${_selectedPersonalPin!.note}\nSaved at ${_selectedPersonalPin!.latitude.toStringAsFixed(4)}° N, ${_selectedPersonalPin!.longitude.toStringAsFixed(4)}° E',
              ),
              isThreeLine: true,
              trailing: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFF2E93),
                ),
                onPressed: () => _unpinLocation(_selectedPersonalPin!.type),
                icon: const Icon(Icons.location_off_rounded, size: 18),
                label: const Text('Unpin'),
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Quick Pin Buttons (No "Auto" prefix)
        const Text(
          'Pin Locations',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: PersonalPinType.values.map((type) {
            final existing =
                personalPins.where((p) => p.type == type).firstOrNull;
            final labelText = switch (type) {
              PersonalPinType.car => existing != null ? 'Parked Car ✓' : 'Pin Parked Car',
              PersonalPinType.bike => existing != null ? 'Bike ✓' : 'Pin Bike',
              PersonalPinType.meetup => existing != null ? 'Meetup Point ✓' : 'Meetup Point',
              PersonalPinType.tent => existing != null ? 'Tent ✓' : 'Pin Tent',
            };
            return InputChip(
              avatar: Icon(type.icon, size: 17, color: type.color),
              selected: existing != null,
              showCheckmark: false,
              label: Text(
                labelText,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: () => _triggerPinSpot(type, existing),
              onDeleted:
                  existing != null ? () => _unpinLocation(type) : null,
              deleteIcon: const Icon(Icons.close_rounded, size: 16),
              deleteButtonTooltipMessage: 'Unpin ${type.label}',
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // Stage Lineup
        Text(
          'Stage Lineup',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        ...fest.lineup.map((slot) {
          final isStarred = widget.appState.isSlotStarred(slot.id);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: fest.primaryColor.withValues(alpha: 0.2),
                child: Icon(
                  Icons.equalizer_rounded,
                  color: fest.primaryColor,
                ),
              ),
              title: Text(
                slot.artist,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle:
                  Text('${slot.dayLabel} • ${slot.timeRange} • ${slot.stageName}'),
              trailing: IconButton(
                onPressed: () => widget.appState.toggleStarredSlot(slot.id),
                icon: Icon(
                  isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isStarred ? const Color(0xFFFF2E93) : null,
                  size: 26,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _FullScreenMapScreen extends StatefulWidget {
  const _FullScreenMapScreen({
    required this.appState,
    required this.festival,
    this.embedded = false,
  });

  final AppState appState;
  final Festival festival;
  final bool embedded;

  @override
  State<_FullScreenMapScreen> createState() => _FullScreenMapScreenState();
}

class _FullScreenMapScreenState extends State<_FullScreenMapScreen> {
  mbx.MapboxMap? _mapboxMap;
  StreamSubscription<Position>? _positionSub;
  Position? _liveGpsPosition;
  mbx.PointAnnotationManager? _pointManager;
  mbx.PointAnnotation? _userGpsAnnotation;
  mbx.CircleAnnotationManager? _circleManager;
  mbx.CircleAnnotation? _userCircleHalo;
  mbx.CircleAnnotation? _userCircleCore;

  MapPinPoint? _selectedMapPin;
  PersonalSavedPin? _selectedPersonalPin;
  BuddyFriend? _selectedFriendPin;
  bool _showPinRail = false;
  final Map<String, MapPinPoint> _annotationToMapPin = {};
  final Map<String, PersonalSavedPin> _annotationToPersonalPin = {};
  final Map<String, BuddyFriend> _annotationToFriendPin = {};

  @override
  void initState() {
    super.initState();
    _startLocationTracking();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  void _startLocationTracking() async {
    if (!widget.appState.isDeviceLocationEnabled) return;

    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return;
      }
    } catch (_) {}

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (mounted) {
        setState(() => _liveGpsPosition = pos);
        _updateFullScreenUserMarker(pos.latitude, pos.longitude);
      }
    } catch (_) {}

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
      ),
    ).listen((pos) {
      if (mounted) {
        setState(() => _liveGpsPosition = pos);
        _updateFullScreenUserMarker(pos.latitude, pos.longitude);
      }
    });
  }

  void _updateFullScreenUserMarker(double lat, double lng) async {
    // 1. Glowing high-visibility circular target
    if (_circleManager != null) {
      try {
        final pt = mbx.Point(coordinates: mbx.Position(lng, lat));
        if (_userCircleHalo != null && _userCircleCore != null) {
          _userCircleHalo!.geometry = pt;
          _userCircleCore!.geometry = pt;
          await _circleManager!.update(_userCircleHalo!);
          await _circleManager!.update(_userCircleCore!);
        } else {
          _userCircleHalo = await _circleManager!.create(
            mbx.CircleAnnotationOptions(
              geometry: pt,
              circleRadius: 18.0,
              circleColor: const Color(0x5500E5FF).toARGB32(),
              circleStrokeWidth: 2.0,
              circleStrokeColor: const Color(0xFF00E5FF).toARGB32(),
            ),
          );
          _userCircleCore = await _circleManager!.create(
            mbx.CircleAnnotationOptions(
              geometry: pt,
              circleRadius: 7.5,
              circleColor: const Color(0xFF00E5FF).toARGB32(),
              circleStrokeWidth: 2.5,
              circleStrokeColor: Colors.white.toARGB32(),
            ),
          );
        }
      } catch (_) {}
    }

    // 2. User Profile Picture Circle on the Map
    if (_pointManager != null) {
      try {
        final pt = mbx.Point(coordinates: mbx.Position(lng, lat));
        if (_userGpsAnnotation != null) {
          _userGpsAnnotation!.geometry = pt;
          await _pointManager!.update(_userGpsAnnotation!);
        } else {
          final avatarBytes = await _generateAvatarMarkerPng(
            avatarBase64: widget.appState.visitorAvatarBase64,
            borderColor: const Color(0xFF00E5FF),
          );
          _userGpsAnnotation = await _pointManager!.create(
            mbx.PointAnnotationOptions(
              geometry: pt,
              image: avatarBytes,
              iconSize: 0.70,
            ),
          );
        }
      } catch (_) {}
    }
  }

  bool _fsWoovStyleRequested = false;
  bool _fsAnnotationsAttached = false;
  final Map<String, mbx.Position> _annotationToPosition = {};
  List<(mbx.PointAnnotation, double)> _scalableAnnotations = [];
  double _fsLastAppliedZoom = 16.2;
  bool _fsUpdatingZoomScale = false;

  // Walking Route state (Mapbox Directions + OSRM fallback)
  mbx.PolylineAnnotationManager? _routeLineManager;
  mbx.Position? _selectedTargetPos;
  bool _loadingRoute = false;
  bool _routeFromGate = false;
  double? _routeDistanceMeters;
  int? _routeWalkMinutes;
  String? _routeOriginLabel;
  bool _locatingMe = false;

  void _handleFullScreenZoomScale(double zoom, double baseZoom) async {
    if (_pointManager == null || _scalableAnnotations.isEmpty || _fsUpdatingZoomScale) {
      return;
    }
    if ((zoom - _fsLastAppliedZoom).abs() < 0.14) return;
    _fsLastAppliedZoom = zoom;
    _fsUpdatingZoomScale = true;
    try {
      final factor = math.pow(2.0, (zoom - baseZoom) * 0.55).toDouble().clamp(0.45, 2.35);
      for (final (ann, baseScale) in _scalableAnnotations) {
        ann.iconSize = baseScale * factor;
        await _pointManager!.update(ann);
      }
    } catch (_) {} finally {
      _fsUpdatingZoomScale = false;
    }
  }

  Future<Position?> _ensureUserGpsPosition({bool requestPermission = false}) async {
    if (_liveGpsPosition != null) return _liveGpsPosition;
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && requestPermission) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      if (mounted) {
        setState(() => _liveGpsPosition = pos);
        _updateFullScreenUserMarker(pos.latitude, pos.longitude);
      }
      return pos;
    } catch (_) {
      return null;
    }
  }

  Future<void> _goToMyLocation() async {
    if (_locatingMe) return;
    setState(() => _locatingMe = true);
    final pos = await _ensureUserGpsPosition(requestPermission: true);
    if (!mounted) return;
    setState(() => _locatingMe = false);
    if (pos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enable Location permission in Settings to see your position on the map.'),
        ),
      );
      return;
    }
    _updateFullScreenUserMarker(pos.latitude, pos.longitude);
    _mapboxMap?.flyTo(
      mbx.CameraOptions(
        center: mbx.Point(coordinates: mbx.Position(pos.longitude, pos.latitude)),
        zoom: 17.2,
        pitch: 35.0,
        bearing: 0.0,
      ),
      mbx.MapAnimationOptions(duration: 950),
    );
  }

  Future<void> _clearRoute() async {
    try {
      await _routeLineManager?.deleteAll();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _selectedTargetPos = null;
        _loadingRoute = false;
        _routeDistanceMeters = null;
        _routeWalkMinutes = null;
        _routeOriginLabel = null;
      });
    }
  }

  Future<void> _showRouteTo(
    mbx.Position destPos, {
    bool? fromGateOverride,
  }) async {
    final useGate = fromGateOverride ?? _routeFromGate;
    final bp = getFestivalSiteBlueprint(widget.festival);

    setState(() {
      _selectedTargetPos = destPos;
      _routeFromGate = useGate;
      _loadingRoute = true;
      _routeDistanceMeters = null;
      _routeWalkMinutes = null;
    });

    double startLat;
    double startLng;
    String originLabel;

    final gateStruct = bp.structures.where((s) => s.kind == StructureKind.entranceGate);
    final gatePos = gateStruct.isNotEmpty
        ? _offsetMeters(widget.festival.latitude, widget.festival.longitude, gateStruct.first.dx, gateStruct.first.dy)
        : mbx.Position(widget.festival.longitude, widget.festival.latitude);

    if (!useGate) {
      final pos = await _ensureUserGpsPosition(requestPermission: true);
      if (pos != null) {
        startLat = pos.latitude;
        startLng = pos.longitude;
        originLabel = 'your location';
      } else {
        startLat = gatePos.lat.toDouble();
        startLng = gatePos.lng.toDouble();
        originLabel = 'Main Entrance (GPS off)';
      }
    } else {
      startLat = gatePos.lat.toDouble();
      startLng = gatePos.lng.toDouble();
      originLabel = 'Main Entrance';
    }

    final result = await _fetchWalkingRoute(
      startLat,
      startLng,
      destPos.lat.toDouble(),
      destPos.lng.toDouble(),
    );

    if (!mounted || _selectedTargetPos != destPos) return;

    try {
      _routeLineManager ??= await _mapboxMap?.annotations.createPolylineAnnotationManager();
      await _routeLineManager?.deleteAll();
      // Glowing outer casing
      await _routeLineManager?.create(
        mbx.PolylineAnnotationOptions(
          geometry: mbx.LineString(coordinates: result.coords),
          lineColor: const Color(0xFF0F172A).toARGB32(),
          lineWidth: 9.0,
          lineOpacity: 0.78,
        ),
      );
      // Bright electric cyan walking route line
      await _routeLineManager?.create(
        mbx.PolylineAnnotationOptions(
          geometry: mbx.LineString(coordinates: result.coords),
          lineColor: const Color(0xFF00E5FF).toARGB32(),
          lineWidth: 5.0,
          lineOpacity: 0.98,
        ),
      );
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _loadingRoute = false;
      _routeDistanceMeters = result.distanceMeters;
      _routeWalkMinutes = result.walkMinutes;
      _routeOriginLabel = originLabel;
    });

    // Frame the midpoint cleanly if both origin & destination are within 1.5 km
    if (result.distanceMeters < 1500) {
      final midLat = (startLat + destPos.lat.toDouble()) / 2;
      final midLng = (startLng + destPos.lng.toDouble()) / 2;
      final fitZoom = result.distanceMeters < 220
          ? 17.2
          : result.distanceMeters < 500
              ? 16.2
              : 15.0;
      _mapboxMap?.flyTo(
        mbx.CameraOptions(
          center: mbx.Point(coordinates: mbx.Position(midLng, midLat)),
          zoom: fitZoom,
          pitch: 36.0,
          bearing: bp.bearing,
        ),
        mbx.MapAnimationOptions(duration: 850),
      );
    }
  }

  void _onFullScreenMapboxCreated(mbx.MapboxMap mapbox) async {
    _mapboxMap = mapbox;
    final lat = widget.festival.latitude;
    final lng = widget.festival.longitude;
    final bp = getFestivalSiteBlueprint(widget.festival);
    mapbox.setCamera(
      mbx.CameraOptions(
        center: mbx.Point(coordinates: mbx.Position(lng, lat)),
        zoom: bp.zoom - 0.15,
        pitch: bp.pitch,
        bearing: bp.bearing,
      ),
    );

    // Keep the edge-to-edge fullscreen map ultra-clean under the iOS status bar
    try {
      await mapbox.scaleBar.updateSettings(mbx.ScaleBarSettings(enabled: false));
      await mapbox.compass.updateSettings(
        mbx.CompassSettings(marginTop: 58, marginRight: 14),
      );
    } catch (_) {}

    // Load the festival's bespoke Woov-style Mapbox Studio Style Spec v8 JSON
    _fsWoovStyleRequested = true;
    _fsAnnotationsAttached = false;
    try {
      await mapbox.loadStyleJson(buildWoovMapboxStyleJson(widget.festival, bp));
    } catch (_) {}

    await Future.delayed(const Duration(milliseconds: 550));
    if (mounted && !_fsAnnotationsAttached) {
      _fsAnnotationsAttached = true;
      await _attachFullScreenAnnotations(mapbox, bp);
    }
  }

  Future<void> _attachFullScreenAnnotations(
    mbx.MapboxMap mapbox,
    FestivalSiteBlueprint bp,
  ) async {
    final lat = widget.festival.latitude;
    final lng = widget.festival.longitude;

    // Turn on live Mapbox location component with pulsing GPS puck
    if (widget.appState.isDeviceLocationEnabled) {
      try {
        await mapbox.location.updateSettings(
          mbx.LocationComponentSettings(
            enabled: true,
            pulsingEnabled: true,
            pulsingColor: const Color(0xFF00E5FF).toARGB32(),
            showAccuracyRing: true,
            accuracyRingColor: const Color(0x3300E5FF).toARGB32(),
            puckBearingEnabled: true,
          ),
        );
      } catch (_) {}
    }

    try {
      // Route polyline manager created BEFORE PointAnnotationManager so markers stay on top of routes
      _routeLineManager = await mapbox.annotations.createPolylineAnnotationManager();
      _circleManager = await mapbox.annotations.createCircleAnnotationManager();

      // TOP LAYER: PointAnnotationManager created on top of our Woov Mapbox Studio style!
      _pointManager = await mapbox.annotations.createPointAnnotationManager();
      _pointManager!.tapEvents(
        onTap: (annotation) {
          final mPin = _annotationToMapPin[annotation.id];
          if (mPin != null) {
            final pos = _annotationToPosition[annotation.id];
            setState(() {
              _selectedMapPin = mPin;
              _selectedPersonalPin = null;
              _selectedFriendPin = null;
            });
            if (pos != null) {
              _showRouteTo(pos);
            }
            return;
          }
          final pPin = _annotationToPersonalPin[annotation.id];
          if (pPin != null) {
            setState(() {
              _selectedPersonalPin = pPin;
              _selectedMapPin = null;
              _selectedFriendPin = null;
            });
            _showRouteTo(mbx.Position(pPin.longitude, pPin.latitude));
            return;
          }
          final fPin = _annotationToFriendPin[annotation.id];
          if (fPin != null) {
            setState(() {
              _selectedFriendPin = fPin;
              _selectedMapPin = null;
              _selectedPersonalPin = null;
            });
          }
        },
      );

      _fsLastAppliedZoom = bp.zoom - 0.15;
      _scalableAnnotations = await _populateFestivalMarkers(
        _pointManager!,
        widget.festival,
        bp,
        _annotationToMapPin,
        _annotationToPosition,
        iconScale: 0.72,
      );

      // 3. Add personal pins (car, bike, meetup, tent)
      _annotationToPersonalPin.clear();
      final myPins = widget.appState.getPersonalPins(widget.festival.id);
      for (final pPin in myPins) {
        final pLat = lat + (pPin.y - 0.5) * 0.005;
        final pLng = lng + (pPin.x - 0.5) * 0.007;
        final iconBytes = await _generateIconMarkerPng(
          icon: pPin.type.icon,
          color: pPin.type.color,
        );
        final created = await _pointManager!.create(
          mbx.PointAnnotationOptions(
            geometry: mbx.Point(coordinates: mbx.Position(pLng, pLat)),
            image: iconBytes,
            iconSize: 0.72,
          ),
        );
        _annotationToPersonalPin[created.id] = pPin;
      }

      // 4. Add friend pins ONLY if they have active real shared locations
      _annotationToFriendPin.clear();
      if (widget.appState.isDeviceLocationEnabled) {
        for (final friend in widget.appState.liveLocationFriends) {
          if (friend.sharedLocation != null && friend.sharedLocation!.isNotEmpty) {
            final fLat = lat + (friend.venueY - 0.5) * 0.005;
            final fLng = lng + (friend.venueX - 0.5) * 0.007;
            final iconBytes = await _generateAvatarMarkerPng(
              borderColor: friend.avatarColor,
              fallbackInitial: friend.name.characters.first,
            );
            final created = await _pointManager!.create(
              mbx.PointAnnotationOptions(
                geometry: mbx.Point(coordinates: mbx.Position(fLng, fLat)),
                image: iconBytes,
                iconSize: 0.70,
                textField: friend.name,
                textColor: Colors.white.toARGB32(),
                textSize: 11.0,
                textOffset: const [0.0, 1.8],
              ),
            );
            _annotationToFriendPin[created.id] = friend;
          }
        }
      }
    } catch (_) {}

    if (_liveGpsPosition != null) {
      _updateFullScreenUserMarker(_liveGpsPosition!.latitude, _liveGpsPosition!.longitude);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fest = widget.festival;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0A14),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: kIsWeb
                ? Container(
                    color: const Color(0xFF0E0B1E),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.map_rounded,
                          size: 56,
                          color: Color(0xFF00E5FF),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          fest.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${fest.venueAddress} • ${fest.city}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Interactive 3D Mapbox Venue Map is available in the native iOS & Android apps.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                : Builder(builder: (_) {
              final bp = getFestivalSiteBlueprint(widget.festival);
              return mbx.MapWidget(
                key: ValueKey('fullscreen_mapbox_${widget.festival.id}_${bp.id}_${widget.festival.latitude}_${widget.festival.longitude}'),
                styleUri: _festivalMapStyleUri(widget.festival),
                viewport: mbx.CameraViewportState(
                  center: mbx.Point(coordinates: mbx.Position(widget.festival.longitude, widget.festival.latitude)),
                  zoom: bp.zoom - 0.15,
                  pitch: bp.pitch,
                  bearing: bp.bearing,
                ),
                onMapCreated: _onFullScreenMapboxCreated,
                onCameraChangeListener: (ev) =>
                    _handleFullScreenZoomScale(ev.cameraState.zoom, bp.zoom - 0.15),
                onStyleLoadedListener: (_) {
                  if (_fsWoovStyleRequested && !_fsAnnotationsAttached && _mapboxMap != null) {
                    _fsAnnotationsAttached = true;
                    _attachFullScreenAnnotations(_mapboxMap!, bp);
                  }
                },
              );
            }),
          ),

          // Immersive Floating Back Button (only when opened as modal fullscreen)
          if (!widget.embedded)
            Positioned(
              top: 0,
              left: 14,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Material(
                    color: const Color(0xFF131124).withValues(alpha: 0.88),
                    shape: CircleBorder(
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.22),
                        width: 1.2,
                      ),
                    ),
                    elevation: 6,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Top-Right Location Hidden / Share Toggle
          Positioned(
            top: widget.embedded ? MediaQuery.paddingOf(context).top + 60 : 0,
            right: 12,
            child: SafeArea(
              top: !widget.embedded,
              bottom: false,
              child: Padding(
                padding: EdgeInsets.only(top: widget.embedded ? 0 : 8),
                child: AnimatedBuilder(
                  animation: widget.appState,
                  builder: (context, _) {
                    final sharing = widget.appState.isSharingLocationWithFriends;
                    return Material(
                      color: const Color(0xFF131124).withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(999),
                      elevation: 6,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          widget.appState.setLocationSharingWithFriends(!sharing);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: sharing
                                  ? const Color(0xFF00E5FF)
                                  : Colors.white.withValues(alpha: 0.25),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                sharing
                                    ? Icons.location_on_rounded
                                    : Icons.location_off_rounded,
                                size: 15,
                                color: sharing
                                    ? const Color(0xFF00E5FF)
                                    : Colors.white70,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                sharing ? 'Sharing' : 'Hidden',
                                style: TextStyle(
                                  color: sharing
                                      ? const Color(0xFF00E5FF)
                                      : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // Left-Side Collapsible Personal Pin Locations Rail (Tent, Car, Bike, Meetup)
          Positioned(
            top: widget.embedded ? MediaQuery.paddingOf(context).top + 60 : 66,
            left: 10,
            child: AnimatedBuilder(
              animation: widget.appState,
              builder: (context, _) {
                final personalPins = widget.appState.getPersonalPins(fest.id);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: const Color(0xFF131124).withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(999),
                      elevation: 6,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setState(() => _showPinRail = !_showPinRail),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFF00E5FF).withValues(alpha: 0.55),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 14,
                                color: Color(0xFF00E5FF),
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'Pins',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 5),
                              AnimatedRotation(
                                turns: _showPinRail ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                                child: const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CustomPaint(
                                    painter: _PinChevronPainter(color: Colors.white70),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ClipRect(
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topLeft,
                        child: AnimatedOpacity(
                          opacity: _showPinRail ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                          child: _showPinRail
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: PersonalPinType.values.map((type) {
                                      final existing = personalPins
                                          .where((p) => p.type == type)
                                          .firstOrNull;
                                      final isPinned = existing != null;
                                      final isSelected = _selectedPersonalPin?.type == type;
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: Material(
                                          color: const Color(0xFF131124).withValues(
                                            alpha: isSelected ? 0.96 : 0.86,
                                          ),
                                          borderRadius: BorderRadius.circular(12),
                                          elevation: 4,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(12),
                                            onTap: () async {
                                              if (existing != null) {
                                                setState(() {
                                                  _selectedPersonalPin = existing;
                                                  _selectedMapPin = null;
                                                  _selectedFriendPin = null;
                                                });
                                                _mapboxMap?.flyTo(
                                                  mbx.CameraOptions(
                                                    center: mbx.Point(
                                                      coordinates: mbx.Position(
                                                        existing.longitude,
                                                        existing.latitude,
                                                      ),
                                                    ),
                                                    zoom: 17.5,
                                                    pitch: 50.0,
                                                  ),
                                                  mbx.MapAnimationOptions(duration: 750),
                                                );
                                                return;
                                              }
                                              final saved = await widget.appState
                                                  .autoDetectAndPinSpot(
                                                festival: fest,
                                                type: type,
                                              );
                                              if (saved != null && mounted) {
                                                setState(() {
                                                  _selectedPersonalPin = saved;
                                                  _selectedMapPin = null;
                                                  _selectedFriendPin = null;
                                                });
                                                _mapboxMap?.flyTo(
                                                  mbx.CameraOptions(
                                                    center: mbx.Point(
                                                      coordinates: mbx.Position(
                                                        saved.longitude,
                                                        saved.latitude,
                                                      ),
                                                    ),
                                                    zoom: 17.5,
                                                    pitch: 50.0,
                                                  ),
                                                  mbx.MapAnimationOptions(duration: 750),
                                                );
                                              }
                                            },
                                            onLongPress: isPinned
                                                ? () {
                                                    widget.appState.removePersonalPin(
                                                      festivalId: fest.id,
                                                      type: type,
                                                    );
                                                    if (_selectedPersonalPin?.type == type) {
                                                      setState(() => _selectedPersonalPin = null);
                                                    }
                                                  }
                                                : null,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 7,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: isSelected
                                                      ? const Color(0xFF00E5FF)
                                                      : isPinned
                                                          ? type.color
                                                          : Colors.white.withValues(alpha: 0.22),
                                                  width: isSelected || isPinned ? 1.4 : 1.0,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    type.icon,
                                                    size: 15,
                                                    color: isPinned
                                                        ? type.color
                                                        : Colors.white70,
                                                  ),
                                                  const SizedBox(width: 7),
                                                  Text(
                                                    type.label,
                                                    style: TextStyle(
                                                      color: isPinned
                                                          ? Colors.white
                                                          : Colors.white70,
                                                      fontSize: 11.5,
                                                      fontWeight: isPinned
                                                          ? FontWeight.w700
                                                          : FontWeight.w600,
                                                    ),
                                                  ),
                                                  if (isPinned) ...[
                                                    const SizedBox(width: 6),
                                                    GestureDetector(
                                                      onTap: () {
                                                        widget.appState.removePersonalPin(
                                                          festivalId: fest.id,
                                                          type: type,
                                                        );
                                                        if (_selectedPersonalPin?.type == type) {
                                                          setState(() => _selectedPersonalPin = null);
                                                        }
                                                      },
                                                      child: Container(
                                                        padding: const EdgeInsets.all(2),
                                                        decoration: BoxDecoration(
                                                          color: Colors.white.withValues(alpha: 0.14),
                                                          shape: BoxShape.circle,
                                                        ),
                                                        child: const Icon(
                                                          Icons.close_rounded,
                                                          size: 12,
                                                          color: Colors.white70,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

                // Woov-style Floating Right Controls: "me" (My Location) & "event" (Festival Center)
                Positioned(
                  right: 12,
                  bottom: (_selectedMapPin != null ||
                          _selectedPersonalPin != null ||
                          _selectedFriendPin != null)
                      ? 214
                      : 92,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF131124).withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFF00E5FF).withValues(alpha: 0.45),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: _goToMyLocation,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _locatingMe
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF00E5FF),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.my_location_rounded,
                                        color: Color(0xFF00E5FF),
                                        size: 22,
                                      ),
                                const SizedBox(height: 2),
                                const Text(
                                  'me',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(height: 1, width: 36, color: Colors.white12),
                        InkWell(
                          onTap: () {
                            final bp = getFestivalSiteBlueprint(fest);
                            _mapboxMap?.flyTo(
                              mbx.CameraOptions(
                                center: mbx.Point(
                                  coordinates: mbx.Position(fest.longitude, fest.latitude),
                                ),
                                zoom: bp.zoom - 0.15,
                                pitch: bp.pitch,
                                bearing: bp.bearing,
                              ),
                              mbx.MapAnimationOptions(duration: 950),
                            );
                          },
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  color: Color(0xFFFF2E93),
                                  size: 22,
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'event',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Selected Pin Detail Card + Live Walking Directions in Fullscreen
                if (_selectedMapPin != null || _selectedPersonalPin != null || _selectedFriendPin != null)
                  Positioned(
                    bottom: 76,
                    left: 14,
                    right: 14,
                    child: Card(
                      color: const Color(0xFF131124).withValues(alpha: 0.96),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: _selectedMapPin?.category.color ??
                                      _selectedPersonalPin?.type.color ??
                                      _selectedFriendPin!.avatarColor,
                                  child: _selectedMapPin != null
                                      ? Icon(_selectedMapPin!.category.icon, color: Colors.white)
                                      : _selectedPersonalPin != null
                                          ? Icon(_selectedPersonalPin!.type.icon, color: Colors.white)
                                          : Text(
                                              _selectedFriendPin!.name.characters.first,
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                            ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _selectedMapPin?.title ??
                                            (_selectedPersonalPin != null
                                                ? '${_selectedPersonalPin!.type.label}: ${_selectedPersonalPin!.zoneLabel}'
                                                : 'Friend: ${_selectedFriendPin!.name}'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _selectedMapPin != null
                                            ? '${_selectedMapPin!.subtitle} • ${_selectedMapPin!.statusBadge}'
                                            : _selectedPersonalPin != null
                                                ? _selectedPersonalPin!.note
                                                : '${_selectedFriendPin!.sharedLocation}',
                                        style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                                  onPressed: () {
                                    _clearRoute();
                                    setState(() {
                                      _selectedMapPin = null;
                                      _selectedPersonalPin = null;
                                      _selectedFriendPin = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                            if (_selectedTargetPos != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.directions_walk_rounded,
                                      color: Color(0xFF00E5FF), size: 16),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _loadingRoute
                                          ? 'Calculating walking route...'
                                          : (_routeWalkMinutes != null && _routeDistanceMeters != null)
                                              ? '$_routeWalkMinutes min walk • ${_formatWalkDistance(_routeDistanceMeters!)} from ${_routeOriginLabel ?? "you"}'
                                              : 'Tap a route origin below',
                                      style: const TextStyle(
                                        color: Color(0xFF00E5FF),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _showRouteTo(
                                      _selectedTargetPos!,
                                      fromGateOverride: false,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: !_routeFromGate
                                            ? const Color(0xFF00E5FF)
                                            : Colors.white12,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'From Me',
                                        style: TextStyle(
                                          color: !_routeFromGate ? Colors.black : Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => _showRouteTo(
                                      _selectedTargetPos!,
                                      fromGateOverride: true,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: _routeFromGate
                                            ? const Color(0xFF00E5FF)
                                            : Colors.white12,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'From Gate',
                                        style: TextStyle(
                                          color: _routeFromGate ? Colors.black : Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                // Floating Quick-Jump Bottom Bar: Event, Water Spots, Garbage Disposal, Toilets, First Aid + Stages
                Positioned(
                  bottom: 24,
                  left: 12,
                  right: 12,
                  child: Builder(builder: (_) {
                    final bp = getFestivalSiteBlueprint(fest);
                    void focusPoi(MapPinCategory category) {
                      final match = bp.pois.where((p) => p.category == category);
                      if (match.isEmpty) return;
                      final poi = match.first;
                      final pos = _offsetMeters(fest.latitude, fest.longitude, poi.dx, poi.dy);
                      setState(() {
                        _selectedMapPin = MapPinPoint(
                          id: poi.id,
                          title: poi.title,
                          category: poi.category,
                          x: 0.5,
                          y: 0.5,
                          subtitle: poi.subtitle,
                        );
                        _selectedPersonalPin = null;
                        _selectedFriendPin = null;
                      });
                      _showRouteTo(pos);
                      _mapboxMap?.flyTo(
                        mbx.CameraOptions(
                          center: mbx.Point(coordinates: pos),
                          zoom: 17.8,
                          pitch: 46.0,
                          bearing: bp.bearing,
                        ),
                        mbx.MapAnimationOptions(duration: 900),
                      );
                    }

                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildQuickFocusPill(
                            iconData: Icons.festival_rounded,
                            label: 'Event',
                            onTap: () {
                              _mapboxMap?.flyTo(
                                mbx.CameraOptions(
                                  center: mbx.Point(
                                    coordinates: mbx.Position(fest.longitude, fest.latitude),
                                  ),
                                  zoom: bp.zoom - 0.15,
                                  pitch: bp.pitch,
                                  bearing: bp.bearing,
                                ),
                                mbx.MapAnimationOptions(duration: 1000),
                              );
                            },
                          ),
                          _buildQuickFocusPill(
                            iconData: Icons.water_drop_rounded,
                            label: 'Water Spots',
                            onTap: () => focusPoi(MapPinCategory.water),
                          ),
                          _buildQuickFocusPill(
                            iconData: Icons.delete_rounded,
                            label: 'Garbage Disposal',
                            onTap: () => focusPoi(MapPinCategory.recycling),
                          ),
                          _buildQuickFocusPill(
                            iconData: Icons.wc_rounded,
                            label: 'Toilets',
                            onTap: () => focusPoi(MapPinCategory.toilet),
                          ),
                          _buildQuickFocusPill(
                            iconData: Icons.medical_services_rounded,
                            label: 'First Aid',
                            onTap: () => focusPoi(MapPinCategory.firstAid),
                          ),
                          ...bp.structures.map((s) {
                            return _buildQuickFocusPill(
                              iconData: Icons.music_note_rounded,
                              label: s.label,
                              onTap: () {
                                final pos = _offsetMeters(fest.latitude, fest.longitude, s.dx, s.dy);
                                setState(() {
                                  _selectedMapPin = MapPinPoint(
                                    id: '${fest.id}_${s.label}',
                                    title: s.label,
                                    category: MapPinCategory.stage,
                                    x: 0.5,
                                    y: 0.5,
                                    subtitle: s.subtitle,
                                  );
                                  _selectedPersonalPin = null;
                                  _selectedFriendPin = null;
                                });
                                _showRouteTo(pos);
                                _mapboxMap?.flyTo(
                                  mbx.CameraOptions(
                                    center: mbx.Point(coordinates: pos),
                                    zoom: 17.6,
                                    pitch: 50.0,
                                    bearing: bp.bearing,
                                  ),
                                  mbx.MapAnimationOptions(duration: 1000),
                                );
                              },
                            );
                          }),
                        ],
                      ),
                    );
                  }),
                ),
        ],
      ),
    );
  }

  Widget _buildQuickFocusPill({
    required IconData iconData,
    required String label,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF131124).withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.5),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(iconData, size: 15, color: const Color(0xFF00E5FF)),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PinChevronPainter extends CustomPainter {
  const _PinChevronPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(size.width * 0.18, size.height * 0.35)
      ..lineTo(size.width * 0.50, size.height * 0.68)
      ..lineTo(size.width * 0.82, size.height * 0.35);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PinChevronPainter oldDelegate) =>
      oldDelegate.color != color;
}
