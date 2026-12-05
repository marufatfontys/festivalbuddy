import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/festival_models.dart';

class ZonePolygonSpec {
  const ZonePolygonSpec({
    required this.name,
    required this.offsetsMeters, // list of (dx, dy) in meters from festival center
    required this.fillColor,
    required this.outlineColor,
    this.fillAlpha = 0.52,
  });

  final String name;
  final List<(double, double)> offsetsMeters;
  final Color fillColor;
  final Color outlineColor;
  final double fillAlpha;
}

class PathSpec {
  const PathSpec({
    required this.pointsMeters,
    this.width = 4.0,
  });

  final List<(double, double)> pointsMeters;
  final double width;
}

enum StructureKind { mainStage, tentStage, pavilion, entranceGate, booth }

class StructureSpec {
  const StructureSpec({
    required this.label,
    required this.dx,
    required this.dy,
    required this.kind,
    required this.accentColor,
    this.bannerBg = const Color(0xFF111827),
    this.bannerText = Colors.white,
    this.subtitle = 'Live Festival Zone',
  });

  final String label;
  final double dx;
  final double dy;
  final StructureKind kind;
  final Color accentColor;
  final Color bannerBg;
  final Color bannerText;
  final String subtitle;
}

class SitePoiSpec {
  const SitePoiSpec({
    required this.id,
    required this.title,
    required this.category,
    required this.dx,
    required this.dy,
    required this.subtitle,
  });

  final String id;
  final String title;
  final MapPinCategory category;
  final double dx;
  final double dy;
  final String subtitle;
}

class FestivalSiteBlueprint {
  const FestivalSiteBlueprint({
    required this.id,
    required this.isNightTheme,
    required this.zoom,
    required this.pitch,
    required this.bearing,
    required this.radiusMeters,
    required this.perimeterMeters,
    required this.perimeterFill,
    required this.perimeterBorder,
    required this.zones,
    required this.paths,
    required this.pathColor,
    required this.structures,
    required this.pois,
  });

  final String id;
  final bool isNightTheme;
  final double zoom;
  final double pitch;
  final double bearing;
  final double radiusMeters;
  final List<(double, double)> perimeterMeters;
  final Color perimeterFill;
  final Color perimeterBorder;
  final List<ZonePolygonSpec> zones;
  final List<PathSpec> paths;
  final Color pathColor;
  final List<StructureSpec> structures;
  final List<SitePoiSpec> pois;
}

List<(double, double)> _ellipse(
  double cx,
  double cy,
  double rx,
  double ry, {
  int pts = 24,
  double rotDeg = 0,
}) {
  final r = rotDeg * math.pi / 180.0;
  final cosR = math.cos(r);
  final sinR = math.sin(r);
  final out = <(double, double)>[];
  for (int i = 0; i <= pts; i++) {
    final a = (i / pts) * 2 * math.pi;
    final lx = rx * math.cos(a);
    final ly = ry * math.sin(a);
    out.add((cx + lx * cosR - ly * sinR, cy + lx * sinR + ly * cosR));
  }
  return out;
}

List<(double, double)> _poly(List<(double, double)> pts) => [...pts, pts.first];

