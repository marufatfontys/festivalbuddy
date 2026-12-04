import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/festival_models.dart';
import 'festival_site_blueprints.dart';

String _hex(Color c) {
  final argb = c.toARGB32().toRadixString(16).padLeft(8, '0');
  return '#${argb.substring(2)}';
}

List<double> _toLngLat(double lat, double lng, double dx, double dy) {
  const double earthMetersPerDegLat = 111320.0;
  final double latRad = lat * math.pi / 180.0;
  final double metersPerDegLng =
      earthMetersPerDegLat * math.cos(latRad).clamp(0.1, 1.0);
  return [lng + (dx / metersPerDegLng), lat + (dy / earthMetersPerDegLat)];
}

List<List<double>> _ringLngLat(
  double lat,
  double lng,
  List<(double, double)> pts,
) {
  final out = pts.map((p) => _toLngLat(lat, lng, p.$1, p.$2)).toList();
  if (out.isNotEmpty &&
      (out.first[0] != out.last[0] || out.first[1] != out.last[1])) {
    out.add(out.first);
  }
  return out;
}

List<List<double>> _rectLngLat(
  double lat,
  double lng,
  double cx,
  double cy,
  double halfW,
  double halfH, {
  double rotDeg = 0,
}) {
  final r = rotDeg * math.pi / 180.0;
  final c = math.cos(r);
  final s = math.sin(r);
  final local = [
    (-halfW, -halfH),
    (halfW, -halfH),
    (halfW, halfH),
    (-halfW, halfH),
  ];
  final pts = local
      .map((p) => (cx + p.$1 * c - p.$2 * s, cy + p.$1 * s + p.$2 * c))
      .toList();
  return _ringLngLat(lat, lng, pts);
}

class _Palette {
  const _Palette({
    required this.land,
    required this.park,
    required this.wood,
    required this.water,
    required this.roadOuter,
    required this.roadInner,
    required this.building,
    required this.plazaBase,
    required this.plazaOutline,
    required this.walkwayOuter,
    required this.walkwayInner,
    required this.treeShadow,
    required this.treeOuter,
    required this.treeInner,
    required this.stallColor,
    required this.stallRoof,
  });

  final String land;
  final String park;
  final String wood;
  final String water;
  final String roadOuter;
  final String roadInner;
  final String building;
  final String plazaBase;
  final String plazaOutline;
  final String walkwayOuter;
  final String walkwayInner;
  final String treeShadow;
  final String treeOuter;
  final String treeInner;
  final String stallColor;
  final String stallRoof;
}

_Palette _paletteFor(FestivalSiteBlueprint bp) {
  if (bp.isNightTheme) {
    // Sleek Neon Night Festival (RockFest — Genneper Parken)
    return const _Palette(
      land: '#0D1021',
      park: '#132430',
      wood: '#0D1D28',
      water: '#071426',
      roadOuter: '#1C2240',
      roadInner: '#242B4F',
      building: '#181C34',
      plazaBase: '#1C1638',
      plazaOutline: '#4C1D95',
      walkwayOuter: '#2E2654',
      walkwayInner: '#433875',
      treeShadow: '#071017',
      treeOuter: '#134E4A',
      treeInner: '#2DD4BF',
      stallColor: '#4C1D95',
      stallRoof: '#7C3AED',
    );
  }
  if (bp.id.startsWith('beachfront_')) {
    // Warm Golden Sand & Sky-Blue Water (Woov Iron Drift King aesthetic)
    return const _Palette(
      land: '#F4C98B',
      park: '#E9B972',
      wood: '#7BC47F',
      water: '#77C6F7',
      roadOuter: '#D9A760',
      roadInner: '#9CA3AF',
      building: '#8B735B',
      plazaBase: '#E5DFD3',
      plazaOutline: '#C8BFB0',
      walkwayOuter: '#8B95A5',
      walkwayInner: '#CBD5E1',
      treeShadow: '#B98C4E',
      treeOuter: '#3F8F4D',
      treeInner: '#7AD085',
      stallColor: '#6D4C41',
      stallRoof: '#8D6E63',
    );
  }
  if (bp.id.startsWith('foodfest_')) {
    // Sunny Botanical Park & Warm Sand Plaza (Woov Reggae Land aesthetic)
    return const _Palette(
      land: '#58B957',
      park: '#43A047',
      wood: '#2E7D32',
      water: '#38B6E8',
      roadOuter: '#E5D3A1',
      roadInner: '#F6E8C3',
      building: '#C9B79C',
      plazaBase: '#E5CFA0',
      plazaOutline: '#D4B97E',
      walkwayOuter: '#D8C292',
      walkwayInner: '#F4E6C3',
      treeShadow: '#1F5C24',
      treeOuter: '#2E7D32',
      treeInner: '#69CF68',
      stallColor: '#795548',
      stallRoof: '#A16207',
    );
  }
  // Lush Emerald Park & Bright Turquoise Lake (Woov Stowaway / ArtFest aesthetic)
  return const _Palette(
    land: '#44B554',
    park: '#2EA043',
    wood: '#1F7A36',
    water: '#2AA9E0',
    roadOuter: '#A7E8B5',
    roadInner: '#D8F8DE',
    building: '#5271C4',
    plazaBase: '#7CE6A2',
    plazaOutline: '#49C978',
    walkwayOuter: '#A4F0BE',
    walkwayInner: '#E9FDF0',
    treeShadow: '#165B28',
    treeOuter: '#1E7A34',
    treeInner: '#56D16C',
    stallColor: '#784A2A',
    stallRoof: '#9A5B32',
  );
}

