import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/derived/derived_data_service.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

class _FailingDerivedData extends DerivedDataService {
  _FailingDerivedData(super.db) : super(includeWarmups: () async => false);

  @override
  Future<void> recomputeAll() async => throw StateError('Disk full');
}

void main() {
  int day(int d) => epochDayOf(DateTime(2025, 5, d));
  MeasurementEntry weight(int d, double kg) =>
      MeasurementEntry(day: day(d), values: {BodyMetric.bodyWeight: kg});

  group('measurements', () {
    test('a second entry on one day replaces the first', () async {
      final env = await createEnv();
      await env.measurements.save(weight(1, 80));
      final second = MeasurementEntry(
        day: day(1),
        values: const {BodyMetric.waist: 0.82, BodyMetric.bodyFat: 15},
        note: 'Morning',
      );
      await env.measurements.save(second);
      await env.measurements.save(weight(3, 81));
      expect(await env.measurements.getDay(day(1)), second);
      expect(await env.measurements.watchAll().first, [weight(3, 81), second]);
      await env.measurements.delete(day(3));
      expect(await env.measurements.watchAll().first, [second]);
      expect(await env.measurements.getDay(day(3)), isNull);
    });

    test(
      'body weight comes from the latest entry on or before a day',
      () async {
        final env = await createEnv();
        await env.measurements.save(weight(5, 80));
        await env.measurements.save(weight(10, 82));
        expect(await env.measurements.bodyWeightOn(day(4)), isNull);
        expect(await env.measurements.bodyWeightOn(day(5)), 80);
        expect(await env.measurements.bodyWeightOn(day(9)), 80);
        expect(await env.measurements.bodyWeightOn(day(20)), 82);
      },
    );

    test('a change updates workouts until the next entry', () async {
      final env = await createEnv();
      final ids = [
        for (final d in [1, 5, 8, 12])
          await env.logWorkout([
            makeItem(pullUp, [makeSet(reps: 10)]),
          ], startedAt: DateTime(2025, 5, d, 9)),
      ];
      Future<List<double>> volumes() async => [
        for (final id in ids)
          (await env.workouts.getDetail(id))!.workout.totals.workingVolumeKg,
      ];
      expect(await volumes(), [0, 0, 0, 0]);
      await env.measurements.save(weight(10, 90));
      expect(await volumes(), [0, 0, 0, 900]);
      final revision = env.historyRevision;
      await env.measurements.save(weight(5, 80));
      expect(await volumes(), [0, 800, 800, 900]);
      expect(env.historyRevision, revision + 1);
      await env.measurements.delete(day(5));
      expect(await volumes(), [0, 0, 0, 900]);
    });

    test('other metrics leave the history alone', () async {
      final env = await createEnv();
      await env.logWorkout([
        makeItem(pullUp, [makeSet(reps: 10)]),
      ]);
      final revision = env.historyRevision;
      await env.measurements.save(
        MeasurementEntry(day: day(1), values: const {BodyMetric.waist: 0.8}),
      );
      expect(env.historyRevision, revision);
    });
  });

  group('settings', () {
    test('changes persist next to the seed version', () async {
      final env = await createEnv();
      await env.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(weightUnit: WeightUnit.lb));
      final stored =
          await env.container.read(settingsRepositoryProvider).load();
      expect(stored.weightUnit, WeightUnit.lb);
      await env.container.read(seedServiceProvider).ensureSeeded();
      expect(await env.exercises.watchAll().first, isNotEmpty);
    });

    test('a failed recompute keeps the old warm-up setting', () async {
      final env = await TestEnv.create(
        overrides: [
          derivedDataServiceProvider.overrideWith(
            (ref) => _FailingDerivedData(ref.watch(databaseProvider)),
          ),
        ],
      );
      addTearDown(env.dispose);
      await expectLater(
        env.container
            .read(settingsProvider.notifier)
            .update((s) => s.copyWith(includeWarmups: true)),
        throwsStateError,
      );
      final stored =
          await env.container.read(settingsRepositoryProvider).load();
      expect(stored.includeWarmups, isFalse);
      expect(env.container.read(settingsProvider).includeWarmups, isFalse);
    });

    test('a corrupt row falls back to its default', () async {
      final env = await createEnv();
      await env.db
          .into(env.db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(key: 'theme', value: '{oops'),
          );
      final stored =
          await env.container.read(settingsRepositoryProvider).load();
      expect(stored, const AppSettings());
    });
  });
}
