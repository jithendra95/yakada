import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/history/application/history_pager.dart';

import '../../helpers/big_history.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

/// Fails or waits on demand. Only `page` is in use.
class _FlakyRepository implements WorkoutRepository {
  _FlakyRepository(this._inner);

  final WorkoutRepository _inner;
  bool fail = false;

  @override
  Future<List<WorkoutSummary>> page({
    ({DateTime startedAt, String id})? before,
    int limit = 30,
  }) async {
    if (fail) throw StateError('disk');
    return _inner.page(before: before, limit: limit);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  HistoryPage read(ProviderContainer c) =>
      c.read(historyPagerProvider).requireValue;
  List<String> ids(ProviderContainer c) => [
    for (final s in read(c).items) s.workout.id,
  ];

  test('pages through 1,500 workouts without gaps or duplicates', () async {
    final env = await createEnv();
    await insertBigHistory(env.db);
    // Equal start times inside and across pages test the ID tiebreaker.
    await env.db.customStatement(
      'UPDATE workouts SET started_at = started_at / 864000000 * 864000000',
    );
    final expected = [
      for (final row
          in await env.db
              .customSelect(
                'SELECT id FROM workouts ORDER BY started_at DESC, id DESC',
              )
              .get())
        row.read<String>('id'),
    ];
    final c = env.container;
    await c.read(historyPagerProvider.future);
    expect(ids(c), expected.take(HistoryPager.pageSize));

    var requests = 0;
    while (read(c).hasMore) {
      await c.read(historyPagerProvider.notifier).loadMore();
      expect(++requests, lessThan(60));
    }
    expect(ids(c), expected);
    expect(ids(c).toSet(), hasLength(1500));
  });

  test('simultaneous requests load one page', () async {
    final env = await createEnv();
    await insertBigHistory(env.db, workouts: 100);
    final c = env.container;
    await c.read(historyPagerProvider.future);
    final pager = c.read(historyPagerProvider.notifier);
    await Future.wait([pager.loadMore(), pager.loadMore(), pager.loadMore()]);
    expect(ids(c), hasLength(60));
  });

  test('a deletion keeps the loaded length and drops a stale page', () async {
    final env = await createEnv();
    await insertBigHistory(env.db, workouts: 100);
    final c = env.container;
    final sub = c.listen(historyPagerProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(historyPagerProvider.future);
    final pager = c.read(historyPagerProvider.notifier);
    await pager.loadMore();
    final stale = pager.loadMore();
    await env.workouts.delete('big_w99');
    await stale;
    await c.read(historyPagerProvider.future);
    final loaded = ids(c);
    expect(loaded, isNot(contains('big_w99')));
    expect(loaded.length, greaterThanOrEqualTo(60));
    expect(loaded, [for (var i = 0; i < loaded.length; i++) 'big_w${98 - i}']);
  });

  test('a failed page keeps the items and can retry', () async {
    final env = await createEnv();
    await insertBigHistory(env.db, workouts: 40);
    final flaky = _FlakyRepository(env.workouts);
    final c = ProviderContainer(
      overrides: [workoutRepositoryProvider.overrideWithValue(flaky)],
    );
    addTearDown(c.dispose);
    await c.read(historyPagerProvider.future);
    flaky.fail = true;
    await c.read(historyPagerProvider.notifier).loadMore();
    expect(read(c).failed, isTrue);
    expect(read(c).items, hasLength(30));
    flaky.fail = false;
    await c.read(historyPagerProvider.notifier).loadMore();
    expect(read(c).failed, isFalse);
    expect(read(c).items, hasLength(40));
    expect(read(c).hasMore, isFalse);
  });

  test('a new workout appears first', () async {
    final env = await createEnv();
    final c = env.container;
    final sub = c.listen(historyPagerProvider, (_, _) {});
    addTearDown(sub.close);
    expect((await c.read(historyPagerProvider.future)).items, isEmpty);
    final id = await env.logWorkout([
      makeItem(plank, [makeSet(seconds: 30)]),
    ]);
    await c.read(historyPagerProvider.future);
    expect(ids(c), [id]);
  });
}
