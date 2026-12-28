import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/epoch_day.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../stats/application/today.dart';
import 'exercise_search.dart';

final exerciseIndexProvider = Provider<AsyncValue<ExerciseIndex>>(
  (ref) => ref.watch(exercisesProvider).whenData(ExerciseIndex.new),
);

final recentExerciseIdsProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) {
  ref.watch(historyRevisionProvider);
  return ref.watch(exerciseRepositoryProvider).recentIds();
});

/// Null for an unknown ID. `exerciseByIdProvider` cannot tell "unknown" from
/// "loading".
final exerciseLookupProvider = FutureProvider.autoDispose
    .family<Exercise?, String>((ref, id) async {
      final cached = ref.watch(exerciseByIdProvider(id));
      return cached ?? await ref.watch(exerciseRepositoryProvider).getById(id);
    });

enum ChartRange {
  threeMonths('3 months'),
  year('Year'),
  all('All time');

  const ChartRange(this.label);

  final String label;

  /// First epoch day of the range that ends [today]. Null has no limit.
  int? firstDay(DateTime today) => switch (this) {
    ChartRange.threeMonths => epochDayOf(
      DateTime(today.year, today.month - 3, today.day),
    ),
    ChartRange.year => epochDayOf(
      DateTime(today.year - 1, today.month, today.day),
    ),
    ChartRange.all => null,
  };
}

typedef SeriesQuery = ({String id, ExerciseMetric metric, ChartRange range});

final exerciseSeriesProvider = FutureProvider.autoDispose
    .family<List<ChartPoint>, SeriesQuery>((ref, query) {
      ref.watch(historyRevisionProvider);
      return ref
          .watch(exerciseInsightsRepositoryProvider)
          .series(
            query.id,
            query.metric,
            fromDay: query.range.firstDay(
              dateFromEpochDay(ref.watch(todayProvider)),
            ),
          );
    });

final exerciseRecordsProvider = FutureProvider.autoDispose
    .family<List<PersonalRecord>, String>((ref, id) {
      ref.watch(historyRevisionProvider);
      return ref.watch(exerciseInsightsRepositoryProvider).currentRecords(id);
    });

final setRecordsProvider = FutureProvider.autoDispose.family<
  List<({int reps, double weightKg, DateTime date, String workoutId})>,
  String
>((ref, id) {
  ref.watch(historyRevisionProvider);
  return ref.watch(exerciseInsightsRepositoryProvider).bestWeightByReps(id);
});

typedef HistoryPage = ({List<ExerciseSession> sessions, bool hasMore});

final exerciseHistoryProvider = AsyncNotifierProvider.autoDispose
    .family<ExerciseHistoryNotifier, HistoryPage, String>(
      ExerciseHistoryNotifier.new,
    );

class ExerciseHistoryNotifier
    extends AutoDisposeFamilyAsyncNotifier<HistoryPage, String> {
  static const pageSize = 20;

  Future<HistoryPage>? _loading;

  @override
  Future<HistoryPage> build(String arg) async {
    ref.watch(historyRevisionProvider);
    // Drops a page that belongs to the old list or arrives after disposal.
    ref.onDispose(() => _loading = null);
    final sessions = await ref
        .watch(exerciseInsightsRepositoryProvider)
        .history(arg, limit: pageSize);
    return (sessions: sessions, hasMore: sessions.length >= pageSize);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || _loading != null) return;
    final request = _loading = _next(current);
    try {
      final next = await request;
      if (identical(_loading, request)) state = AsyncData(next);
    } finally {
      if (identical(_loading, request)) _loading = null;
    }
  }

  Future<HistoryPage> _next(HistoryPage current) async {
    final more = await ref
        .read(exerciseInsightsRepositoryProvider)
        .history(arg, before: current.sessions.last.startedAt, limit: pageSize);
    return (
      sessions: [...current.sessions, ...more],
      hasMore: more.length >= pageSize,
    );
  }
}
