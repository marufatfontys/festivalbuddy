import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mbx;
import '../models/festival_models.dart';
import '../services/app_state.dart';

const String kCustomFestivalMapboxStyleUri =
    'mapbox://styles/marufatfontys/cmwbaxrda008e01s82twlb0i7';

String _festivalMapStyleUri(Festival fest) =>
    fest.isNightFestival ? kCustomFestivalMapboxStyleUri : mbx.MapboxStyles.OUTDOORS;

double _festivalZoneZoom(double radiusMeters) {
  if (radiusMeters <= 250) return 16.7;
  if (radiusMeters <= 400) return 16.1;
  if (radiusMeters <= 600) return 15.5;
  if (radiusMeters <= 900) return 14.9;
  return 14.3;
}

mbx.Position _pinPositionInRadius(Festival fest, MapPinPoint pin) {
  const double earthMetersPerDegLat = 111320.0;
  final double latRad = fest.latitude * math.pi / 180.0;
  final double metersPerDegLng =
      earthMetersPerDegLat * math.cos(latRad).clamp(0.1, 1.0);
  // Keep pins neatly inside ~82% of the festival radius circle
  final double usableRadius = fest.areaRadiusMeters * 0.82;
  final double dxMeters = (pin.x - 0.5) * 2.0 * usableRadius;
  final double dyMeters = (0.5 - pin.y) * 2.0 * usableRadius;
  return mbx.Position(
    fest.longitude + (dxMeters / metersPerDegLng),
    fest.latitude + (dyMeters / earthMetersPerDegLat),
  );
}

mbx.Position _offsetMeters(
  double centerLat,
  double centerLng,
  double dxMeters,
  double dyMeters, {
  double rotationRad = 0.0,
}) {
  const double earthMetersPerDegLat = 111320.0;
  final double latRad = centerLat * math.pi / 180.0;
  final double metersPerDegLng =
      earthMetersPerDegLat * math.cos(latRad).clamp(0.1, 1.0);
  final double cosR = math.cos(rotationRad);
  final double sinR = math.sin(rotationRad);
  final double rx = dxMeters * cosR - dyMeters * sinR;
  final double ry = dxMeters * sinR + dyMeters * cosR;
  return mbx.Position(
    centerLng + (rx / metersPerDegLng),
    centerLat + (ry / earthMetersPerDegLat),
  );
}

List<mbx.Position> _orientedRect(
  double centerLat,
  double centerLng,
  double cx,
  double cy,
  double halfW,
  double halfH,
  double rot,
) {
  final p1 = _offsetMeters(centerLat, centerLng, cx - halfW, cy - halfH, rotationRad: rot);
  final p2 = _offsetMeters(centerLat, centerLng, cx + halfW, cy - halfH, rotationRad: rot);
  final p3 = _offsetMeters(centerLat, centerLng, cx + halfW, cy + halfH, rotationRad: rot);
  final p4 = _offsetMeters(centerLat, centerLng, cx - halfW, cy + halfH, rotationRad: rot);
  return [p1, p2, p3, p4, p1];
}

