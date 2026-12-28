import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/routes.dart';
import '../../../core/epoch_day.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../stats/application/stats_providers.dart';
import '../../stats/application/today.dart';
import '../../stats/widgets/stat_row.dart';

/// The days and totals of the current week. Opens the calendar.
class WeekSummary extends ConsumerWidget {
  const WeekSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final first = weekStart(
      today,
      firstWeekday: ref.watch(settingsProvider.select((s) => s.firstWeekday)),
    );
    final trained = ref.watch(trainedDaysProvider).valueOrNull ?? const {};
    final streak = ref.watch(streakProvider).valueOrNull?.current ?? 0;
    final totals =
        ref
            .watch(periodTotalsProvider((from: first, to: first + 6)))
            .valueOrNull ??
        const PeriodTotals();
    final format = ref.watch(formattersProvider);

    return Panel(
      onTap: () => context.push(Routes.calendar),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            // Large text moves the streak to its own line.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('This week', style: context.textStyles.titleMedium),
                if (streak > 0) StreakBadge(streak),
              ],
            ),
          ),
          const SizedBox(height: Gap.m),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var day = first; day < first + 7; day++)
                _Day(
                  day: day,
                  isTrained: trained.contains(day),
                  isToday: day == today,
                  isFuture: day > today,
                ),
            ],
          ),
          const SizedBox(height: Gap.l),
          StatRow([
            ('Workouts', '${totals.workouts}'),
            ('Time', format.durationLong(totals.durationS)),
            ('Volume', format.volume(totals.volumeKg)),
            ('Sets', '${totals.sets}'),
          ]),
        ],
      ),
    );
  }
}

class StreakBadge extends StatelessWidget {
  const StreakBadge(this.weeks, {super.key});

  final int weeks;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        Icons.local_fire_department,
        size: 18,
        color: context.tokens.accentText,
      ),
      const SizedBox(width: 2),
      Flexible(
        child: Text(
          '$weeks-week streak',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textStyles.labelLarge,
        ),
      ),
    ],
  );
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.isTrained,
    required this.isToday,
    required this.isFuture,
  });

  final int day;
  final bool isTrained;
  final bool isToday;
  final bool isFuture;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final date = dateFromEpochDay(day);
    return Semantics(
      label:
          '${DateFormat('EEEE').format(date)}, '
          '${isTrained ? 'trained' : 'no workout'}${isToday ? ', today' : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            DateFormat('EEEEE').format(date),
            style: context.textStyles.labelSmall?.copyWith(
              color: isToday ? tokens.text : tokens.textMuted,
            ),
          ),
          const SizedBox(height: Gap.xs),
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  isTrained
                      ? tokens.accent
                      : isFuture
                      ? null
                      : tokens.raised,
              border:
                  isToday
                      ? Border.all(color: tokens.text, width: 2)
                      : isFuture
                      ? Border.all(color: tokens.outline)
                      : null,
            ),
            child:
                isTrained
                    ? Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: tokens.onAccent,
                    )
                    : Text(
                      '${date.day}',
                      style: context.textStyles.labelLarge?.copyWith(
                        color: isToday ? tokens.text : tokens.textMuted,
                      ),
                    ),
          ),
        ],
      ),
    );
  }
}
