/// Canonical festival date formatting, parsing, and calendar helpers.
class FestivalDateUtils {
  FestivalDateUtils._();

  static const List<String> shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> fullMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const Map<String, int> _monthMap = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _dd(int day) => day.toString().padLeft(2, '0');

  /// Formats a single date or inclusive date range into one consistent format:
  /// - Single day: `06 Sep 2027`
  /// - Same month: `06–08 Sep 2027`
  /// - Cross-month (same year): `30 Jun–02 Jul 2027`
  /// - Cross-year: `30 Dec 2026–02 Jan 2027`
  static String formatDateRange(DateTime start, [DateTime? end]) {
    final s = dateOnly(start);
    final e = end == null ? s : dateOnly(end);
    final effectiveEnd = e.isBefore(s) ? s : e;

    final startMonth = shortMonths[s.month - 1];
    final endMonth = shortMonths[effectiveEnd.month - 1];

    if (effectiveEnd == s) {
      return '${_dd(s.day)} $startMonth ${s.year}';
    }
    if (s.year == effectiveEnd.year && s.month == effectiveEnd.month) {
      return '${_dd(s.day)}–${_dd(effectiveEnd.day)} $startMonth ${s.year}';
    }
    if (s.year == effectiveEnd.year) {
      return '${_dd(s.day)} $startMonth–${_dd(effectiveEnd.day)} $endMonth ${s.year}';
    }
    return '${_dd(s.day)} $startMonth ${s.year}–${_dd(effectiveEnd.day)} $endMonth ${effectiveEnd.year}';
  }

  /// Parses canonical or legacy festival date strings (e.g. "18-19 May",
  /// "1-2-3 July", "18–20 July 2027", "30 Jun–02 Jul 2027") into `(start, end)`.
  static ({DateTime start, DateTime end}) parseDateRange(String raw) {
    final now = DateTime.now();
    final today = dateOnly(now);
    final fallbackStart = today.add(const Duration(days: 30));
    final lower = raw.toLowerCase().trim();
    if (lower.isEmpty) {
      return (start: fallbackStart, end: fallbackStart.add(const Duration(days: 1)));
    }

    // Extract 4-digit years in order of appearance
    final years = RegExp(r'\b(20\d{2})\b')
        .allMatches(lower)
        .map((m) => int.parse(m.group(1)!))
        .toList();

    // Extract month words in order of appearance
    final months = <int>[];
    for (final match in RegExp(r'[a-z]+').allMatches(lower)) {
      final word = match.group(0)!;
      if (word.length < 3) continue;
      final prefix = word.substring(0, 3);
      final monthNum = _monthMap[prefix];
      if (monthNum != null) {
        months.add(monthNum);
      }
    }

    // Extract day numbers (exclude 4-digit years)
    final days = <int>[];
    for (final match in RegExp(r'\b\d{1,4}\b').allMatches(lower)) {
      final numStr = match.group(0)!;
      if (numStr.length == 4) continue;
      final val = int.tryParse(numStr);
      if (val != null && val >= 1 && val <= 31) {
        days.add(val);
      }
    }

    if (months.isEmpty && days.isEmpty) {
      return (start: fallbackStart, end: fallbackStart.add(const Duration(days: 1)));
    }

    final startMonth = months.isNotEmpty ? months.first : now.month;
    final endMonth = months.length >= 2 ? months[1] : startMonth;
    final startDayRaw = days.isNotEmpty ? days.first : now.day;
    final endDayRaw = days.length >= 2 ? days.last : startDayRaw;

    int startYear;
    if (years.isNotEmpty) {
      startYear = years.first;
    } else {
      final clampedTestDay = startDayRaw.clamp(1, daysInMonth(now.year, startMonth));
      final candidate = DateTime(now.year, startMonth, clampedTestDay);
      startYear = candidate.isBefore(today) ? now.year + 1 : now.year;
    }

    int endYear;
    if (years.length >= 2) {
      endYear = years[1];
    } else {
      endYear = startYear;
      if (months.length >= 2 && endMonth < startMonth) {
        endYear = startYear + 1;
      }
    }

    final safeStartDay = startDayRaw.clamp(1, daysInMonth(startYear, startMonth));
    final start = DateTime(startYear, startMonth, safeStartDay);

    final safeEndDay = endDayRaw.clamp(1, daysInMonth(endYear, endMonth));
    var end = DateTime(endYear, endMonth, safeEndDay);
    if (end.isBefore(start)) {
      end = start;
    }

    return (start: start, end: end);
  }

  /// Returns true if [day] falls on or between the parsed festival start and end.
  static bool coversDate(String raw, DateTime day) {
    final parsed = parseDateRange(raw);
    final d = dateOnly(day);
    return !d.isBefore(parsed.start) && !d.isAfter(parsed.end);
  }
}