Future<void> _renderWoovFestivalZonesAnd3D(
  mbx.MapboxMap mapbox,
  Festival fest,
  mbx.PointAnnotationManager pointManager,
) async {
  final lat = fest.latitude;
  final lng = fest.longitude;
  final r = fest.areaRadiusMeters.clamp(200.0, 1200.0);
  final isNight = fest.isNightFestival;
  // Deterministic orientation per festival so each venue has a unique layout
  final rot = ((fest.id.hashCode.abs() % 8) - 4) * 0.14;

  final polyManager = await mapbox.annotations.createPolygonAnnotationManager();

  // 1. Custom-shaped Festival Grounds Perimeter (organic amphitheatre outline)
  final perimeterPts = <mbx.Position>[];
  const int segs = 36;
  for (int i = 0; i <= segs; i++) {
    final a = (i / segs) * 2 * math.pi;
    final wave = 1.0 + 0.12 * math.cos(2 * a) - 0.08 * math.sin(3 * a);
    final px = r * wave * math.cos(a);
    final py = r * 0.88 * wave * math.sin(a);
    perimeterPts.add(_offsetMeters(lat, lng, px, py, rotationRad: rot));
  }
  await polyManager.create(
    mbx.PolygonAnnotationOptions(
      geometry: mbx.Polygon(coordinates: [perimeterPts]),
      fillColor: (isNight
              ? const Color(0xFF14102A).withValues(alpha: 0.78)
              : const Color(0xFFE7D3A4).withValues(alpha: 0.78))
          .toARGB32(),
      fillOutlineColor: (isNight ? const Color(0xFF00E5FF) : fest.primaryColor)
          .toARGB32(),
    ),
  );

  // 2. Main Plaza / Arena (central gathering ground)
  await polyManager.create(
    mbx.PolygonAnnotationOptions(
      geometry: mbx.Polygon(coordinates: [
        _orientedRect(lat, lng, 0, r * 0.04, r * 0.44, r * 0.30, rot),
      ]),
      fillColor: (isNight
              ? const Color(0xFF231942).withValues(alpha: 0.82)
              : const Color(0xFFF3E5C0).withValues(alpha: 0.90))
          .toARGB32(),
      fillOutlineColor: fest.primaryColor.withValues(alpha: 0.65).toARGB32(),
    ),
  );

  // 3. VIP & Backstage Deck (bold brand accent)
  await polyManager.create(
    mbx.PolygonAnnotationOptions(
      geometry: mbx.Polygon(coordinates: [
        _orientedRect(lat, lng, r * 0.46, r * 0.28, r * 0.22, r * 0.18, rot),
      ]),
      fillColor: fest.secondaryColor.withValues(alpha: isNight ? 0.55 : 0.75).toARGB32(),
      fillOutlineColor: Colors.white.withValues(alpha: 0.85).toARGB32(),
    ),
  );

  // 4. Chill / Eco & Camping Lawn
  await polyManager.create(
    mbx.PolygonAnnotationOptions(
      geometry: mbx.Polygon(coordinates: [
        _orientedRect(lat, lng, -r * 0.44, r * 0.26, r * 0.22, r * 0.20, rot),
      ]),
      fillColor: (isNight
              ? const Color(0xFF065F46).withValues(alpha: 0.65)
              : const Color(0xFF34D399).withValues(alpha: 0.72))
          .toARGB32(),
      fillOutlineColor: const Color(0xFF10B981).toARGB32(),
    ),
  );

  // 5. Food & Drinks Alley
  await polyManager.create(
    mbx.PolygonAnnotationOptions(
      geometry: mbx.Polygon(coordinates: [
        _orientedRect(lat, lng, -r * 0.34, -r * 0.34, r * 0.26, r * 0.14, rot),
      ]),
      fillColor: (isNight
              ? const Color(0xFF92400E).withValues(alpha: 0.65)
              : const Color(0xFFF59E0B).withValues(alpha: 0.70))
          .toARGB32(),
      fillOutlineColor: const Color(0xFFFBBF24).toARGB32(),
    ),
  );

  // 6. Festival Internal Walking Paths
  try {
    final lineManager = await mapbox.annotations.createPolylineAnnotationManager();
    final entrancePos = _offsetMeters(lat, lng, 0, -r * 0.72, rotationRad: rot);
    final centerPos = _offsetMeters(lat, lng, 0, 0, rotationRad: rot);
    final stagePos = _offsetMeters(lat, lng, 0, r * 0.44, rotationRad: rot);
    final foodPos = _offsetMeters(lat, lng, -r * 0.34, -r * 0.34, rotationRad: rot);
    final vipPos = _offsetMeters(lat, lng, r * 0.46, r * 0.28, rotationRad: rot);
    final chillPos = _offsetMeters(lat, lng, -r * 0.44, r * 0.26, rotationRad: rot);

    final pathColor = (isNight ? const Color(0xFF94A3B8) : Colors.white).toARGB32();
    await lineManager.create(mbx.PolylineAnnotationOptions(
      geometry: mbx.LineString(coordinates: [entrancePos, centerPos, stagePos]),
      lineColor: pathColor,
      lineWidth: 4.5,
      lineOpacity: 0.85,
    ));
    await lineManager.create(mbx.PolylineAnnotationOptions(
      geometry: mbx.LineString(coordinates: [foodPos, centerPos, vipPos]),
      lineColor: pathColor,
      lineWidth: 3.5,
      lineOpacity: 0.8,
    ));
    await lineManager.create(mbx.PolylineAnnotationOptions(
      geometry: mbx.LineString(coordinates: [centerPos, chillPos]),
      lineColor: pathColor,
      lineWidth: 3.5,
      lineOpacity: 0.8,
    ));
  } catch (_) {}

  // 7. 3D Extruded Stages, Entrance Arch & Food Booths (Mapbox FillExtrusionLayer)
  try {
    List<List<double>> toGeoCoords(List<mbx.Position> pts) =>
        pts.map((p) => [p.lng.toDouble(), p.lat.toDouble()]).toList();

    final features = <Map<String, dynamic>>[
      // Main Stage 3D Structure
      {
        'type': 'Feature',
        'properties': {
          'height': 16.0,
          'color': '#${fest.primaryColor.toARGB32().toRadixString(16).substring(2)}',
        },
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            toGeoCoords(_orientedRect(lat, lng, 0, r * 0.46, r * 0.16, r * 0.08, rot)),
          ],
        },
      },
      // Second Stage / Tent 3D Structure
      {
        'type': 'Feature',
        'properties': {
          'height': 11.0,
          'color': '#${fest.secondaryColor.toARGB32().toRadixString(16).substring(2)}',
        },
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            toGeoCoords(_orientedRect(lat, lng, r * 0.46, r * 0.30, r * 0.09, r * 0.07, rot)),
          ],
        },
      },
      // Main Entrance Gatehouse
      {
        'type': 'Feature',
        'properties': {'height': 7.0, 'color': '#1E293B'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            toGeoCoords(_orientedRect(lat, lng, 0, -r * 0.72, r * 0.12, r * 0.04, rot)),
          ],
        },
      },
    ];

    // Row of 4 Food & Bar Booths along Food Alley
    for (int i = 0; i < 4; i++) {
      final bx = -r * 0.50 + i * (r * 0.11);
      features.add({
        'type': 'Feature',
        'properties': {'height': 4.5, 'color': '#78350F'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            toGeoCoords(_orientedRect(lat, lng, bx, -r * 0.34, r * 0.04, r * 0.035, rot)),
          ],
        },
      });
    }

    final srcId = 'fest_3d_src_${fest.id}';
    final layerId = 'fest_3d_layer_${fest.id}';
    await mapbox.style.addSource(mbx.GeoJsonSource(
      id: srcId,
      data: jsonEncode({'type': 'FeatureCollection', 'features': features}),
    ));
    await mapbox.style.addLayer(mbx.FillExtrusionLayer(
      id: layerId,
      sourceId: srcId,
      fillExtrusionOpacity: 0.92,
      fillExtrusionColorExpression: ['get', 'color'],
      fillExtrusionHeightExpression: ['get', 'height'],
      fillExtrusionBase: 0.0,
    ));
  } catch (_) {}

  // 8. Woov-style Bold Zone & Stage Pill Banners
  final banners = <(String, double, double, Color, Color)>[
    ('MAIN STAGE', 0, r * 0.56, const Color(0xFF111827), fest.primaryColor),
    ('MAIN ENTRANCE', 0, -r * 0.74, const Color(0xFF111827), const Color(0xFFFBBF24)),
    ('VIP DECK', r * 0.46, r * 0.40, fest.secondaryColor, Colors.white),
    ('FOOD ALLEY', -r * 0.34, -r * 0.46, const Color(0xFFB45309), const Color(0xFFFEF3C7)),
    ('CHILL & ECO', -r * 0.44, r * 0.38, const Color(0xFF047857), const Color(0xFFA7F3D0)),
  ];

  for (final (label, dx, dy, bg, border) in banners) {
    final bytes = await _generateZoneBannerPng(
      label: label,
      bgColor: bg,
      borderColor: border,
    );
    await pointManager.create(
      mbx.PointAnnotationOptions(
        geometry: mbx.Point(
          coordinates: _offsetMeters(lat, lng, dx, dy, rotationRad: rot),
        ),
        image: bytes,
        iconSize: 0.58,
      ),
    );
  }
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

