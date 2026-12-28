import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../stats/application/today.dart';

typedef ProfileTotals =
    ({PeriodTotals totals, int currentStreak, int longestStreak});

/// All-time totals and the weekly streak.
final profileTotalsProvider = FutureProvider.autoDispose<ProfileTotals>((
  ref,
) async {
  ref.watch(historyRevisionProvider);
  final stats = ref.watch(statsRepositoryProvider);
  final workouts = ref.watch(workoutRepositoryProvider);
  final firstWeekday = ref.watch(
    settingsProvider.select((s) => s.firstWeekday),
  );
  final today = ref.watch(todayProvider);
  final (totals, days) = await (stats.totals(), workouts.trainedDays()).wait;
  final streak = weeklyStreak(days, today: today, firstWeekday: firstWeekday);
  return (
    totals: totals,
    currentStreak: streak.current,
    longestStreak: streak.longest,
  );
});
