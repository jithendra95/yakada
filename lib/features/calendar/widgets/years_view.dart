import 'package:flutter/material.dart';

import '../../../core/epoch_day.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import 'year_view.dart';

/// One strip of weeks per year, newest first. Tap a year to open it.
class YearsView extends StatelessWidget {
  const YearsView({
    super.key,
    required this.trained,
    required this.firstYear,
    required this.today,
    required this.firstWeekday,
    required this.onYear,
  });

  final Set<int> trained;
  final int firstYear;
  final DateTime today;
  final int firstWeekday;
  final ValueChanged<int> onYear;

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.only(bottom: Gap.xl),
    itemCount: today.year - firstYear + 1,
    itemBuilder: (context, i) {
      final year = today.year - i;
      return Padding(
        padding: const EdgeInsets.only(bottom: Gap.s),
        child: Panel(
          onTap: () => onYear(year),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('$year', style: context.textStyles.titleLarge),
                  ),
                  Text(
                    trainingDays(trainedInYear(trained, year)),
                    style: context.textStyles.bodySmall?.copyWith(
                      color: context.tokens.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.s),
              RepaintBoundary(
                child: AspectRatio(
                  aspectRatio: 54 / 7,
                  child: CustomPaint(
                    painter: _YearPainter(
                      year: year,
                      trained: trained,
                      today: epochDayOf(today),
                      firstWeekday: firstWeekday,
                      tokens: context.tokens,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Weeks run left to right and weekdays top to bottom.
class _YearPainter extends CustomPainter {
  _YearPainter({
    required this.year,
    required this.trained,
    required this.today,
    required this.firstWeekday,
    required this.tokens,
  });

  final int year;
  final Set<int> trained;
  final int today;
  final int firstWeekday;
  final AppTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    // A leap year can touch 54 weeks.
    final cell = size.width / 54;
    final first = epochDayOf(DateTime(year));
    final end = epochDayOf(DateTime(year + 1));
    final start = weekStart(first, firstWeekday: firstWeekday);
    final paint = Paint();
    final radius = Radius.circular(cell * 0.2);
    for (var day = first; day < end; day++) {
      final i = day - start;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (i ~/ 7) * cell,
            (i % 7) * cell,
            cell * 0.82,
            cell * 0.82,
          ),
          radius,
        ),
        paint
          ..color =
              trained.contains(day)
                  ? tokens.accent
                  : day > today
                  ? tokens.raised.withValues(alpha: 0.5)
                  : tokens.raised,
      );
    }
  }

  @override
  bool shouldRepaint(_YearPainter old) =>
      old.year != year ||
      old.trained != trained ||
      old.today != today ||
      old.firstWeekday != firstWeekday ||
      old.tokens != tokens;
}