/// Generates a complete, clean, Woov-style Mapbox Studio Style Spec v8 JSON
/// tailored specifically to [fest] — zero neighborhood POI clutter, custom terrain
/// colors, opaque curved plazas, wide walkways, 3D extruded booth rows & stage decks,
/// and stylized tree clusters framing the festival grounds.
String buildWoovMapboxStyleJson(Festival fest, FestivalSiteBlueprint bp) {
  final lat = fest.latitude;
  final lng = fest.longitude;
  final pal = _paletteFor(bp);

  // 1. Opaque Festival Grounds Perimeter & Colored Sub-Zones GeoJSON
  final zoneFeatures = <Map<String, dynamic>>[
    {
      'type': 'Feature',
      'properties': {
        'fill': pal.plazaBase,
        'outline': pal.plazaOutline,
        'opacity': 0.96,
      },
      'geometry': {
        'type': 'Polygon',
        'coordinates': [_ringLngLat(lat, lng, bp.perimeterMeters)],
      },
    },
  ];
  for (final z in bp.zones) {
    zoneFeatures.add({
      'type': 'Feature',
      'properties': {
        'fill': _hex(z.fillColor),
        'outline': _hex(z.outlineColor),
        'opacity': bp.isNightTheme ? 0.86 : 0.92,
      },
      'geometry': {
        'type': 'Polygon',
        'coordinates': [_ringLngLat(lat, lng, z.offsetsMeters)],
      },
    });
  }

  // 2. Wide Illustrated Festival Walkways & Promenades GeoJSON
  final pathFeatures = bp.paths.map((p) {
    return {
      'type': 'Feature',
      'properties': {'width': p.width * 2.6},
      'geometry': {
        'type': 'LineString',
        'coordinates': p.pointsMeters
            .map((pt) => _toLngLat(lat, lng, pt.$1, pt.$2))
            .toList(),
      },
    };
  }).toList();

  // 3. 3D Extruded Stage Platforms + Rows of Wooden Food/Market Stalls (Woov architectural density!)
  final extrusionFeatures = <Map<String, dynamic>>[];
  for (final s in bp.structures) {
    if (s.kind == StructureKind.mainStage) {
      // Wide 3D stage base platform
      extrusionFeatures.add({
        'type': 'Feature',
        'properties': {'height': 7.5, 'color': '#1E293B'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [_rectLngLat(lat, lng, s.dx, s.dy + 4, 22, 10)],
        },
      });
      extrusionFeatures.add({
        'type': 'Feature',
        'properties': {'height': 10.5, 'color': _hex(s.accentColor)},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [_rectLngLat(lat, lng, s.dx, s.dy + 8, 19, 5)],
        },
      });
    } else if (s.kind == StructureKind.tentStage ||
        s.kind == StructureKind.pavilion) {
      extrusionFeatures.add({
        'type': 'Feature',
        'properties': {'height': 8.0, 'color': _hex(s.accentColor)},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [_rectLngLat(lat, lng, s.dx, s.dy + 2, 16, 11)],
        },
      });
    } else if (s.kind == StructureKind.booth) {
      // Row of 5 individual wooden food/market stalls (just like Woov Reggae Land!)
      for (int i = -2; i <= 2; i++) {
        extrusionFeatures.add({
          'type': 'Feature',
          'properties': {'height': 4.2, 'color': pal.stallColor},
          'geometry': {
            'type': 'Polygon',
            'coordinates': [
              _rectLngLat(lat, lng, s.dx + i * 11.5, s.dy - 6, 4.4, 3.6),
            ],
          },
        });
      }
      // Second parallel row of 3 bar/vendor stalls
      for (int i = -1; i <= 1; i++) {
        extrusionFeatures.add({
          'type': 'Feature',
          'properties': {'height': 3.8, 'color': pal.stallRoof},
          'geometry': {
            'type': 'Polygon',
            'coordinates': [
              _rectLngLat(lat, lng, s.dx + i * 12.0, s.dy + 10, 4.4, 3.4),
            ],
          },
        });
      }
    } else if (s.kind == StructureKind.entranceGate) {
      // Twin entrance ticket booths
      extrusionFeatures.add({
        'type': 'Feature',
        'properties': {'height': 5.0, 'color': '#1E293B'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [_rectLngLat(lat, lng, s.dx - 11, s.dy, 4.5, 3.5)],
        },
      });
      extrusionFeatures.add({
        'type': 'Feature',
        'properties': {'height': 5.0, 'color': '#1E293B'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [_rectLngLat(lat, lng, s.dx + 11, s.dy, 4.5, 3.5)],
        },
      });
    }
  }

  // 4. Stylized Park Tree Clusters framing the festival edges (Woov signature look!)
  final treeFeatures = <Map<String, dynamic>>[];
  final rng = math.Random(fest.id.hashCode ^ 0x5A3C);
  final perim = bp.perimeterMeters;
  for (int i = 0; i < perim.length - 1; i++) {
    final a = perim[i];
    final b = perim[i + 1];
    // Place clusters of 5-7 trees just outside/along each edge of the perimeter
    for (int t = 0; t < 6; t++) {
      final frac = (t + 0.2 + rng.nextDouble() * 0.6) / 6.0;
      final bx = a.$1 + (b.$1 - a.$1) * frac;
      final by = a.$2 + (b.$2 - a.$2) * frac;
      final push = 1.04 + rng.nextDouble() * 0.20;
      final tx = bx * push + (rng.nextDouble() - 0.5) * 14;
      final ty = by * push + (rng.nextDouble() - 0.5) * 14;
      treeFeatures.add({
        'type': 'Feature',
        'properties': {'r': 3.5 + rng.nextDouble() * 3.0},
        'geometry': {
          'type': 'Point',
          'coordinates': _toLngLat(lat, lng, tx, ty),
        },
      });
    }
  }

  // Full Mapbox Studio Style Spec v8 JSON
  final styleMap = <String, dynamic>{
    'version': 8,
    'name': '${fest.name} Woov Style',
    'sources': {
      'composite': {
        'type': 'vector',
        'url': 'mapbox://mapbox.mapbox-streets-v8',
      },
      'fb_zones': {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': zoneFeatures},
      },
      'fb_paths': {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': pathFeatures},
      },
      'fb_structures_3d': {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': extrusionFeatures},
      },
      'fb_trees': {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': treeFeatures},
      },
    },
    'glyphs': 'mapbox://fonts/mapbox/{fontstack}/{range}.pbf',
    'layers': [
      // Clean solid illustrated base terrain (NO neighborhood POIs, NO noisy street labels!)
      {
        'id': 'bg',
        'type': 'background',
        'paint': {'background-color': pal.land},
      },
      {
        'id': 'landuse-park',
        'type': 'fill',
        'source': 'composite',
        'source-layer': 'landuse',
        'filter': [
          'in',
          ['get', 'class'],
          ['literal', ['park', 'pitch', 'grass', 'scrub', 'cemetery']],
        ],
        'paint': {'fill-color': pal.park},
      },
      {
        'id': 'landuse-wood',
        'type': 'fill',
        'source': 'composite',
        'source-layer': 'landuse',
        'filter': [
          '==',
          ['get', 'class'],
          'wood',
        ],
        'paint': {'fill-color': pal.wood},
      },
      {
        'id': 'water',
        'type': 'fill',
        'source': 'composite',
        'source-layer': 'water',
        'paint': {'fill-color': pal.water},
      },
      {
        'id': 'waterway',
        'type': 'line',
        'source': 'composite',
        'source-layer': 'waterway',
        'paint': {
          'line-color': pal.water,
          'line-width': ['interpolate', ['linear'], ['zoom'], 12, 1.5, 16, 6],
        },
      },
      {
        'id': 'outer-roads-casing',
        'type': 'line',
        'source': 'composite',
        'source-layer': 'road',
        'filter': [
          'in',
          ['get', 'class'],
          ['literal', ['primary', 'secondary', 'tertiary', 'street', 'trunk', 'motorway']],
        ],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': pal.roadOuter,
          'line-width': ['interpolate', ['linear'], ['zoom'], 12, 2.5, 16, 9],
        },
      },
      {
        'id': 'outer-roads-fill',
        'type': 'line',
        'source': 'composite',
        'source-layer': 'road',
        'filter': [
          'in',
          ['get', 'class'],
          ['literal', ['primary', 'secondary', 'tertiary', 'street', 'trunk', 'motorway']],
        ],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': pal.roadInner,
          'line-width': ['interpolate', ['linear'], ['zoom'], 12, 1.5, 16, 6.5],
        },
      },
      {
        'id': 'outer-buildings',
        'type': 'fill',
        'source': 'composite',
        'source-layer': 'building',
        'minzoom': 14,
        'paint': {
          'fill-color': pal.building,
          'fill-opacity': 0.55,
        },
      },
      // --- FESTIVAL ILLUSTRATED TERRAIN (Opaque, seamless, zero harsh purple borders!) ---
      {
        'id': 'fb-zones-fill',
        'type': 'fill',
        'source': 'fb_zones',
        'paint': {
          'fill-color': ['get', 'fill'],
          'fill-opacity': ['get', 'opacity'],
        },
      },
      {
        'id': 'fb-zones-edge',
        'type': 'line',
        'source': 'fb_zones',
        'paint': {
          'line-color': ['get', 'outline'],
          'line-width': 1.5,
          'line-opacity': 0.55,
        },
      },
      // Wide curved promenades & internal walkways
      {
        'id': 'fb-paths-casing',
        'type': 'line',
        'source': 'fb_paths',
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': pal.walkwayOuter,
          'line-width': ['+', ['get', 'width'], 4.0],
        },
      },
      {
        'id': 'fb-paths-inner',
        'type': 'line',
        'source': 'fb_paths',
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': pal.walkwayInner,
          'line-width': ['get', 'width'],
        },
      },
      // 3D Extruded Stage Decks, Booth Rows & Entrance Gates (strictly BELOW icons!)
      {
        'id': 'fb-structures-3d',
        'type': 'fill-extrusion',
        'source': 'fb_structures_3d',
        'paint': {
          'fill-extrusion-color': ['get', 'color'],
          'fill-extrusion-height': ['get', 'height'],
          'fill-extrusion-base': 0,
          'fill-extrusion-opacity': 0.94,
        },
      },
      // Stylized Woov-style Tree Canopies framing the festival grounds
      {
        'id': 'fb-trees-shadow',
        'type': 'circle',
        'source': 'fb_trees',
        'paint': {
          'circle-color': pal.treeShadow,
          'circle-radius': ['+', ['get', 'r'], 1.2],
          'circle-translate': [2, 3],
          'circle-opacity': 0.45,
        },
      },
      {
        'id': 'fb-trees-outer',
        'type': 'circle',
        'source': 'fb_trees',
        'paint': {
          'circle-color': pal.treeOuter,
          'circle-radius': ['get', 'r'],
        },
      },
      {
        'id': 'fb-trees-highlight',
        'type': 'circle',
        'source': 'fb_trees',
        'paint': {
          'circle-color': pal.treeInner,
          'circle-radius': ['*', ['get', 'r'], 0.55],
          'circle-translate': [-1, -1],
        },
      },
    ],
  };

  return jsonEncode(styleMap);
}
