import '../models/festival_models.dart';

/// Two-level Dutch festival category taxonomy used across Discover Filters
/// and Organizer/Admin festival creation.
class FestivalCategories {
  FestivalCategories._();

  static const String allTypes = 'All Types';

  static const Map<String, List<String>> taxonomy = {
    'Music': [
      'Electronic / Techno',
      'Pop & Multi-Genre',
      'Rock & Indie',
      'Hardstyle / Hardcore',
      'Hip-Hop & R&B',
      'Jazz & World',
    ],
    'Arts & Culture': [
      'Light Art & Visuals',
      'Theatre & Dance',
      'Sculpture & Street Art',
      'Film & Media',
      'Design & Markets',
    ],
    'Food & Drink': [
      'Street Food & Trucks',
      'Craft Beer & Wine',
      'Culinary & Tasting',
      'Vegan & Plant-Based',
      'Night Markets',
    ],
    'Cultural & Street': [
      "King's Day & National",
      'Carnival & Parades',
      'Pride & Community',
      'Heritage & Folklore',
      'Free City Fests',
    ],
    'Wellness & Nature': [
      'Yoga & Mindfulness',
      'Eco & Sustainability',
      'Outdoor & Camping',
      'Holistic Retreats',
    ],
    'Family & Kids': [
      'All-Ages Park Fests',
      'Kids Workshops',
      'Daytime & Picnic',
      'Storytelling & Magic',
    ],
  };

  static List<String> get mainCategories => taxonomy.keys.toList(growable: false);

  static List<String> subCategoriesFor(String? mainCategory) =>
      mainCategory == null ? const [] : (taxonomy[mainCategory] ?? const []);

  /// Flat list of all sub-categories (useful for Create/Edit dropdowns).
  static List<String> get allSubCategories =>
      taxonomy.values.expand((list) => list).toList(growable: false);

  /// Keyword aliases so existing festivals (e.g. RockFest, ArtFest, FoodFest,
  /// Electronic & Techno, World & Jazz) match cleanly without DB migration.
  static const Map<String, List<String>> _mainKeywords = {
    'Music': [
      'music', 'electronic', 'techno', 'house', 'pop', 'rock', 'metal', 'indie',
      'hardstyle', 'hardcore', 'hip-hop', 'hip hop', 'urban', 'r&b', 'jazz',
      'soul', 'world', 'live music', 'dj', 'concert', 'edm', 'trance',
    ],
    'Arts & Culture': [
      'art', 'arts', 'culture', 'sculpture', 'light', 'glow', 'theatre',
      'theater', 'dance', 'film', 'media', 'design', 'gallery', 'creative',
      'exhibition', 'street art',
    ],
    'Food & Drink': [
      'food', 'drink', 'street food', 'truck', 'culinary', 'beer', 'wine',
      'tasting', 'vegan', 'plant', 'market', 'gastro', 'coffee',
    ],
    'Cultural & Street': [
      'cultural', 'street', 'king', 'koningsdag', 'liberation', 'bevrijding',
      'carnival', 'carnaval', 'parade', 'pride', 'community', 'heritage',
      'folklore', 'city fest',
    ],
    'Wellness & Nature': [
      'wellness', 'nature', 'yoga', 'mindfulness', 'eco', 'sustainab',
      'outdoor', 'camping', 'retreat', 'holistic', 'green',
    ],
    'Family & Kids': [
      'family', 'kids', 'kid', 'children', 'all-ages', 'all ages', 'workshop',
      'picnic', 'storytelling', 'magic', 'daytime',
    ],
  };

  static const Map<String, List<String>> _subKeywords = {
    // Music
    'Electronic / Techno': ['electronic', 'techno', 'house', 'edm', 'trance', 'rave', 'dj'],
    'Pop & Multi-Genre': ['pop', 'multi-genre', 'mainstream', 'live festival'],
    'Rock & Indie': ['rock', 'metal', 'indie', 'punk', 'alternative', 'guitar'],
    'Hardstyle / Hardcore': ['hardstyle', 'hardcore', 'rawstyle', 'gabber'],
    'Hip-Hop & R&B': ['hip-hop', 'hip hop', 'rap', 'urban', 'r&b'],
    'Jazz & World': ['jazz', 'soul', 'world', 'funk', 'blues', 'acoustic'],
    // Arts & Culture
    'Light Art & Visuals': ['light', 'glow', 'visual', 'illuminat', 'projection'],
    'Theatre & Dance': ['theatre', 'theater', 'dance', 'performing', 'stage play'],
    'Sculpture & Street Art': ['sculpture', 'street art', 'mural', 'installation', 'gallery'],
    'Film & Media': ['film', 'cinema', 'movie', 'media', 'documentary'],
    'Design & Markets': ['design', 'craft', 'artisan', 'creative'],
    // Food & Drink
    'Street Food & Trucks': ['street food', 'food truck', 'trucks', 'foodfest'],
    'Craft Beer & Wine': ['beer', 'wine', 'brew', 'cocktail', 'drink'],
    'Culinary & Tasting': ['culinary', 'tasting', 'chef', 'gastro'],
    'Vegan & Plant-Based': ['vegan', 'plant', 'vegetarian', 'organic'],
    'Night Markets': ['night market', 'market', 'bazaar'],
    // Cultural & Street
    "King's Day & National": ['king', 'koningsdag', 'liberation', 'bevrijding', 'national'],
    'Carnival & Parades': ['carnival', 'carnaval', 'parade', 'float'],
    'Pride & Community': ['pride', 'community', 'lgbt', 'inclusion'],
    'Heritage & Folklore': ['heritage', 'folklore', 'tradition', 'history'],
    'Free City Fests': ['free', 'city fest', 'open-air', 'street'],
    // Wellness & Nature
    'Yoga & Mindfulness': ['yoga', 'mindful', 'meditation', 'breath'],
    'Eco & Sustainability': ['eco', 'sustainab', 'green', 'solar', 'zero waste'],
    'Outdoor & Camping': ['outdoor', 'camping', 'nature', 'forest', 'park'],
    'Holistic Retreats': ['holistic', 'retreat', 'wellness', 'spa'],
    // Family & Kids
    'All-Ages Park Fests': ['all-ages', 'all ages', 'family', 'park'],
    'Kids Workshops': ['kids', 'workshop', 'children', 'craft'],
    'Daytime & Picnic': ['daytime', 'picnic', 'afternoon'],
    'Storytelling & Magic': ['story', 'magic', 'puppet', 'circus'],
  };

  static bool matchesFestival(
    Festival f, {
    required String? mainCategory,
    required Set<String> subCategories,
  }) {
    if (mainCategory == null || mainCategory.isEmpty || mainCategory == allTypes) {
      return true;
    }

    final haystack =
        '${f.categoryLabel} ${f.genres.join(' ')} ${f.name} ${f.tagline}'.toLowerCase();

    // If specific sub-categories are selected, match ANY of them.
    if (subCategories.isNotEmpty) {
      for (final sub in subCategories) {
        if (haystack.contains(sub.toLowerCase())) return true;
        final aliases = _subKeywords[sub] ?? const [];
        if (aliases.any((kw) => haystack.contains(kw))) return true;
      }
      return false;
    }

    // Otherwise, match ANY festival belonging to the selected main category.
    if (haystack.contains(mainCategory.toLowerCase())) return true;
    final mainAliases = _mainKeywords[mainCategory] ?? const [];
    return mainAliases.any((kw) => haystack.contains(kw));
  }
}
