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
      city: 'Waalre',
      venueAddress: 'Waalre, Netherlands',
      distanceKm: 6,
      priceEur: 35.0,
      ticketsSoldInApp: 944,
      capacity: 1000,
      bannerImagePath: FigmaAssets.rockfestDataUri,
      genres: ['Music', 'Rock', 'Live Music'],
      howToGetThere:
          'Location · Waalre, Netherlands\nPublic transport · Trains and buses nearby\nFestival shuttle · Available from Eindhoven Station\nParking · Limited spaces available',
      publicTransportInfo: 'Trains and buses nearby',
      festivalTransportOffer:
          'Festival shuttle available from Eindhoven Station',
      organizerName: 'Waalre Music Group',
      primaryColor: Color(0xFFFFCC00),
      secondaryColor: Color(0xFFCB30E0),
      latitude: 51.3867,
      longitude: 5.4450,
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
      venueAddress: 'Delft, Netherlands',
      distanceKm: 42,
      priceEur: 25.0,
      ticketsSoldInApp: 750,
      capacity: 1000,
      bannerImagePath: FigmaAssets.artfestDataUri,
      genres: ['Arts', 'Creative', 'Sculpture'],
      howToGetThere:
          'Location · Delft, Netherlands\nPublic transport · NS Train to Delft Centraal\nBikes & walking · 5 min walk from station',
      publicTransportInfo: 'Delft Centraal station 5-min walk',
      festivalTransportOffer: 'Free guarded bicycle parking included',
      organizerName: 'Delft Arts Foundation',
      primaryColor: Color(0xFFFFCC00),
      secondaryColor: Color(0xFF00FFFF),
      latitude: 52.0116,
      longitude: 4.3571,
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
      venueAddress: 'Amsterdam, Netherlands',
      distanceKm: 110,
      priceEur: 25.0,
      ticketsSoldInApp: 1250,
      capacity: 1500,
      bannerImagePath: FigmaAssets.foodfestDataUri,
      genres: ['Food', 'Street Food', 'Culinary'],
      howToGetThere:
          'Location · Amsterdam, Netherlands\nPublic transport · Metro 52 or Tram 4\nBikes · Dedicated canal bike route',
      publicTransportInfo: 'Metro 52 stops directly at North Gate',
      festivalTransportOffer: 'City transit discount pass with ticket',
      organizerName: 'Amsterdam Culinary Beats',
      primaryColor: Color(0xFFFFCC00),
      secondaryColor: Color(0xFFFF2E93),
      latitude: 52.3676,
      longitude: 4.9041,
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
