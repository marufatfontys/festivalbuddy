import 'package:flutter/material.dart';
import '../theme/arcade_style.dart';
import '../utils/festival_date_utils.dart';

/// Structured dropdown date selector for mobile Organizer festival creation.
/// Guarantees uniform date formatting (`06 Sep 2027` or `06–08 Sep 2027`)
/// with zero blue/cyan accents in Daylight mode.
class FestivalDateDropdownSelector extends StatelessWidget {
  const FestivalDateDropdownSelector({
    super.key,
    required this.startDate,
    required this.endDate,
    required this.isMultiDay,
    required this.onChanged,
    this.label = 'EVENT DATES *',
  });

  final DateTime startDate;
  final DateTime endDate;
  final bool isMultiDay;
  final ValueChanged<({DateTime start, DateTime end, bool isMultiDay})> onChanged;
  final String label;

  DateTime _clampDate(int year, int month, int day) {
    final maxDay = FestivalDateUtils.daysInMonth(year, month);
    return DateTime(year, month, day.clamp(1, maxDay));
  }

  List<int> _yearOptions(int currentYear, int selectedYear) {
    final years = <int>{
      for (int y = currentYear; y <= currentYear + 4; y++) y,
      selectedYear,
    }.toList()
      ..sort();
    return years;
  }

  Widget _buildDateRow({
    required BuildContext context,
    required String caption,
    required DateTime value,
    required ValueChanged<DateTime> onDateUpdated,
    required Color accent,
    required Color primaryText,
    required Color secondaryText,
  }) {
    final nowYear = DateTime.now().year;
    final years = _yearOptions(nowYear, value.year);
    final maxDays = FestivalDateUtils.daysInMonth(value.year, value.month);
    final days = List<int>.generate(maxDays, (i) => i + 1);
    final months = List<int>.generate(12, (i) => i + 1);

    InputDecoration dropdownDeco(String lbl) => InputDecoration(
          labelText: lbl,
          labelStyle: TextStyle(fontSize: 11, color: secondaryText),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: accent.withValues(alpha: 0.45)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: accent.withValues(alpha: 0.45)),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption,
          style: ArcadeStyle.body(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: secondaryText,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<int>(
                initialValue: value.day.clamp(1, maxDays),
                isExpanded: true,
                decoration: dropdownDeco('Day'),
                style: ArcadeStyle.body(fontSize: 13, color: primaryText),
                items: days
                    .map(
                      (d) => DropdownMenuItem<int>(
                        value: d,
                        child: Text(d.toString().padLeft(2, '0')),
                      ),
                    )
                    .toList(),
                onChanged: (d) {
                  if (d != null) {
                    onDateUpdated(_clampDate(value.year, value.month, d));
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int>(
                initialValue: value.month,
                isExpanded: true,
                decoration: dropdownDeco('Month'),
                style: ArcadeStyle.body(fontSize: 13, color: primaryText),
                items: months
                    .map(
                      (m) => DropdownMenuItem<int>(
                        value: m,
                        child: Text(FestivalDateUtils.shortMonths[m - 1]),
                      ),
                    )
                    .toList(),
                onChanged: (m) {
                  if (m != null) {
                    onDateUpdated(_clampDate(value.year, m, value.day));
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int>(
                initialValue: value.year,
                isExpanded: true,
                decoration: dropdownDeco('Year'),
                style: ArcadeStyle.body(fontSize: 13, color: primaryText),
                items: years
                    .map(
                      (y) => DropdownMenuItem<int>(
                        value: y,
                        child: Text('$y'),
                      ),
                    )
                    .toList(),
                onChanged: (y) {
                  if (y != null) {
                    onDateUpdated(_clampDate(y, value.month, value.day));
                  }
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = ArcadeStyle.adaptiveCyan(context);
    final yellow = ArcadeStyle.adaptiveYellow(context);
    final primaryText = ArcadeStyle.adaptiveText(context);
    final secondaryText = ArcadeStyle.adaptiveTextSecondary(context);
    final surface = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.black.withValues(alpha: 0.025);

    final formatted = FestivalDateUtils.formatDateRange(
      startDate,
      isMultiDay ? endDate : null,
    );

    Widget modeChip(String title, bool multi) {
      final active = isMultiDay == multi;
      return InkWell(
        onTap: () {
          final nextEnd = multi
              ? (endDate.isAfter(startDate)
                  ? endDate
                  : startDate.add(const Duration(days: 1)))
              : startDate;
          onChanged((start: startDate, end: nextEnd, isMultiDay: multi));
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? accent : secondaryText.withValues(alpha: 0.35),
              width: active ? 1.3 : 1.0,
            ),
          ),
          child: Text(
            title,
            style: ArcadeStyle.body(
              fontSize: 11,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? accent : secondaryText,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: ArcadeStyle.pixel(
                    fontSize: 9,
                    color: yellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              modeChip('Single', false),
              const SizedBox(width: 6),
              modeChip('Multi-Day', true),
            ],
          ),
          const SizedBox(height: 10),
          _buildDateRow(
            context: context,
            caption: isMultiDay ? 'Start Date' : 'Festival Date',
            value: startDate,
            accent: accent,
            primaryText: primaryText,
            secondaryText: secondaryText,
            onDateUpdated: (newStart) {
              var nextEnd = endDate;
              if (isMultiDay && !nextEnd.isAfter(newStart)) {
                nextEnd = newStart.add(const Duration(days: 1));
              } else if (!isMultiDay) {
                nextEnd = newStart;
              }
              onChanged((
                start: newStart,
                end: nextEnd,
                isMultiDay: isMultiDay,
              ));
            },
          ),
          if (isMultiDay) ...[
            const SizedBox(height: 10),
            _buildDateRow(
              context: context,
              caption: 'End Date',
              value: endDate.isBefore(startDate) ? startDate : endDate,
              accent: accent,
              primaryText: primaryText,
              secondaryText: secondaryText,
              onDateUpdated: (newEnd) {
                final clampedEnd =
                    newEnd.isBefore(startDate) ? startDate : newEnd;
                onChanged((
                  start: startDate,
                  end: clampedEnd,
                  isMultiDay: isMultiDay,
                ));
              },
            ),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Selected: $formatted',
              style: ArcadeStyle.body(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
