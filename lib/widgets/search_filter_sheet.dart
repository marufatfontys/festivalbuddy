import 'package:flutter/material.dart';
import '../data/festival_categories.dart';
import '../models/festival_models.dart';
import '../theme/arcade_style.dart';

class SearchFilterState {
  String? selectedCity;
  String? selectedCategory;
  Set<String> selectedSubCategories;
  double? maxPrice;
  bool freeWaterOnly;
  bool transitIncludedOnly;
  bool bikeParkingOnly;
  bool reusableCupsOnly;
  String sortBy; // 'recommended', 'price_asc', 'price_desc', 'distance'

  SearchFilterState({
    this.selectedCity,
    this.selectedCategory,
    Set<String>? selectedSubCategories,
    this.maxPrice,
    this.freeWaterOnly = false,
    this.transitIncludedOnly = false,
    this.bikeParkingOnly = false,
    this.reusableCupsOnly = false,
    this.sortBy = 'recommended',
  }) : selectedSubCategories = selectedSubCategories ?? <String>{};

  bool get hasActiveFilters =>
      selectedCity != null ||
      selectedCategory != null ||
      selectedSubCategories.isNotEmpty ||
      maxPrice != null ||
      freeWaterOnly ||
      transitIncludedOnly ||
      bikeParkingOnly ||
      reusableCupsOnly ||
      sortBy != 'recommended';

  int get activeFilterCount {
    int count = 0;
    if (selectedCity != null) count++;
    if (selectedCategory != null) count++;
    count += selectedSubCategories.length;
    if (maxPrice != null) count++;
    if (freeWaterOnly) count++;
    if (transitIncludedOnly) count++;
    if (bikeParkingOnly) count++;
    if (reusableCupsOnly) count++;
    if (sortBy != 'recommended') count++;
    return count;
  }

  void reset() {
    selectedCity = null;
    selectedCategory = null;
    selectedSubCategories.clear();
    maxPrice = null;
    freeWaterOnly = false;
    transitIncludedOnly = false;
    bikeParkingOnly = false;
    reusableCupsOnly = false;
    sortBy = 'recommended';
  }

  SearchFilterState clone() {
    return SearchFilterState(
      selectedCity: selectedCity,
      selectedCategory: selectedCategory,
      selectedSubCategories: Set<String>.from(selectedSubCategories),
      maxPrice: maxPrice,
      freeWaterOnly: freeWaterOnly,
      transitIncludedOnly: transitIncludedOnly,
      bikeParkingOnly: bikeParkingOnly,
      reusableCupsOnly: reusableCupsOnly,
      sortBy: sortBy,
    );
  }

  List<Festival> apply(List<Festival> allFestivals, String query) {
    final cleanQuery = query.trim().toLowerCase();

    final filtered = allFestivals.where((f) {
      // 1. Text Search query (Festival name, city, category, or artist lineup)
      if (cleanQuery.isNotEmpty) {
        final matchesBasic = '${f.name} ${f.city} ${f.categoryLabel}'.toLowerCase().contains(cleanQuery);
        final matchesArtist = f.lineup.any((s) => s.artist.toLowerCase().contains(cleanQuery));
        final matchesGenre = f.genres.any((g) => g.toLowerCase().contains(cleanQuery));
        if (!matchesBasic && !matchesArtist && !matchesGenre) return false;
      }

      // 2. City Filter
      if (selectedCity != null && selectedCity!.isNotEmpty && selectedCity != 'All Cities') {
        if (!f.city.toLowerCase().contains(selectedCity!.toLowerCase())) {
          return false;
        }
      }

      // 3. Category / Sub-Category Filter
      if (!FestivalCategories.matchesFestival(
        f,
        mainCategory: selectedCategory,
        subCategories: selectedSubCategories,
      )) {
        return false;
      }

      // 4. Price Filter
      if (maxPrice != null) {
        if (f.priceEur > maxPrice!) return false;
      }

      // 5. Eco & Venue Perks
      if (freeWaterOnly && !f.ecoCommitments.freeDrinkingWater) return false;
      if (transitIncludedOnly && !f.ecoCommitments.publicTransportIncluded) return false;
      if (bikeParkingOnly && !f.ecoCommitments.bicycleParking) return false;
      if (reusableCupsOnly && !f.ecoCommitments.reusableCupsOnly) return false;

      return true;
    }).toList();

    // 6. Sorting
    switch (sortBy) {
      case 'price_asc':
        filtered.sort((a, b) => a.priceEur.compareTo(b.priceEur));
        break;
      case 'price_desc':
        filtered.sort((a, b) => b.priceEur.compareTo(a.priceEur));
        break;
      case 'date_asc':
        filtered.sort((a, b) => _dateSortKey(a.dates).compareTo(_dateSortKey(b.dates)));
        break;
      case 'time_asc':
        filtered.sort((a, b) => _timeSortKey(a).compareTo(_timeSortKey(b)));
        break;
      case 'distance':
        filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        break;
      case 'recommended':
      default:
        // Keep official ordering
        break;
    }

    return filtered;
  }

