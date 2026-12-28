import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// These lists repeat the domain enum names on purpose: the seed files are a
// contract, so renaming an enum value must not silently change it.
const _types = {
  'weightReps',
  'bodyweightReps',
  'weightedBodyweight',
  'assistedBodyweight',
  'duration',
  'durationWeight',
  'distanceDuration',
  'weightDistance',
};
const _equipment = {
  'none',
  'barbell',
  'dumbbell',
  'kettlebell',
  'machine',
  'cable',
  'plate',
  'band',
  'suspension',
  'other',
};
const _muscles = {
  'chest',
  'upperBack',
  'lats',
  'lowerBack',
  'traps',
  'neck',
  'shoulders',
  'biceps',
  'triceps',
  'forearms',
  'abdominals',
  'quadriceps',
  'hamstrings',
  'glutes',
  'calves',
  'abductors',
  'adductors',
  'cardio',
  'fullBody',
  'other',
};
const _setTypes = {'normal', 'warmup', 'drop', 'failure'};
const _bodyweightTypes = {
  'bodyweightReps',
  'weightedBodyweight',
  'assistedBodyweight',
};
const _maxStepReuse = 3;

typedef _Json = Map<String, dynamic>;

_Json _load(String name) =>
    jsonDecode(File('assets/data/$name').readAsStringSync()) as _Json;

List<_Json> _list(_Json json, String key) =>
    (json[key] as List<dynamic>).cast<_Json>();

void main() {
  late _Json exerciseFile;
  late _Json routineFile;
  late List<_Json> exercises;
  late List<_Json> routines;

  setUpAll(() {
    exerciseFile = _load('exercises.json');
    routineFile = _load('starter_routines.json');
    exercises = _list(exerciseFile, 'exercises');
    routines = _list(routineFile, 'routines');
  });

  test('both files declare a positive integer version', () {
    expect(exerciseFile['version'], allOf(isA<int>(), greaterThan(0)));
    expect(routineFile['version'], allOf(isA<int>(), greaterThan(0)));
  });

  group('exercises', () {
    test('ids and names are unique and well formed', () {
      final ids = [for (final e in exercises) e['id'] as String];
      final names = [
        for (final e in exercises) (e['name'] as String).toLowerCase(),
      ];
      expect(ids.toSet(), hasLength(ids.length));
      expect(names.toSet(), hasLength(names.length));
      expect(
        ids,
        everyElement(matches(RegExp(r'^ex_[a-z0-9]+(_[a-z0-9]+)*$'))),
      );
      expect(names.map((n) => n.trim()), everyElement(isNotEmpty));
    });

    test('enum values are valid', () {
      for (final e in exercises) {
        final id = e['id'] as String;
        expect(_types, contains(e['type']), reason: id);
        expect(_equipment, contains(e['equipment']), reason: id);
        expect(_muscles, contains(e['primary']), reason: id);
        expect(e['bw'], isA<bool>(), reason: id);
      }
    });

    test('secondary muscles are valid, unique and exclude the primary', () {
      for (final e in exercises) {
        final id = e['id'] as String;
        final secondary = (e['secondary'] as List<dynamic>).cast<String>();
        expect(_muscles, containsAll(secondary), reason: id);
        expect(secondary.toSet(), hasLength(secondary.length), reason: id);
        expect(secondary, isNot(contains(e['primary'])), reason: id);
      }
    });

    test(
      'only bodyweight types use body weight, and assisted types always do',
      () {
        for (final e in exercises) {
          final id = e['id'] as String;
          if (e['bw'] == true) {
            expect(_bodyweightTypes, contains(e['type']), reason: id);
          }
          if (e['type'] == 'assistedBodyweight') {
            expect(e['bw'], isTrue, reason: id);
          }
        }
      },
    );

    test('each exercise has 3 to 5 non-empty steps', () {
      for (final e in exercises) {
        final id = e['id'] as String;
        final steps = (e['steps'] as List<dynamic>).cast<String>();
        expect(steps.length, inInclusiveRange(3, 5), reason: id);
        expect(
          steps.map((s) => s.trim()),
          everyElement(isNotEmpty),
          reason: id,
        );
      }
    });

    test('step text is not reused across many exercises', () {
      final counts = <String, int>{};
      for (final e in exercises) {
        for (final step in (e['steps'] as List<dynamic>).cast<String>()) {
          final key = step.trim().toLowerCase();
          counts[key] = (counts[key] ?? 0) + 1;
        }
      }
      counts.removeWhere((_, count) => count <= _maxStepReuse);
      expect(counts, isEmpty);
    });

    test('every muscle, equipment and type is covered', () {
      Set<Object?> used(String key) => {for (final e in exercises) e[key]};
      expect(used('primary'), containsAll(_muscles.difference({'other'})));
      expect(used('equipment'), containsAll(_equipment));
      expect(used('type'), containsAll(_types));
    });
  });

  group('starter routines', () {
    test('ids and names are unique', () {
      for (final key in ['id', 'name']) {
        final values = [for (final r in routines) r[key] as String];
        expect(values, isNotEmpty);
        expect(values, everyElement(isNotEmpty));
        expect(values.toSet(), hasLength(values.length));
      }
    });

    test('exercise ids exist in the library', () {
      final known = {for (final e in exercises) e['id']};
      for (final r in routines) {
        final used = [for (final x in _list(r, 'exercises')) x['exerciseId']];
        expect(used, isNotEmpty, reason: r['id'] as String);
        expect(known, containsAll(used), reason: r['id'] as String);
      }
    });

    test('sets have a valid type and a target that fits the exercise', () {
      final typeById = {for (final e in exercises) e['id']: e['type']};
      for (final r in routines) {
        for (final x in _list(r, 'exercises')) {
          final reason = '${r['id']} ${x['exerciseId']}';
          expect(
            x['restSeconds'],
            allOf(isA<int>(), greaterThan(0)),
            reason: reason,
          );
          final sets = _list(x, 'sets');
          expect(sets, isNotEmpty, reason: reason);
          for (final s in sets) {
            expect(_setTypes, contains(s['type']), reason: reason);
            if (typeById[x['exerciseId']] == 'duration') {
              expect(s['durationS'], greaterThan(0), reason: reason);
              expect(s['repsMin'], isNull, reason: reason);
              expect(s['repsMax'], isNull, reason: reason);
            } else {
              expect(s['durationS'], isNull, reason: reason);
              expect(s['repsMin'], greaterThan(0), reason: reason);
              expect(
                s['repsMax'],
                greaterThanOrEqualTo(s['repsMin'] as int),
                reason: reason,
              );
            }
          }
        }
      }
    });

    test('superset groups have at least two adjacent members', () {
      var groupCount = 0;
      for (final r in routines) {
        final positions = <int, List<int>>{};
        final items = _list(r, 'exercises');
        for (var i = 0; i < items.length; i++) {
          final group = items[i]['superset'] as int?;
          if (group != null) (positions[group] ??= []).add(i);
        }
        groupCount += positions.length;
        for (final p in positions.values) {
          expect(p.length, greaterThan(1), reason: r['id'] as String);
          expect(p.last - p.first, p.length - 1, reason: r['id'] as String);
        }
      }
      expect(groupCount, greaterThan(0));
    });
  });
}
