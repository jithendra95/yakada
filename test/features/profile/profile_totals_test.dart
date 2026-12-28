import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/profile/application/profile_totals.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('totals and streaks follow the history', () async {
    final env = await createEnv();
    final sub = env.container.listen(profileTotalsProvider, (_, _) {});
    addTearDown(sub.close);
    Future<ProfileTotals> read() =>
        env.container.read(profileTotalsProvider.future);
    expect((await read()).totals.workouts, 0);
    expect((await read()).currentStreak, 0);

    final ids = [
      for (final weeksAgo in [5, 4, 3, 1, 0])
        await env.logWorkout([
          makeItem(bench, [makeSet(kg: 100, reps: 5)]),
        ], startedAt: env.now.subtract(Duration(days: weeksAgo * 7))),
    ];
    var value = await read();
    expect(value.totals.workouts, 5);
    expect(value.totals.volumeKg, 2500);
    expect(value.currentStreak, 2);
    expect(value.longestStreak, 3);

    await env.workouts.delete(ids.last);
    value = await read();
    expect(value.totals.workouts, 4);
  });

  test('the streak ends when the app resumes weeks later', () async {
    final env = await createEnv();
    final sub = env.container.listen(profileTotalsProvider, (_, _) {});
    addTearDown(sub.close);
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 100, reps: 5)]),
    ]);
    Future<ProfileTotals> read() =>
        env.container.read(profileTotalsProvider.future);
    expect((await read()).currentStreak, 1);
    env.advance(const Duration(days: 21));
    resumeApp();
    expect((await read()).currentStreak, 0);
  });

  testWidgets('the profile links to measurements with the latest weight', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialLocation: Routes.profile,
      prepare: (env) async {
        await env.measurements.save(
          const MeasurementEntry(
            day: 20000,
            values: {BodyMetric.bodyWeight: 81.5},
          ),
        );
        await env.measurements.save(
          const MeasurementEntry(day: 20001, values: {BodyMetric.waist: 0.8}),
        );
      },
    );
    expect(find.textContaining('Finish your first workout'), findsOneWidget);
    await tester.ensureVisible(find.text('Body weight 81.5 kg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Body weight 81.5 kg'));
    await tester.pumpAndSettle();
    expect(find.text('Entries'), findsOneWidget);
  });
}
