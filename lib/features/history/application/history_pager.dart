import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';

class HistoryPage {
  const HistoryPage({
    required this.items,
    required this.hasMore,
    this.failed = false,
  });

  /// Newest first.
  final List<WorkoutSummary> items;
  final bool hasMore;

  /// The last request for more items failed.
  final bool failed;
}

final historyPagerProvider = AsyncNotifierProvider<HistoryPager, HistoryPage>(
  HistoryPager.new,
);

/// Loads completed workouts page by page with a keyset cursor.
class HistoryPager extends AsyncNotifier<HistoryPage> {
  static const pageSize = 30;

  /// A changed history reloads as many items as the list already showed, so
  /// the scroll position stays valid.
  int _shown = pageSize;
  int _generation = 0;
  bool _isLoading = false;

  @override
  Future<HistoryPage> build() async {
    ref.watch(historyRevisionProvider);
    final repository = ref.watch(workoutRepositoryProvider);
    final generation = ++_generation;
    _isLoading = false;
    final limit = max(pageSize, _shown);
    final items = await repository.page(limit: limit);
    if (generation == _generation) _shown = items.length;
    return HistoryPage(items: items, hasMore: items.length == limit);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (_isLoading || state.isLoading || current == null || !current.hasMore) {
      return;
    }
    final generation = _generation;
    _isLoading = true;
    HistoryPage next;
    try {
      final last = current.items.last.workout;
      final more = await ref
          .read(workoutRepositoryProvider)
          .page(before: (startedAt: last.startedAt, id: last.id));
      next = HistoryPage(
        items: [...current.items, ...more],
        hasMore: more.length == pageSize,
      );
    } catch (_) {
      next = HistoryPage(items: current.items, hasMore: true, failed: true);
    }
    // A reload during the request already has newer items.
    if (generation != _generation) return;
    _isLoading = false;
    _shown = next.items.length;
    state = AsyncData(next);
  }
}
