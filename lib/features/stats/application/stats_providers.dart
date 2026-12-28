import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../data/stats/stats_buckets.dart';
import '../../../domain/domain.dart';
import 'today.dart';

/// Inclusive epoch days. Null leaves the end open.
typedef DayRange = ({int? from, int? to});

const allTime = (from: null, to: null);

enum StatsRange {
  days30('30 days', 30),
  months3('3 months', 91),
  year('Year', 365),
  all('All time', null);

  const StatsRange(this.label, this.days);

  final String label;
  final int? days;

  int? fromDay(int today) => days == null ? null : today - days! + 1;

  DayRange range(int today) => (from: fromDay(today), to: today);

  /// The period of the same length right before. Null for all time.
  DayRange? previous(int today) {
    final from = fromDay(today);
    return from == null ? null : (from: from - days!, to: from - 1);
  }
}

/// Days with at least one completed workout.
final trainedDaysProvider = FutureProvider.autoDispose<Set<int>>((ref) {
  ref.watch(historyRevisionProvider);
  return ref.watch(workoutRepositoryProvider).trainedDays();
});

typedef Streak = ({int current, int longest});

/// Consecutive weeks with a workout.
final streakProvider = FutureProvider.autoDispose<Streak>((ref) async {
  final today = ref.watch(todayProvider);
  final firstWeekday = ref.watch(
    settingsProvider.select((s) => s.firstWeekday),
  );
  final days = await ref.watch(trainedDaysProvider.future);
  return weeklyStreak(days, today: today, firstWeekday: firstWeekday);
});

final periodTotalsProvider = FutureProvider.autoDispose
    .family<PeriodTotals, DayRange>((ref, range) {
      ref.watch(historyRevisionProvider);
      return ref
          .watch(statsRepositoryProvider)
          .totals(fromDay: range.from, toDay: range.to);
    });

final muscleSetsProvider = FutureProvider.autoDispose
    .family<Map<Muscle, double>, DayRange>((ref, range) {
      ref.watch(historyRevisionProvider);
      return ref
          .watch(statsRepositoryProvider)
          .setsPerMuscle(fromDay: range.from, toDay: range.to);
    });

/// Totals of the last `weeks` weeks, the current week included.
final weeklyTotalsProvider = FutureProvider.autoDispose
    .family<List<({int bucketStart, PeriodTotals totals})>, int>((ref, weeks) {
      ref.watch(historyRevisionProvider);
      final today = ref.watch(todayProvider);
      final firstWeekday = ref.watch(
        settingsProvider.select((s) => s.firstWeekday),
      );
      final thisWeek = weekStart(today, firstWeekday: firstWeekday);
      return ref
          .watch(statsRepositoryProvider)
          .series(
            StatsBucket.week,
            fromDay: shiftBucket(StatsBucket.week, thisWeek, 1 - weeks),
            toDay: today,
          );
    });

typedef MuscleSeriesQuery = ({StatsRange range, StatsBucket bucket});

/// Sets per muscle in each bucket up to today, without gaps.
typedef MuscleSeries =
    ({List<int> bucketStarts, Map<Muscle, List<double>> sets});

final muscleSeriesProvider = FutureProvider.autoDispose
    .family<MuscleSeries, MuscleSeriesQuery>((ref, query) async {
      ref.watch(historyRevisionProvider);
      final today = ref.watch(todayProvider);
      final firstWeekday = ref.watch(
        settingsProvider.select((s) => s.firstWeekday),
      );
      final rows = await ref
          .watch(statsRepositoryProvider)
          .muscleSeries(query.bucket, fromDay: query.range.fromDay(today));
      if (rows.isEmpty) {
        return (bucketStarts: <int>[], sets: <Muscle, List<double>>{});
      }
      final byStart = {for (final r in rows) r.bucketStart: r.sets};
      final starts = bucketStarts(
        query.bucket,
        fromDay: rows.first.bucketStart,
        toDay: today > rows.last.bucketStart ? today : rows.last.bucketStart,
        firstWeekday: firstWeekday,
      );
      final muscles = {for (final r in rows) ...r.sets.keys};
      return (
        bucketStarts: starts,
        sets: {
          for (final muscle in muscles)
            muscle: [for (final s in starts) byStart[s]?[muscle] ?? 0],
        },
      );
    });

typedef RankedExercise = ({Exercise exercise, int workouts, int sets});

final topExercisesProvider = FutureProvider.autoDispose
    .family<List<RankedExercise>, StatsRange>((ref, range) {
      ref.watch(historyRevisionProvider);
      return ref
          .watch(statsRepositoryProvider)
          .topExercises(
            fromDay: range.fromDay(ref.watch(todayProvider)),
            limit: 50,
          );
    });