/// Returns a unique, realistic, park-fitted site blueprint for every published festival.
FestivalSiteBlueprint getFestivalSiteBlueprint(Festival fest) {
  final lowerId = fest.id.toLowerCase();
  final lowerName = fest.name.toLowerCase();

  // 1. ROCKFEST — Genneper Parken (True Night Amphitheatre Theme)
  if (lowerId.contains('rockfest') || lowerName.contains('rockfest')) {
    return FestivalSiteBlueprint(
      id: 'rockfest_amphitheatre',
      isNightTheme: true,
      zoom: 16.3,
      pitch: 44,
      bearing: -18,
      radiusMeters: 210,
      perimeterMeters: _poly([
        (-155, -135),
        (10, -175),
        (165, -110),
        (195, 35),
        (135, 160),
        (-35, 185),
        (-175, 125),
        (-195, -20),
      ]),
      perimeterFill: const Color(0xFF1A1038),
      perimeterBorder: const Color(0xFF00E5FF),
      zones: [
        // Main Amphitheatre Standing Bowl
        ZonePolygonSpec(
          name: 'Main Arena Bowl',
          offsetsMeters: _ellipse(0, 35, 105, 80, rotDeg: -8),
          fillColor: const Color(0xFF311B6E),
          outlineColor: const Color(0xFFFF2E93),
          fillAlpha: 0.62,
        ),
        // VIP Sunset Terrace (East)
        ZonePolygonSpec(
          name: 'VIP Rock Terrace',
          offsetsMeters: _poly([
            (92, -30),
            (168, -10),
            (158, 92),
            (88, 72),
          ]),
          fillColor: const Color(0xFFDB2777),
          outlineColor: const Color(0xFFFDE047),
          fillAlpha: 0.52,
        ),
        // Craft Beer & Rock Grub Court (West)
        ZonePolygonSpec(
          name: 'Rock Grub Alley',
          offsetsMeters: _poly([
            (-168, -68),
            (-86, -82),
            (-76, 28),
            (-158, 38),
          ]),
          fillColor: const Color(0xFFD97706),
          outlineColor: const Color(0xFFFBBF24),
          fillAlpha: 0.50,
        ),
        // Quiet & Eco Recovery Zone (NW)
        ZonePolygonSpec(
          name: 'Quiet Meadow',
          offsetsMeters: _ellipse(-110, 105, 58, 42, rotDeg: 20),
          fillColor: const Color(0xFF059669),
          outlineColor: const Color(0xFF34D399),
          fillAlpha: 0.50,
        ),
      ],
      paths: const [
        PathSpec(pointsMeters: [(5, -162), (0, -65), (0, 100)], width: 4.5),
        PathSpec(pointsMeters: [(-125, -25), (0, -35), (125, 30)], width: 3.5),
        PathSpec(pointsMeters: [(0, 40), (-110, 105)], width: 3.0),
      ],
      pathColor: const Color(0xFF94A3B8),
      structures: const [
        StructureSpec(
          label: 'MAIN ROCK STAGE',
          dx: 0,
          dy: 122,
          kind: StructureKind.mainStage,
          accentColor: Color(0xFFFF2E93),
          bannerBg: Color(0xFF140B29),
          subtitle: 'The Electric Hawks & headliners',
        ),
        StructureSpec(
          label: 'NEON THUNDER TENT',
          dx: 126,
          dy: 40,
          kind: StructureKind.tentStage,
          accentColor: Color(0xFF00E5FF),
          bannerBg: Color(0xFF0F172A),
          subtitle: 'Indoor synth & heavy rock arena',
        ),
        StructureSpec(
          label: 'MAIN ENTRANCE',
          dx: 6,
          dy: -158,
          kind: StructureKind.entranceGate,
          accentColor: Color(0xFFFBBF24),
          bannerBg: Color(0xFF1E1B4B),
          subtitle: 'QR Ticket Scan & Shuttle drop-off',
        ),
        StructureSpec(
          label: 'ROCK GRUB ALLEY',
          dx: -124,
          dy: -24,
          kind: StructureKind.booth,
          accentColor: Color(0xFFF59E0B),
          bannerBg: Color(0xFF78350F),
          subtitle: 'Burgers, vegan bowls & craft beer',
        ),
      ],
      pois: const [
        SitePoiSpec(id: 'rf_w1', title: 'Free Water Bar North', category: MapPinCategory.water, dx: -52, dy: 82, subtitle: 'Chilled tap water refills • No queue'),
        SitePoiSpec(id: 'rf_w2', title: 'Free Water Point East', category: MapPinCategory.water, dx: 76, dy: -22, subtitle: 'Reusable bottle & cup taps'),
        SitePoiSpec(id: 'rf_w3', title: 'Entrance Hydration Hub', category: MapPinCategory.water, dx: -44, dy: -110, subtitle: 'Fill up before entering the arena'),
        SitePoiSpec(id: 'rf_g1', title: 'Recycling & Cup Return #1', category: MapPinCategory.recycling, dx: -82, dy: -52, subtitle: 'Eco cup deposit & sorted bins'),
        SitePoiSpec(id: 'rf_g2', title: 'Recycling & Garbage #2', category: MapPinCategory.recycling, dx: 58, dy: 74, subtitle: 'Plastic, cans & general waste'),
        SitePoiSpec(id: 'rf_g3', title: 'Recycling & Garbage #3', category: MapPinCategory.recycling, dx: 64, dy: -88, subtitle: 'Sorted waste near VIP path'),
        SitePoiSpec(id: 'rf_g4', title: 'Exit Eco Drop-off #4', category: MapPinCategory.recycling, dx: 42, dy: -138, subtitle: 'Cup return & waste bins'),
        SitePoiSpec(id: 'rf_fa', title: 'First Aid & Earplug Tent', category: MapPinCategory.firstAid, dx: -108, dy: 96, subtitle: '24/7 medics & free hearing protection'),
        SitePoiSpec(id: 'rf_wc', title: 'Eco Toilets West', category: MapPinCategory.toilet, dx: -138, dy: 34, subtitle: 'Vacuum eco-toilets & washbasins'),
      ],
    );
  }

  // 2. ARTFEST — Delftse Hout (Daylight Lakeside Promenade Theme)
  if (lowerId.contains('artfest') || lowerName.contains('artfest')) {
    return FestivalSiteBlueprint(
      id: 'artfest_lakeside',
      isNightTheme: false,
      zoom: 16.3,
      pitch: 40,
      bearing: 16,
      radiusMeters: 200,
      perimeterMeters: _poly([
        (-165, -90),
        (-40, -155),
        (130, -130),
        (170, 10),
        (115, 145),
        (-30, 165),
        (-155, 85),
      ]),
      perimeterFill: const Color(0xFFD8F3DC),
      perimeterBorder: const Color(0xFF7C3AED),
      zones: [
        // Sculpture Meadow (Center-North)
        ZonePolygonSpec(
          name: 'Sculpture Meadow',
          offsetsMeters: _ellipse(-10, 50, 92, 62, rotDeg: 14),
          fillColor: const Color(0xFFC4B5FD),
          outlineColor: const Color(0xFF7C3AED),
          fillAlpha: 0.55,
        ),
        // Illuminated Gallery Pavilion (West)
        ZonePolygonSpec(
          name: 'Gallery Pavilion',
          offsetsMeters: _poly([
            (-145, -20),
            (-72, -35),
            (-65, 55),
            (-138, 65),
          ]),
          fillColor: const Color(0xFF38BDF8),
          outlineColor: const Color(0xFF0284C7),
          fillAlpha: 0.55,
        ),
        // Night & Artisan Market (South-East)
        ZonePolygonSpec(
          name: 'Artisan Market',
          offsetsMeters: _poly([
            (25, -125),
            (132, -98),
            (118, -22),
            (18, -42),
          ]),
          fillColor: const Color(0xFFF472B6),
          outlineColor: const Color(0xFFDB2777),
          fillAlpha: 0.52,
        ),
      ],
      paths: const [
        PathSpec(pointsMeters: [(-55, -142), (-10, -40), (10, 110)], width: 4.5),
        PathSpec(pointsMeters: [(-105, 15), (-10, 20), (110, 65)], width: 3.5),
        PathSpec(pointsMeters: [(-10, -40), (75, -75)], width: 3.5),
      ],
      pathColor: Colors.white,
      structures: const [
        StructureSpec(
          label: 'GALLERY PAVILION',
          dx: -104,
          dy: 18,
          kind: StructureKind.pavilion,
          accentColor: Color(0xFF7C3AED),
          bannerBg: Color(0xFF4C1D95),
          subtitle: 'Interactive light & projection art',
        ),
        StructureSpec(
          label: 'LAKE ACOUSTIC STAGE',
          dx: 92,
          dy: 84,
          kind: StructureKind.mainStage,
          accentColor: Color(0xFF0EA5E9),
          bannerBg: Color(0xFF0C4A6E),
          subtitle: 'Ambient & indie lakeside sets',
        ),
        StructureSpec(
          label: 'ARTISAN MARKET',
          dx: 74,
          dy: -78,
          kind: StructureKind.booth,
          accentColor: Color(0xFFEC4899),
          bannerBg: Color(0xFF831843),
          subtitle: 'Local prints, ceramics & street snacks',
        ),
        StructureSpec(
          label: 'PARK ENTRANCE',
          dx: -55,
          dy: -138,
          kind: StructureKind.entranceGate,
          accentColor: Color(0xFF10B981),
          bannerBg: Color(0xFF064E3B),
          subtitle: '5 min walk from Delft bike hub',
        ),
      ],
      pois: const [
        SitePoiSpec(id: 'af_w1', title: 'Water Fountain Plaza', category: MapPinCategory.water, dx: -14, dy: -20, subtitle: 'Free chilled Delft tap water'),
        SitePoiSpec(id: 'af_w2', title: 'Lakeside Water Tap', category: MapPinCategory.water, dx: 46, dy: 98, subtitle: 'Refill station near acoustic lawn'),
        SitePoiSpec(id: 'af_w3', title: 'Gallery Hydration Bar', category: MapPinCategory.water, dx: -70, dy: 82, subtitle: 'Free bottle refills'),
        SitePoiSpec(id: 'af_g1', title: 'Eco Recycling Hub #1', category: MapPinCategory.recycling, dx: 22, dy: -82, subtitle: 'Paper, cups & organic waste'),
        SitePoiSpec(id: 'af_g2', title: 'Eco Recycling Hub #2', category: MapPinCategory.recycling, dx: -56, dy: -66, subtitle: 'Zero-waste sorting station'),
        SitePoiSpec(id: 'af_g3', title: 'Sculpture Lawn Bins #3', category: MapPinCategory.recycling, dx: 44, dy: 24, subtitle: 'Sorted recycling & cup drop'),
        SitePoiSpec(id: 'af_g4', title: 'Market Exit Bins #4', category: MapPinCategory.recycling, dx: 120, dy: -36, subtitle: 'Compost & cup return'),
        SitePoiSpec(id: 'af_fa', title: 'First Aid & Info Desk', category: MapPinCategory.firstAid, dx: -112, dy: -74, subtitle: 'Medical aid & lost-and-found'),
        SitePoiSpec(id: 'af_wc', title: 'Park Toilets North', category: MapPinCategory.toilet, dx: -28, dy: 128, subtitle: 'Accessible & family restrooms'),
      ],
    );
  }

  // 3. FOODFEST — Westerpark Amsterdam (Daylight Boulevard & Picnic Grounds)
  if (lowerId.contains('foodfest') || lowerName.contains('foodfest')) {
    return FestivalSiteBlueprint(
      id: 'foodfest_westerpark',
      isNightTheme: false,
      zoom: 16.4,
      pitch: 42,
      bearing: -10,
      radiusMeters: 190,
      perimeterMeters: _poly([
        (-180, -75),
        (170, -90),
        (185, 55),
        (75, 130),
        (-145, 115),
      ]),
      perimeterFill: const Color(0xFFFEF3C7),
      perimeterBorder: const Color(0xFFEA580C),
      zones: [
        // Artisan Food Truck Boulevard (long horizontal strip)
        ZonePolygonSpec(
          name: 'Food Truck Boulevard',
          offsetsMeters: _poly([
            (-145, -52),
            (135, -60),
            (138, 12),
            (-142, 18),
          ]),
          fillColor: const Color(0xFFF59E0B),
          outlineColor: const Color(0xFFB45309),
          fillAlpha: 0.56,
        ),
        // Picnic Meadow (North-West)
        ZonePolygonSpec(
          name: 'Picnic Meadow',
          offsetsMeters: _ellipse(-75, 72, 74, 42, rotDeg: -6),
          fillColor: const Color(0xFF4ADE80),
          outlineColor: const Color(0xFF15803D),
          fillAlpha: 0.58,
        ),
        // Craft Drinks Garden (North-East)
        ZonePolygonSpec(
          name: 'Craft Garden',
          offsetsMeters: _ellipse(96, 66, 62, 42, rotDeg: 10),
          fillColor: const Color(0xFFFB7185),
          outlineColor: const Color(0xFFBE123C),
          fillAlpha: 0.54,
        ),
      ],
      paths: const [
        PathSpec(pointsMeters: [(-165, -20), (0, -22), (165, -26)], width: 5.0),
        PathSpec(pointsMeters: [(0, -82), (0, 108)], width: 4.0),
      ],
      pathColor: Colors.white,
      structures: const [
        StructureSpec(
          label: 'WORLD FOOD TRUCKS',
          dx: -68,
          dy: -20,
          kind: StructureKind.booth,
          accentColor: Color(0xFFEA580C),
          bannerBg: Color(0xFF7C2D12),
          subtitle: '40+ artisan trucks & street cuisines',
        ),
        StructureSpec(
          label: 'CANAL ACOUSTIC STAGE',
          dx: 102,
          dy: 72,
          kind: StructureKind.mainStage,
          accentColor: Color(0xFFE11D48),
          bannerBg: Color(0xFF881337),
          subtitle: 'Live acoustic jazz & world sessions',
        ),
        StructureSpec(
          label: 'CHEF DEMO TENT',
          dx: 74,
          dy: -24,
          kind: StructureKind.tentStage,
          accentColor: Color(0xFFD97706),
          bannerBg: Color(0xFF78350F),
          subtitle: 'Live tastings & zero-waste cooking',
        ),
        StructureSpec(
          label: 'NORTH GATE ENTRANCE',
          dx: 0,
          dy: -84,
          kind: StructureKind.entranceGate,
          accentColor: Color(0xFF16A34A),
          bannerBg: Color(0xFF14532D),
          subtitle: 'Metro 52 & Westerpark bike gate',
        ),
      ],
      pois: const [
        SitePoiSpec(id: 'ff_w1', title: 'Free Chilled Water #1', category: MapPinCategory.water, dx: -135, dy: 28, subtitle: 'Free sparkling & still water taps'),
        SitePoiSpec(id: 'ff_w2', title: 'Picnic Lawn Water #2', category: MapPinCategory.water, dx: -24, dy: 78, subtitle: 'Refill your bottle for free'),
        SitePoiSpec(id: 'ff_w3', title: 'East Garden Water #3', category: MapPinCategory.water, dx: 148, dy: 14, subtitle: 'Free hydration bar'),
        SitePoiSpec(id: 'ff_g1', title: 'Compost & Plate Return #1', category: MapPinCategory.recycling, dx: -115, dy: -62, subtitle: '100% compostable trays & cup return'),
        SitePoiSpec(id: 'ff_g2', title: 'Boulevard Eco Bins #2', category: MapPinCategory.recycling, dx: 12, dy: 26, subtitle: 'Organic, plastic & reusable cups'),
        SitePoiSpec(id: 'ff_g3', title: 'Garden Recycling #3', category: MapPinCategory.recycling, dx: 122, dy: -66, subtitle: 'Sorted waste & glass return'),
        SitePoiSpec(id: 'ff_g4', title: 'Picnic Exit Bins #4', category: MapPinCategory.recycling, dx: -82, dy: 102, subtitle: 'Zero-litter park collection point'),
        SitePoiSpec(id: 'ff_fa', title: 'First Aid & Allergy Desk', category: MapPinCategory.firstAid, dx: 44, dy: 82, subtitle: 'Medics & food allergy assistance'),
        SitePoiSpec(id: 'ff_wc', title: 'Westerpark Toilets', category: MapPinCategory.toilet, dx: -158, dy: -56, subtitle: 'Clean flush toilets & handwash'),
      ],
    );
  }

  // 4. UNIQUE TEMPLATES FOR OTHER PUBLISHED / ORGANIZER EVENTS (3 distinct shapes!)
  final variant = fest.id.hashCode.abs() % 3;
  if (variant == 0) {
    // Beachfront / Lakeside Festival Layout (e.g. IJzeren Man Vught)
    return FestivalSiteBlueprint(
      id: 'beachfront_${fest.id}',
      isNightTheme: fest.isNightFestival,
      zoom: 16.3,
      pitch: 42,
      bearing: 22,
      radiusMeters: 195,
      perimeterMeters: _poly([
        (-160, -95),
        (20, -145),
        (165, -70),
        (150, 95),
        (-15, 150),
        (-155, 70),
      ]),
      perimeterFill: fest.isNightFestival ? const Color(0xFF0F172A) : const Color(0xFFFDE68A),
      perimeterBorder: const Color(0xFF06B6D4),
      zones: [
        ZonePolygonSpec(
          name: 'Beach Stage Sands',
          offsetsMeters: _ellipse(35, 50, 88, 56, rotDeg: -14),
          fillColor: const Color(0xFF06B6D4),
          outlineColor: Colors.white,
          fillAlpha: 0.45,
        ),
        ZonePolygonSpec(
          name: 'Sunset Bar Deck',
          offsetsMeters: _poly([(-132, -40), (-55, -55), (-48, 45), (-128, 52)]),
          fillColor: fest.secondaryColor,
          outlineColor: Colors.white,
          fillAlpha: 0.52,
        ),
      ],
      paths: const [
        PathSpec(pointsMeters: [(-10, -135), (0, -20), (35, 65)], width: 4.5),
        PathSpec(pointsMeters: [(-90, 0), (0, -20), (115, -20)], width: 3.5),
      ],
      pathColor: Colors.white,
      structures: [
        StructureSpec(
          label: '${fest.name.toUpperCase()} MAIN STAGE',
          dx: 42,
          dy: 84,
          kind: StructureKind.mainStage,
          accentColor: fest.primaryColor,
          bannerBg: const Color(0xFF0F172A),
        ),
        StructureSpec(
          label: 'SUNSET LOUNGE',
          dx: -92,
          dy: 6,
          kind: StructureKind.pavilion,
          accentColor: fest.secondaryColor,
          bannerBg: const Color(0xFF3B0764),
        ),
        const StructureSpec(
          label: 'MAIN GATE',
          dx: -10,
          dy: -132,
          kind: StructureKind.entranceGate,
          accentColor: Color(0xFFFBBF24),
          bannerBg: Color(0xFF1E293B),
        ),
      ],
      pois: [
        SitePoiSpec(id: '${fest.id}_w1', title: 'Beach Water Bar #1', category: MapPinCategory.water, dx: -32, dy: 48, subtitle: 'Free chilled water refill'),
        SitePoiSpec(id: '${fest.id}_w2', title: 'East Shore Water #2', category: MapPinCategory.water, dx: 112, dy: -22, subtitle: 'Free bottle & cup refills'),
        SitePoiSpec(id: '${fest.id}_g1', title: 'Beach Eco Bins #1', category: MapPinCategory.recycling, dx: 64, dy: -72, subtitle: 'Keep the shore clean • Cup return'),
        SitePoiSpec(id: '${fest.id}_g2', title: 'Lounge Recycling #2', category: MapPinCategory.recycling, dx: -86, dy: -76, subtitle: 'Sorted waste & recycling'),
        SitePoiSpec(id: '${fest.id}_g3', title: 'Stage Side Bins #3', category: MapPinCategory.recycling, dx: -18, dy: 112, subtitle: 'Cup return & general waste'),
        SitePoiSpec(id: '${fest.id}_fa', title: 'Lifeguard & First Aid', category: MapPinCategory.firstAid, dx: 118, dy: 52, subtitle: 'Certified medical team'),
        SitePoiSpec(id: '${fest.id}_wc', title: 'Beach Restrooms', category: MapPinCategory.toilet, dx: -128, dy: 72, subtitle: 'Eco toilets & showers'),
      ],
    );
  } else if (variant == 1) {
    // Forest Park Clearing Layout (e.g. Stadswandelpark)
    return FestivalSiteBlueprint(
      id: 'forest_${fest.id}',
      isNightTheme: fest.isNightFestival,
      zoom: 16.4,
      pitch: 42,
      bearing: -28,
      radiusMeters: 175,
      perimeterMeters: _ellipse(0, 0, 165, 145, pts: 28, rotDeg: 18),
      perimeterFill: fest.isNightFestival ? const Color(0xFF13221F) : const Color(0xFFBBF7D0),
      perimeterBorder: const Color(0xFF10B981),
      zones: [
        ZonePolygonSpec(
          name: 'Forest Arena',
          offsetsMeters: _ellipse(-12, 32, 82, 60, rotDeg: 8),
          fillColor: fest.primaryColor,
          outlineColor: Colors.white,
          fillAlpha: 0.45,
        ),
        ZonePolygonSpec(
          name: 'Woodland Food Grove',
          offsetsMeters: _ellipse(82, -48, 56, 40, rotDeg: -22),
          fillColor: const Color(0xFFF59E0B),
          outlineColor: const Color(0xFFFEF08A),
          fillAlpha: 0.55,
        ),
      ],
      paths: const [
        PathSpec(pointsMeters: [(-75, -118), (-12, -15), (-12, 88)], width: 4.5),
        PathSpec(pointsMeters: [(-12, -15), (82, -48)], width: 3.5),
      ],
      pathColor: Colors.white,
      structures: [
        StructureSpec(
          label: '${fest.name.toUpperCase()} STAGE',
          dx: -14,
          dy: 96,
          kind: StructureKind.mainStage,
          accentColor: fest.primaryColor,
          bannerBg: const Color(0xFF064E3B),
        ),
        const StructureSpec(
          label: 'FOOD GROVE',
          dx: 84,
          dy: -48,
          kind: StructureKind.booth,
          accentColor: Color(0xFFF59E0B),
          bannerBg: Color(0xFF78350F),
        ),
        const StructureSpec(
          label: 'PARK GATE',
          dx: -76,
          dy: -116,
          kind: StructureKind.entranceGate,
          accentColor: Color(0xFF10B981),
          bannerBg: Color(0xFF0F172A),
        ),
      ],
      pois: [
        SitePoiSpec(id: '${fest.id}_w1', title: 'Forest Water Spring #1', category: MapPinCategory.water, dx: -82, dy: 28, subtitle: 'Free chilled water station'),
        SitePoiSpec(id: '${fest.id}_w2', title: 'Grove Water Tap #2', category: MapPinCategory.water, dx: 44, dy: 26, subtitle: 'Reusable bottle refills'),
        SitePoiSpec(id: '${fest.id}_g1', title: 'Woodland Recycling #1', category: MapPinCategory.recycling, dx: 18, dy: -64, subtitle: 'Sorted eco bins'),
        SitePoiSpec(id: '${fest.id}_g2', title: 'Stage Eco Bins #2', category: MapPinCategory.recycling, dx: 54, dy: 82, subtitle: 'Cup return & recycling'),
        SitePoiSpec(id: '${fest.id}_g3', title: 'Gate Waste Drop #3', category: MapPinCategory.recycling, dx: -36, dy: -96, subtitle: 'General & recyclable waste'),
        SitePoiSpec(id: '${fest.id}_fa', title: 'First Aid Clearing', category: MapPinCategory.firstAid, dx: -102, dy: -32, subtitle: 'On-site medical station'),
        SitePoiSpec(id: '${fest.id}_wc', title: 'Eco Toilets', category: MapPinCategory.toilet, dx: 102, dy: 34, subtitle: 'Composting eco restrooms'),
      ],
    );
  }

  // Urban Park Plaza Layout (e.g. Philips de Jongh Park)
  return FestivalSiteBlueprint(
    id: 'plaza_${fest.id}',
    isNightTheme: fest.isNightFestival,
    zoom: 16.3,
    pitch: 44,
    bearing: 8,
    radiusMeters: 195,
    perimeterMeters: _poly([
      (-145, -135),
      (140, -125),
      (175, 40),
      (90, 155),
      (-125, 145),
      (-170, 15),
    ]),
    perimeterFill: fest.isNightFestival ? const Color(0xFF1E1B4B) : const Color(0xFFE0E7FF),
    perimeterBorder: fest.primaryColor,
    zones: [
      ZonePolygonSpec(
        name: 'Central Sound Plaza',
        offsetsMeters: _poly([(-85, -45), (85, -45), (95, 78), (-95, 78)]),
        fillColor: fest.primaryColor,
        outlineColor: const Color(0xFF00E5FF),
        fillAlpha: 0.42,
      ),
      ZonePolygonSpec(
        name: 'VIP Lounge',
        offsetsMeters: _ellipse(-118, 62, 46, 54, rotDeg: 10),
        fillColor: fest.secondaryColor,
        outlineColor: Colors.white,
        fillAlpha: 0.55,
      ),
    ],
    paths: const [
      PathSpec(pointsMeters: [(0, -128), (0, 108)], width: 4.5),
      PathSpec(pointsMeters: [(-125, 22), (128, 22)], width: 3.5),
    ],
    pathColor: Colors.white,
    structures: [
      StructureSpec(
        label: '${fest.name.toUpperCase()} ARENA',
        dx: 0,
        dy: 110,
        kind: StructureKind.mainStage,
        accentColor: fest.primaryColor,
        bannerBg: const Color(0xFF111827),
      ),
      StructureSpec(
        label: 'VIP TERRACE',
        dx: -118,
        dy: 64,
        kind: StructureKind.tentStage,
        accentColor: fest.secondaryColor,
        bannerBg: const Color(0xFF4C1D95),
      ),
      const StructureSpec(
        label: 'STREET FOOD ROW',
        dx: 112,
        dy: -28,
        kind: StructureKind.booth,
        accentColor: Color(0xFFF59E0B),
        bannerBg: Color(0xFF78350F),
      ),
      const StructureSpec(
        label: 'MAIN ENTRANCE',
        dx: 0,
        dy: -124,
        kind: StructureKind.entranceGate,
        accentColor: Color(0xFF00E5FF),
        bannerBg: Color(0xFF0F172A),
      ),
    ],
    pois: [
      SitePoiSpec(id: '${fest.id}_w1', title: 'Plaza Water Bar #1', category: MapPinCategory.water, dx: -56, dy: -66, subtitle: 'Free chilled water refills'),
      SitePoiSpec(id: '${fest.id}_w2', title: 'East Water Point #2', category: MapPinCategory.water, dx: 82, dy: 72, subtitle: 'Zero-queue drinking taps'),
      SitePoiSpec(id: '${fest.id}_g1', title: 'Eco Recycling #1', category: MapPinCategory.recycling, dx: 64, dy: -74, subtitle: 'Cups, plastic & general waste'),
      SitePoiSpec(id: '${fest.id}_g2', title: 'Plaza Bins #2', category: MapPinCategory.recycling, dx: -68, dy: 28, subtitle: 'Sorted recycling station'),
      SitePoiSpec(id: '${fest.id}_g3', title: 'Food Row Bins #3', category: MapPinCategory.recycling, dx: 124, dy: 34, subtitle: 'Compost & cup return'),
      SitePoiSpec(id: '${fest.id}_fa', title: 'First Aid Point', category: MapPinCategory.firstAid, dx: -112, dy: -62, subtitle: '24/7 certified medics'),
      SitePoiSpec(id: '${fest.id}_wc', title: 'Festival Restrooms', category: MapPinCategory.toilet, dx: 118, dy: 102, subtitle: 'Clean festival toilets'),
    ],
  );
}
