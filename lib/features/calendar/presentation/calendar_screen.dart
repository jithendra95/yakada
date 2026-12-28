import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/epoch_day.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../shared/shared.dart';
import '../../stats/application/stats_providers.dart';
import '../../stats/application/today.dart';
import '../../stats/widgets/held_async.dart';
import '../widgets/month_view.dart';
import '../widgets/year_view.dart';
import '../widgets/years_view.dart';

enum _Scale {
  month('Month'),
  year('Year'),
  years('All years');

  const _Scale(this.label);

  final String label;
}

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _Scale _scale = _Scale.month;

  /// First day of the shown month. Null follows the current month.
  DateTime? _month;

  void _open(_Scale scale, DateTime month) {
    Haptics.selection();
    setState(() {
      _scale = scale;
      _month = month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = dateFromEpochDay(ref.watch(todayProvider));
    final month = _month ?? DateTime(today.year, today.month);
    final firstWeekday = ref.watch(
      settingsProvider.select((s) => s.firstWeekday),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          TextButton(
            onPressed:
                () => _open(_Scale.month, DateTime(today.year, today.month)),
            child: const Text('Today'),
          ),
          const SizedBox(width: Gap.s),
        ],
      ),
      body: HeldAsync(
        value: ref.watch(trainedDaysProvider),
        onRetry: () => ref.invalidate(trainedDaysProvider),
        builder: (trained) {
          final oldest =
              trained.isEmpty
                  ? today
                  : dateFromEpochDay(trained.reduce((a, b) => a < b ? a : b));
          final first = oldest.isAfter(today) ? today : oldest;
          return Column(
            children: [
              Panel(
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.l, Gap.l),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton(
                    showSelectedIcon: false,
                    segments: [
                      for (final s in _Scale.values)
                        ButtonSegment(value: s, label: Text(s.label)),
                    ],
                    selected: {_scale},
                    onSelectionChanged:
                        (s) => setState(() => _scale = s.single),
                  ),
                ),
              ),
              _StreakRow(trainedDays: trained.length),
              Expanded(
                child: switch (_scale) {
                  _Scale.month => MonthView(
                    trained: trained,
                    first: first,
                    today: today,
                    month: month,
                    firstWeekday: firstWeekday,
                    onMonth: (m) => setState(() => _month = m),
                    onTitleTap: () => _open(_Scale.year, month),
                  ),
                  _Scale.year => YearView(
                    trained: trained,
                    firstYear: first.year,
                    today: today,
                    year: month.year,
                    firstWeekday: firstWeekday,
                    onYear: (y) => setState(() => _month = DateTime(y)),
                    onMonth: (m) => _open(_Scale.month, m),
                  ),
                  _Scale.years => YearsView(
                    trained: trained,
                    firstYear: first.year,
                    today: today,
                    firstWeekday: firstWeekday,
                    onYear: (y) => _open(_Scale.year, DateTime(y)),
                  ),
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StreakRow extends ConsumerWidget {
  const _StreakRow({required this.trainedDays});

  final int trainedDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider).valueOrNull;
    String weeks(int? n) => n == 1 ? '1 week' : '${n ?? 0} weeks';
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
        child: Row(
          children: [
            Expanded(
              child: StatTile(label: 'Streak', value: weeks(streak?.current)),
            ),
            Expanded(
              child: StatTile(label: 'Longest', value: weeks(streak?.longest)),
            ),
            Expanded(
              child: StatTile(label: 'Training days', value: '$trainedDays'),
            ),
          ],
        ),
      ),
    );
  }
}
