import 'package:flutter/material.dart';
import '../models/festival_models.dart';
import '../theme/figma_assets.dart';

class SampleData {
  static const List<String> allGenres = [
    'Music',
    'Arts',
    'Food',
    'Electronic & Techno',
    'Indie & Alternative',
    'Pop & Dance',
    'Hip-Hop & R&B',
    'Acoustic & Folk',
    'World & Jazz',
  ];

  static final List<Festival> initialFestivals = [
    // 1. RockFest (from Figma design)
    const Festival(
      id: 'fest_rockfest',
      name: 'RockFest',
      tagline:
          'RockFest brings two unforgettable days of live music, great food, and festival energy. Discover new artists, enjoy the atmosphere, and make memories with your friends.',
      categoryLabel: 'Music',
      dates: '18-19 May',
      city: 'Eindhoven / Waalre',
      venueAddress: 'Genneper Parken, Anton Coolenlaan, Eindhoven',
      distanceKm: 6,
      priceEur: 35.0,
      ticketsSoldInApp: 944,
      capacity: 1000,
      bannerImagePath: FigmaAssets.rockfestDataUri,
      genres: ['Music', 'Rock', 'Live Music'],
      howToGetThere:
          'Location · Genneper Parken (Open Park Grounds), Anton Coolenlaan, Eindhoven / Waalre\nPublic transport · Bus 7, 17, or 407 from Eindhoven Centraal to Genneper Parken (10 mins)\nFestival shuttle · Free electric shuttle every 15 mins from Eindhoven Station\nBikes & Parking · Guarded bike hub at Main Entrance & P+R Gennep',
      publicTransportInfo: 'Bus 7 / 17 / 407 from Eindhoven Centraal to Genneper Parken',
      festivalTransportOffer:
          'Free electric festival shuttle every 15 mins from Eindhoven Station',
      organizerName: 'Waalre Music Group',
      primaryColor: Color(0xFFFFCC00),
      secondaryColor: Color(0xFFCB30E0),
      latitude: 51.4192,
      longitude: 5.4798,
      areaRadiusMeters: 210,
      isNightFestival: true,
      ecoCommitments: EcoCommitments(
        freeDrinkingWater: true,
        firstAidAndQuietZone: true,
        publicTransportIncluded: true,
        bicycleParking: true,
        reusableCupsOnly: true,
        recyclingStations: true,
        renewableEnergy: true,
        safeSpaceStewards: true,
        localEcoPartners: true,
        waterPointsCount: 10,
        firstAidStationsCount: 3,
        recyclingPointsCount: 20,
      ),
      lineup: [
        StageSlot(
          id: 'rf_1',
          artist: 'The Electric Hawks',
          stageName: 'Main Stage',
          dayLabel: 'Saturday',
          timeRange: '19:00 – 21:00',
          genre: 'Rock',
        ),
        StageSlot(
          id: 'rf_2',
          artist: 'Neon Thunder',
          stageName: 'Rock Arena',
          dayLabel: 'Sunday',
          timeRange: '21:00 – 23:00',
          genre: 'Rock',
        ),
      ],
      mapPins: [
        MapPinPoint(
          id: 'rf_pin_1',
          title: 'Main Water Point',
          category: MapPinCategory.water,
          x: 0.35,
          y: 0.45,
          subtitle: 'Unlimited free cold water refill',
        ),
        MapPinPoint(
          id: 'rf_pin_2',
          title: 'First Aid Tent',
          category: MapPinCategory.firstAid,
          x: 0.70,
          y: 0.25,
          subtitle: 'Medical care & sensory quiet space',
        ),
      ],
    ),

    // 2. ArtFest (from Figma design)
    const Festival(
      id: 'fest_artfest',
      name: 'ArtFest',
      tagline:
          'Visual arts, interactive sculptures, illuminated galleries & night market.',
      categoryLabel: 'Arts',
      dates: '24-25 June',
      city: 'Delft',
      venueAddress: 'Delftse Hout Park, Korftlaan, Delft',
      distanceKm: 42,
      priceEur: 25.0,
      ticketsSoldInApp: 750,
      capacity: 1000,
      bannerImagePath: FigmaAssets.artfestDataUri,
      genres: ['Arts', 'Creative', 'Sculpture'],
      howToGetThere:
          'Location · Delftse Hout Lakeside Park, Korftlaan, Delft\nPublic transport · NS Train to Delft Centraal, then Bus 60 or 62 to Delftse Hout (8 mins)\nBikes & walking · 10-min scenic canal cycle from Delft Centraal, free guarded bike park',
      publicTransportInfo: 'NS Train to Delft Centraal + Bus 60/62 to Delftse Hout',
      festivalTransportOffer: 'Free guarded bicycle parking at Park Entrance',
      organizerName: 'Delft Arts Foundation',
      primaryColor: Color(0xFF7C3AED),
      secondaryColor: Color(0xFF0EA5E9),
      latitude: 52.0178,
      longitude: 4.3845,
      areaRadiusMeters: 200,
      isNightFestival: false,
      ecoCommitments: EcoCommitments(
        freeDrinkingWater: true,
        firstAidAndQuietZone: true,
        publicTransportIncluded: true,
        bicycleParking: true,
        reusableCupsOnly: true,
        recyclingStations: true,
        renewableEnergy: true,
        safeSpaceStewards: true,
        localEcoPartners: true,
      ),
      lineup: [
        StageSlot(
          id: 'af_1',
          artist: 'Sculpt & Sound Live',
          stageName: 'Gallery Lawn',
          dayLabel: 'Saturday',
          timeRange: '16:00 – 18:00',
          genre: 'Arts',
        ),
      ],
      mapPins: [],
    ),

    // 3. FoodFest (from Figma design)
    const Festival(
      id: 'fest_foodfest',
      name: 'FoodFest',
      tagline:
          'Artisan street food trucks, world flavors & acoustic live sessions.',
      categoryLabel: 'Food',
      dates: '1-2-3 July',
      city: 'Amsterdam',
      venueAddress: 'Westerpark Event Lawn, Klönneplein, Amsterdam',
      distanceKm: 110,
      priceEur: 25.0,
      ticketsSoldInApp: 1250,
      capacity: 1500,
      bannerImagePath: FigmaAssets.foodfestDataUri,
      genres: ['Food', 'Street Food', 'Culinary'],
      howToGetThere:
          'Location · Westerpark / Westergas Event Lawn, Klönneplein, Amsterdam\nPublic transport · Bus 21 from Amsterdam Centraal (7 mins) or Tram 3 to Van Limburg Stirumplein\nBikes · Direct Haarlemmerweg bike lane with free bike racks at North Gate',
      publicTransportInfo: 'Bus 21 from Amsterdam Centraal stops at Westerpark North Gate',
      festivalTransportOffer: 'GVB city transit discount pass included with ticket',
      organizerName: 'Amsterdam Culinary Beats',
      primaryColor: Color(0xFFEA580C),
      secondaryColor: Color(0xFFE11D48),
      latitude: 52.3869,
      longitude: 4.8722,
      areaRadiusMeters: 190,
      isNightFestival: false,
      ecoCommitments: EcoCommitments(
        freeDrinkingWater: true,
        firstAidAndQuietZone: true,
        publicTransportIncluded: true,
        bicycleParking: true,
        reusableCupsOnly: true,
        recyclingStations: true,
        renewableEnergy: true,
        safeSpaceStewards: true,
        localEcoPartners: true,
      ),
      lineup: [
        StageSlot(
          id: 'ff_1',
          artist: 'Acoustic Flavors',
          stageName: 'Canal Stage',
          dayLabel: 'Friday',
          timeRange: '17:00 – 19:00',
          genre: 'Food',
        ),
      ],
      mapPins: [],
    ),

  ];
}
