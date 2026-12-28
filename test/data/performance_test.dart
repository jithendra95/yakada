import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/data/repositories/drift_active_workout_repository.dart';
import 'package:yakada/data/repositories/drift_workout_repository.dart';

import '../helpers/big_history.dart';
import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

void main() {
  Future<String> plan(TestEnv env, String sql, List<Variable> args) async {
    final rows =
        await env.db
            .customSelect('EXPLAIN QUERY PLAN $sql', variables: args)
            .get();
    return rows.map((r) => r.read<String>('detail')).join('\n');
  }

  test('history paging walks its index without a sort', () async {
    final env = await createEnv();
    final result = await plan(
      env,
      DriftWorkoutRepository.pageSql(hasCursor: true),
      [Variable.withInt(0), Variable.withString(''), Variable.withInt(30)],
    );
    expect(result, contains('workouts_page'));
    expect(result, isNot(contains('TEMP B-TREE')));
  });

  test('previous-set lookup uses the exercise index', () async {
    final env = await createEnv();
    final result = await plan(
      env,
      DriftActiveWorkoutRepository.previousSessionSql(sameRoutine: false),
      [Variable.withString(bench.id)],
    );
    expect(result, contains('workout_exercises_exercise'));
    expect(result, isNot(contains('SCAN we')));
  });

  test('1,500 workouts recompute and page', () async {
    final env = await createEnv();
    await insertBigHistory(env.db);
    await env.container.read(derivedDataServiceProvider).recomputeAll();
    expect(await env.workouts.count(), 1500);
    final page = await env.workouts.page();
    expect(page, hasLength(30));
    expect(page.first.workout.id, 'big_w1499');
    expect(page.first.workout.totals.workingVolumeKg, greaterThan(0));
    final previous = await env.active.previousSets([bench.id]);
    expect(previous[bench.id], hasLength(4));
  });
}