Future<Uint8List> _generateZoneBannerPng({
  required String label,
  required Color bgColor,
  Color borderColor = Colors.white,
  Color textColor = Colors.white,
}) async {
  final tp = TextPainter(
    text: TextSpan(
      text: label.toUpperCase(),
      style: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.1,
        color: textColor,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final double w = (tp.width + 44).clamp(130.0, 380.0);
  const double h = 52.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h + 10));

  final rrect = RRect.fromRectAndRadius(
    Rect.fromLTWH(4, 3, w - 8, h - 6),
    const Radius.circular(14),
  );

  // Drop shadow
  canvas.drawRRect(
    rrect.shift(const Offset(0, 4)),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
  );

  // Pill background & crisp border
  canvas.drawRRect(rrect, Paint()..color = bgColor);
  canvas.drawRRect(
    rrect,
    Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0,
  );

  tp.paint(canvas, Offset((w - tp.width) / 2, (h - tp.height) / 2));

  final picture = recorder.endRecording();
  final img = await picture.toImage(w.toInt(), (h + 10).toInt());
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
  });

  final AppState appState;
  final Festival festival;
  final bool showFestivalSelector;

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

  void _onMapboxCreated(mbx.MapboxMap mapbox) async {
    _mapboxMap = mapbox;
    final lat = widget.festival.latitude;
    final lng = widget.festival.longitude;

    // Immediately focus on festival venue coordinates
    mapbox.setCamera(
      mbx.CameraOptions(
        center: mbx.Point(coordinates: mbx.Position(lng, lat)),
        zoom: 16.5,
        pitch: 58.0,
        bearing: -25.0,
      ),
    );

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

      // 1. Add clickable compact circular amenity icons + Woov-style 3D zones & banners
      _pointManager = await mapbox.annotations.createPointAnnotationManager();
      await _renderWoovFestivalZonesAnd3D(mapbox, widget.festival, _pointManager!);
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

      _annotationToMapPin.clear();
      for (final pin in widget.festival.effectiveMapPins) {
        final pos = _pinPositionInRadius(widget.festival, pin);
        final isStage = pin.category == MapPinCategory.stage;
        final iconBytes = await _generateIconMarkerPng(
          icon: pin.category.icon,
          color: pin.category.color,
          isStage: isStage,
        );

        final created = await _pointManager!.create(
          mbx.PointAnnotationOptions(
            geometry: mbx.Point(coordinates: pos),
            image: iconBytes,
            iconSize: 0.65,
            textField: isStage ? pin.title : null,
            textColor: (widget.festival.isNightFestival
                    ? Colors.white
                    : const Color(0xFF0F172A))
                .toARGB32(),
            textSize: 11.0,
            textOffset: const [0.0, 1.8],
          ),
        );
        _annotationToMapPin[created.id] = pin;
      }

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
                  child: mbx.MapWidget(
                    key: ValueKey('companion_mapbox_${widget.festival.id}_${widget.festival.isNightFestival}_${widget.festival.areaRadiusMeters}'),
                    styleUri: _festivalMapStyleUri(widget.festival),
                    viewport: mbx.CameraViewportState(
                      center: mbx.Point(coordinates: mbx.Position(widget.festival.longitude, widget.festival.latitude)),
                      zoom: _festivalZoneZoom(widget.festival.areaRadiusMeters),
                      pitch: 52.0,
                      bearing: -25.0,
                    ),
                    onMapCreated: _onMapboxCreated,
                  ),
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
                              widget.festival.isNightFestival
                                  ? Icons.nightlight_round
                                  : Icons.wb_sunny_rounded,
                              color: widget.festival.isNightFestival
                                  ? const Color(0xFF00E5FF)
                                  : const Color(0xFFFBBF24),
                              size: 14,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${widget.festival.name} • ${widget.festival.areaRadiusMeters.round()}m',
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
  });

  final AppState appState;
  final Festival festival;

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

  void _onFullScreenMapboxCreated(mbx.MapboxMap mapbox) async {
    _mapboxMap = mapbox;
    final lat = widget.festival.latitude;
    final lng = widget.festival.longitude;
    mapbox.setCamera(
      mbx.CameraOptions(
        center: mbx.Point(coordinates: mbx.Position(lng, lat)),
        zoom: 16.5,
        pitch: 58.0,
        bearing: -25.0,
      ),
    );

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
      _circleManager = await mapbox.annotations.createCircleAnnotationManager();

      _pointManager = await mapbox.annotations.createPointAnnotationManager();
      await _renderWoovFestivalZonesAnd3D(mapbox, widget.festival, _pointManager!);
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

      // 2. Add clickable vector icons for venue spots (stages show name, facilities are icon-only)
      _annotationToMapPin.clear();
      for (final pin in widget.festival.effectiveMapPins) {
        final pos = _pinPositionInRadius(widget.festival, pin);
        final isStage = pin.category == MapPinCategory.stage;
        final iconBytes = await _generateIconMarkerPng(
          icon: pin.category.icon,
          color: pin.category.color,
          isStage: isStage,
        );

        final created = await _pointManager!.create(
          mbx.PointAnnotationOptions(
            geometry: mbx.Point(coordinates: pos),
            image: iconBytes,
            iconSize: 0.70,
            textField: isStage ? pin.title : null,
            textColor: (widget.festival.isNightFestival
                    ? Colors.white
                    : const Color(0xFF0F172A))
                .toARGB32(),
            textSize: 11.5,
            textOffset: const [0.0, 1.8],
          ),
        );
        _annotationToMapPin[created.id] = pin;
      }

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
      appBar: AppBar(
        backgroundColor: const Color(0xFF131124),
        title: Text(
          '${fest.name} Venue Map',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFF161426),
            child: const Row(
              children: [
                Icon(Icons.pinch_rounded, color: Color(0xFF00E5FF), size: 16),
                SizedBox(width: 6),
                Text(
                  'Pinch or tap any icon for details',
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: mbx.MapWidget(
                    key: ValueKey('fullscreen_mapbox_${widget.festival.id}_${widget.festival.isNightFestival}_${widget.festival.areaRadiusMeters}'),
                    styleUri: _festivalMapStyleUri(widget.festival),
                    viewport: mbx.CameraViewportState(
                      center: mbx.Point(coordinates: mbx.Position(widget.festival.longitude, widget.festival.latitude)),
                      zoom: _festivalZoneZoom(widget.festival.areaRadiusMeters) - 0.3,
                      pitch: 42.0,
                      bearing: -15.0,
                    ),
                    onMapCreated: _onFullScreenMapboxCreated,
                  ),
                ),

                // Selected Pin Detail Card in Fullscreen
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
                      child: ListTile(
                        leading: CircleAvatar(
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
                        title: Text(
                          _selectedMapPin?.title ??
                              (_selectedPersonalPin != null
                                  ? '${_selectedPersonalPin!.type.label}: ${_selectedPersonalPin!.zoneLabel}'
                                  : 'Friend: ${_selectedFriendPin!.name}'),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        subtitle: Text(
                          _selectedMapPin != null
                              ? '${_selectedMapPin!.subtitle} • ${_selectedMapPin!.statusBadge}'
                              : _selectedPersonalPin != null
                                  ? '${_selectedPersonalPin!.note} • ${_selectedPersonalPin!.latitude.toStringAsFixed(4)}° N, ${_selectedPersonalPin!.longitude.toStringAsFixed(4)}° E'
                                  : '${_selectedFriendPin!.sharedLocation}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => setState(() {
                            _selectedMapPin = null;
                            _selectedPersonalPin = null;
                            _selectedFriendPin = null;
                          }),
                        ),
                      ),
                    ),
                  ),

                // Floating Quick-Jump Bottom Bar: Event, Water Spots, Garbage Disposal, Toilets, Parking + Stages
                Positioned(
                  bottom: 24,
                  left: 12,
                  right: 12,
                  child: SingleChildScrollView(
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
                                zoom: 15.6,
                                pitch: 42.0,
                                bearing: -15.0,
                              ),
                              mbx.MapAnimationOptions(duration: 1200),
                            );
                          },
                        ),
                        _buildQuickFocusPill(
                          iconData: Icons.water_drop_rounded,
                          label: 'Water Spots',
                          onTap: () {
                            final pin = fest.mapPins.firstWhere(
                              (p) => p.category == MapPinCategory.water,
                              orElse: () => fest.mapPins.first,
                            );
                            final pLat = fest.latitude + (pin.y - 0.5) * 0.005;
                            final pLng = fest.longitude + (pin.x - 0.5) * 0.007;
                            setState(() {
                              _selectedMapPin = pin;
                              _selectedPersonalPin = null;
                              _selectedFriendPin = null;
                            });
                            _mapboxMap?.flyTo(
                              mbx.CameraOptions(
                                center: mbx.Point(coordinates: mbx.Position(pLng, pLat)),
                                zoom: 17.8,
                                pitch: 52.0,
                                bearing: 0.0,
                              ),
                              mbx.MapAnimationOptions(duration: 1000),
                            );
                          },
                        ),
                        _buildQuickFocusPill(
                          iconData: Icons.delete_rounded,
                          label: 'Garbage Disposal',
                          onTap: () {
                            final pin = fest.mapPins.firstWhere(
                              (p) => p.category == MapPinCategory.recycling,
                              orElse: () => fest.mapPins.first,
                            );
                            final pLat = fest.latitude + (pin.y - 0.5) * 0.005;
                            final pLng = fest.longitude + (pin.x - 0.5) * 0.007;
                            setState(() {
                              _selectedMapPin = pin;
                              _selectedPersonalPin = null;
                              _selectedFriendPin = null;
                            });
                            _mapboxMap?.flyTo(
                              mbx.CameraOptions(
                                center: mbx.Point(coordinates: mbx.Position(pLng, pLat)),
                                zoom: 17.8,
                                pitch: 52.0,
                                bearing: 0.0,
                              ),
                              mbx.MapAnimationOptions(duration: 1000),
                            );
                          },
                        ),
                        _buildQuickFocusPill(
                          iconData: Icons.wc_rounded,
                          label: 'Toilets',
                          onTap: () {
                            final pin = fest.mapPins.firstWhere(
                              (p) => p.category == MapPinCategory.toilet,
                              orElse: () => fest.mapPins.first,
                            );
                            final pLat = fest.latitude + (pin.y - 0.5) * 0.005;
                            final pLng = fest.longitude + (pin.x - 0.5) * 0.007;
                            setState(() {
                              _selectedMapPin = pin;
                              _selectedPersonalPin = null;
                              _selectedFriendPin = null;
                            });
                            _mapboxMap?.flyTo(
                              mbx.CameraOptions(
                                center: mbx.Point(coordinates: mbx.Position(pLng, pLat)),
                                zoom: 17.8,
                                pitch: 52.0,
                                bearing: 0.0,
                              ),
                              mbx.MapAnimationOptions(duration: 1000),
                            );
                          },
                        ),
                        _buildQuickFocusPill(
                          iconData: Icons.local_parking_rounded,
                          label: 'Parking',
                          onTap: () {
                            final pin = fest.mapPins.firstWhere(
                              (p) => p.category == MapPinCategory.bikeParking,
                              orElse: () => fest.mapPins.first,
                            );
                            final pLat = fest.latitude + (pin.y - 0.5) * 0.005;
                            final pLng = fest.longitude + (pin.x - 0.5) * 0.007;
                            setState(() {
                              _selectedMapPin = pin;
                              _selectedPersonalPin = null;
                              _selectedFriendPin = null;
                            });
                            _mapboxMap?.flyTo(
                              mbx.CameraOptions(
                                center: mbx.Point(coordinates: mbx.Position(pLng, pLat)),
                                zoom: 17.8,
                                pitch: 52.0,
                                bearing: 0.0,
                              ),
                              mbx.MapAnimationOptions(duration: 1000),
                            );
                          },
                        ),
                        ...fest.mapPins.where((p) => p.category == MapPinCategory.stage).map((stage) {
                          return _buildQuickFocusPill(
                            iconData: Icons.music_note_rounded,
                            label: stage.title,
                            onTap: () {
                              final sLat = fest.latitude + (stage.y - 0.5) * 0.005;
                              final sLng = fest.longitude + (stage.x - 0.5) * 0.007;
                              setState(() {
                                _selectedMapPin = stage;
                                _selectedPersonalPin = null;
                                _selectedFriendPin = null;
                              });
                              _mapboxMap?.flyTo(
                                mbx.CameraOptions(
                                  center: mbx.Point(coordinates: mbx.Position(sLng, sLat)),
                                  zoom: 17.5,
                                  pitch: 62.0,
                                  bearing: 15.0,
                                ),
                                mbx.MapAnimationOptions(duration: 1200),
                              );
                            },
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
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