  static int _dateSortKey(String dates) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    final lower = dates.toLowerCase();
    int month = 12;
    for (final entry in months.entries) {
      if (lower.contains(entry.key)) {
        month = entry.value;
        break;
      }
    }
    final dayMatch = RegExp(r'\d+').firstMatch(lower);
    final day = dayMatch != null ? int.tryParse(dayMatch.group(0)!) ?? 1 : 1;
    return month * 100 + day;
  }

  static String _timeSortKey(Festival f) {
    if (f.lineup.isNotEmpty) {
      final firstSlot = f.lineup.first.timeRange;
      final match = RegExp(r'(\d{1,2}:\d{2})').firstMatch(firstSlot);
      if (match != null) {
        return match.group(1)!.padLeft(5, '0');
      }
    }
    return '99:99';
  }
}

class SearchFilterSheet extends StatefulWidget {
  final SearchFilterState currentFilter;
  final List<Festival> allFestivals;
  final String currentQuery;
  final ValueChanged<SearchFilterState> onApply;

  const SearchFilterSheet({
    super.key,
    required this.currentFilter,
    required this.allFestivals,
    required this.currentQuery,
    required this.onApply,
  });

  static Future<void> show(
    BuildContext context, {
    required SearchFilterState currentFilter,
    required List<Festival> allFestivals,
    required String currentQuery,
    required ValueChanged<SearchFilterState> onApply,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: isDark ? ArcadeStyle.background : ArcadeStyle.daylightBackground,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(
          color: isDark ? ArcadeStyle.cyan : ArcadeStyle.daylightMagenta,
          width: 2,
        ),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.82,
        minChildSize: 0.50,
        maxChildSize: 0.94,
        builder: (ctx, scrollController) => SearchFilterSheet(
          currentFilter: currentFilter,
          allFestivals: allFestivals,
          currentQuery: currentQuery,
          onApply: onApply,
        ),
      ),
    );
  }

  @override
  State<SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<SearchFilterSheet> {
  late SearchFilterState _filter;

  static const List<String> _cities = [
    'All Cities',
    'Waalre',
    'Delft',
    'Amsterdam',
    'Eindhoven',
    'Rotterdam',
    'Utrecht',
  ];

  static final List<String> _categories = [
    FestivalCategories.allTypes,
    ...FestivalCategories.mainCategories,
  ];

  static const List<(String, String)> _sortOptions = [
    ('recommended', '🌟 Recommended'),
    ('price_asc', '💵 Price: Low to High'),
    ('price_desc', '💎 Price: High to Low'),
    ('distance', '📍 Nearest Distance'),
  ];

  @override
  void initState() {
    super.initState();
    _filter = widget.currentFilter.clone();
  }

  int get _matchingCount =>
      _filter.apply(widget.allFestivals, widget.currentQuery).length;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Drag handle & Header
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: ArcadeStyle.cyan.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ArcadeStyle.cyan.withValues(alpha: 0.6)),
                ),
                child: const Icon(Icons.tune_rounded, color: ArcadeStyle.cyan, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'SEARCH & FILTERS',
                  style: ArcadeStyle.pixel(
                    fontSize: 12,
                    color: ArcadeStyle.yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_filter.hasActiveFilters)
                TextButton(
                  onPressed: () => setState(() => _filter.reset()),
                  child: Text(
                    'RESET ALL',
                    style: ArcadeStyle.pixel(
                      fontSize: 8.5,
                      color: ArcadeStyle.magentaHot,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white12, height: 1),

        // Scrollable Filter Sections
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              // 1. Location / City
              _buildSectionTitle('1. LOCATION & CITY', Icons.location_on_outlined, ArcadeStyle.cyan),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _cities.map((city) {
                  final isSelected = (_filter.selectedCity == null && city == 'All Cities') ||
                      _filter.selectedCity == city;
                  return _buildRetroChoiceChip(
                    label: city,
                    isSelected: isSelected,
                    activeColor: ArcadeStyle.cyan,
                    onTap: () {
                      setState(() {
                        _filter.selectedCity = city == 'All Cities' ? null : city;
                      });
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 18),

              // 2. Festival Category / Type (Main + expandable Sub-Categories)
              _buildSectionTitle('2. TYPE OF FESTIVAL', Icons.category_outlined, ArcadeStyle.magenta),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((cat) {
                  final isSelected = (_filter.selectedCategory == null && cat == FestivalCategories.allTypes) ||
                      _filter.selectedCategory == cat;
                  return _buildRetroChoiceChip(
                    label: cat,
                    isSelected: isSelected,
                    activeColor: ArcadeStyle.magenta,
                    onTap: () {
                      setState(() {
                        if (cat == FestivalCategories.allTypes) {
                          _filter.selectedCategory = null;
                          _filter.selectedSubCategories.clear();
                        } else if (_filter.selectedCategory != cat) {
                          _filter.selectedCategory = cat;
                          _filter.selectedSubCategories.clear();
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: _filter.selectedCategory == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ArcadeStyle.magenta.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: ArcadeStyle.magenta.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.subdirectory_arrow_right_rounded,
                                    size: 16,
                                    color: ArcadeStyle.cyan,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${_filter.selectedCategory!.toUpperCase()} SUB-CATEGORIES',
                                      style: ArcadeStyle.pixel(
                                        fontSize: 9.5,
                                        color: ArcadeStyle.cyan,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (_filter.selectedSubCategories.isNotEmpty)
                                    GestureDetector(
                                      onTap: () => setState(
                                        () => _filter.selectedSubCategories.clear(),
                                      ),
                                      child: Text(
                                        'Clear',
                                        style: ArcadeStyle.pixel(
                                          fontSize: 9,
                                          color: ArcadeStyle.yellow,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pick one or more, or tap Show Matching for all ${_filter.selectedCategory}.',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white60,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: FestivalCategories.subCategoriesFor(
                                  _filter.selectedCategory,
                                ).map((sub) {
                                  final isSubSelected =
                                      _filter.selectedSubCategories.contains(sub);
                                  return _buildRetroChoiceChip(
                                    label: sub,
                                    isSelected: isSubSelected,
                                    activeColor: ArcadeStyle.cyan,
                                    onTap: () {
                                      setState(() {
                                        if (isSubSelected) {
                                          _filter.selectedSubCategories.remove(sub);
                                        } else {
                                          _filter.selectedSubCategories.add(sub);
                                        }
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),

              const SizedBox(height: 18),

              // 3. Price Filter
              _buildSectionTitle(
                _filter.maxPrice == null
                    ? '3. TICKET PRICE (ANY PRICE)'
                    : '3. TICKET PRICE (MAX: €${_filter.maxPrice!.round()})',
                Icons.euro_rounded,
                ArcadeStyle.yellow,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildRetroChoiceChip(
                    label: 'Any Price',
                    isSelected: _filter.maxPrice == null,
                    activeColor: ArcadeStyle.yellow,
                    onTap: () => setState(() => _filter.maxPrice = null),
                  ),
                  _buildRetroChoiceChip(
                    label: 'Free Entry (€0)',
                    isSelected: _filter.maxPrice == 0.0,
                    activeColor: ArcadeStyle.yellow,
                    onTap: () => setState(() => _filter.maxPrice = 0.0),
                  ),
                  _buildRetroChoiceChip(
                    label: 'Under €30',
                    isSelected: _filter.maxPrice == 30.0,
                    activeColor: ArcadeStyle.yellow,
                    onTap: () => setState(() => _filter.maxPrice = 30.0),
                  ),
                  _buildRetroChoiceChip(
                    label: 'Under €50',
                    isSelected: _filter.maxPrice == 50.0,
                    activeColor: ArcadeStyle.yellow,
                    onTap: () => setState(() => _filter.maxPrice = 50.0),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Slider(
                activeColor: ArcadeStyle.yellow,
                inactiveColor: Colors.white24,
                value: (_filter.maxPrice ?? 60.0).clamp(0.0, 100.0),
                min: 0,
                max: 100,
                divisions: 20,
                onChanged: (v) {
                  setState(() => _filter.maxPrice = v);
                },
              ),

              const SizedBox(height: 18),

              // 4. Sustainability & Venue Perks
              _buildSectionTitle('4. SUSTAINABLE PERKS', Icons.eco_outlined, ArcadeStyle.green),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildPerkToggle(
                    label: '💧 Free Water Refills',
                    isActive: _filter.freeWaterOnly,
                    onTap: () => setState(() => _filter.freeWaterOnly = !_filter.freeWaterOnly),
                  ),
                  _buildPerkToggle(
                    label: '🚆 Transit Included',
                    isActive: _filter.transitIncludedOnly,
                    onTap: () => setState(() => _filter.transitIncludedOnly = !_filter.transitIncludedOnly),
                  ),
                  _buildPerkToggle(
                    label: '🚲 Bike Parking',
                    isActive: _filter.bikeParkingOnly,
                    onTap: () => setState(() => _filter.bikeParkingOnly = !_filter.bikeParkingOnly),
                  ),
                  _buildPerkToggle(
                    label: '♻️ Reusable Cups Only',
                    isActive: _filter.reusableCupsOnly,
                    onTap: () => setState(() => _filter.reusableCupsOnly = !_filter.reusableCupsOnly),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 5. Sort By
              _buildSectionTitle('5. SORT RESULTS', Icons.sort_rounded, ArcadeStyle.cyanLight),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _sortOptions.map((opt) {
                  final isSelected = _filter.sortBy == opt.$1;
                  return _buildRetroChoiceChip(
                    label: opt.$2,
                    isSelected: isSelected,
                    activeColor: ArcadeStyle.cyanBright,
                    onTap: () => setState(() => _filter.sortBy = opt.$1),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        // Bottom CTA Button
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: const BoxDecoration(
            color: Color(0xFF0D0A1E),
            border: Border(top: BorderSide(color: Colors.white12, width: 1)),
          ),
          child: InkWell(
            onTap: () {
              widget.onApply(_filter);
              Navigator.pop(context);
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: ArcadeStyle.yellow,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Color(0x66FFCC00), blurRadius: 10, offset: Offset(0, 2)),
                ],
              ),
              child: Center(
                child: Text(
                  'SHOW $_matchingCount MATCHING FESTIVALS',
                  style: ArcadeStyle.pixel(
                    fontSize: 10.5,
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Text(
          title,
          style: ArcadeStyle.pixel(
            fontSize: 9.5,
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildRetroChoiceChip({
    required String label,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withValues(alpha: 0.2) : const Color(0xFF0D0A1E),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor : Colors.white24,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: ArcadeStyle.body(
            fontSize: 12,
            color: isSelected ? Colors.white : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildPerkToggle({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? ArcadeStyle.green.withValues(alpha: 0.2) : const Color(0xFF0D0A1E),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? ArcadeStyle.green : Colors.white24,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: ArcadeStyle.body(
            fontSize: 12,
            color: isActive ? ArcadeStyle.green : Colors.white70,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
