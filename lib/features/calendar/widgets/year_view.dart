import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/epoch_day.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Trained days of one calendar year.
int trainedInYear(Set<int> trained, int year) {
  final from = epochDayOf(DateTime(year));
  final to = epochDayOf(DateTime(year + 1));
  return trained.where((d) => d >= from && d < to).length;
}

String trainingDays(int n) => n == 1 ? '1 training day' : '$n training days';

/// Twelve small months. Tap one to open it.
class YearView extends StatelessWidget {
  const YearView({
    super.key,
    required this.trained,
    required this.firstYear,
    required this.today,
    required this.year,
    required this.firstWeekday,
    required this.onYear,
    required this.onMonth,
  });

  final Set<int> trained;
  final int firstYear;
  final DateTime today;
  final int year;
  final int firstWeekday;
  final ValueChanged<int> onYear;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.surface,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(Gap.s, 0, Gap.s, Gap.xl),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous year',
              onPressed: year > firstYear ? () => onYear(year - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text('$year', style: context.textStyles.titleMedium),
                  Text(
                    trainingDays(trainedInYear(trained, year)),
                    style: context.textStyles.bodySmall?.copyWith(
                      color: context.tokens.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Next year',
              onPressed: year < today.year ? () => onYear(year + 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: Gap.s),
        for (var row = 0; row < 4; row++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var month = row * 3 + 1; month <= row * 3 + 3; month++)
                Expanded(child: _month(context, DateTime(year, month))),
            ],
          ),
      ],
    ),
  );

  Widget _month(BuildContext context, DateTime month) {
    final isFuture = month.isAfter(today);
    final from = epochDayOf(month);
    final to = epochDayOf(DateTime(month.year, month.month + 1));
    final count = trained.where((d) => d >= from && d < to).length;
    return Semantics(
      button: !isFuture,
      label: '${DateFormat('MMMM').format(month)}, ${trainingDays(count)}',
      excludeSemantics: true,
      onTap: isFuture ? null : () => onMonth(month),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.m),
        onTap: isFuture ? null : () => onMonth(month),
        child: Padding(
          padding: const EdgeInsets.all(Gap.s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('MMM').format(month),
                style: context.textStyles.labelLarge?.copyWith(
                  color:
                      isFuture ? context.tokens.textMuted : context.tokens.text,
                ),
              ),
              const SizedBox(height: Gap.xs),
              RepaintBoundary(
                child: AspectRatio(
                  aspectRatio: 7 / 6,
                  child: CustomPaint(
                    painter: _MonthPainter(
                      month: month,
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
      ),
    );
  }
}

class _MonthPainter extends CustomPainter {
  _MonthPainter({
    required this.month,
    required this.trained,
    required this.today,
    required this.firstWeekday,
    required this.tokens,
  });

  final DateTime month;
  final Set<int> trained;
  final int today;
  final int firstWeekday;
  final AppTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 7;
    final first = epochDayOf(month);
    final end = epochDayOf(DateTime(month.year, month.month + 1));
    final start = weekStart(first, firstWeekday: firstWeekday);
    final paint = Paint();
    for (var day = first; day < end; day++) {
      final i = day - start;
      final centre = Offset((i % 7 + 0.5) * cell, (i ~/ 7 + 0.5) * cell);
      final isTrained = trained.contains(day);
      canvas.drawCircle(
        centre,
        cell * (isTrained ? 0.42 : 0.3),
        paint
          ..style = PaintingStyle.fill
          ..color =
              isTrained
                  ? tokens.accent
                  : day > today
                  ? tokens.raised
                  : tokens.outline,
      );
      if (day == today) {
        canvas.drawCircle(
          centre,
          cell * 0.46,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = tokens.text,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) =>
      old.month != month ||
      old.trained != trained ||
      old.today != today ||
      old.firstWeekday != firstWeekday ||
      old.tokens != tokens;
}
