import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/import/hevy_exercises.dart';
import 'package:yakada/data/seed/seed_data.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/hevy_export.dart';

void main() {
  final library =
      parseSeedExercises(
        File('assets/data/exercises.json').readAsStringSync(),
      ).exercises;

  ExerciseTarget match(
    String title, {
    Object kg = '',
    Object reps = '',
    Object km = '',
    Object seconds = '',
    List<Exercise> own = const [],
  }) =>
      matchExercises(
        parseRows([
          hevyRow(
            exercise: title,
            kg: kg,
            reps: reps,
            km: km,
            seconds: seconds,
          ),
        ]),
        [...library, ...own],
      ).values.single;

  Exercise custom(String name, ExerciseType type, {bool isArchived = false}) =>
      Exercise(
        id: 'own_${type.name}_$isArchived',
        name: name,
        equipment: Equipment.other,
        type: type,
        primaryMuscle: Muscle.other,
        isCustom: true,
        isArchived: isArchived,
      );

  test('every alias is needed and names a built-in exercise', () {
    final ids = {for (final e in library) e.id};
    final names = {for (final e in library) exerciseKey(e.name)};
    for (final MapEntry(key: title, value: id) in hevyAliases.entries) {
      expect(exerciseKey(title), title);
      expect(ids, contains(id), reason: title);
      expect(names, isNot(contains(title)), reason: 'exact match');
    }
  });

  test('punctuation and case do not matter', () {
    expect(match('Push Up', reps: 10).exercise.id, 'ex_push_up');
    expect(
      match('LAT PULLDOWN (cable)', kg: 50, reps: 10).exercise.id,
      'ex_cable_lat_pulldown',
    );
  });

  test('the alias table covers other wording', () {
    expect(
      match('Squat (Barbell)', kg: 100, reps: 5).exercise.id,
      'ex_barbell_back_squat',
    );
    expect(
      match('Pull Up (Assisted)', kg: 20, reps: 8).exercise.id,
      'ex_machine_assisted_pull_up',
    );
  });

  test('similar titles stay separate', () {
    for (final title in [
      'Hack Squat',
      'Shoulder Press (Dumbbell)',
      'Preacher Curl (Barbell)',
      'Triceps Dip (Weighted)',
      'Leg Press Horizontal (Machine)',
    ]) {
      final target = match(title, kg: 20, reps: 8);
      expect(target.isNew, isTrue, reason: title);
      expect(target.exercise.name, title);
    }
  });

  test('a type that hides values is no match', () {
    // Our air bike has a time only.
    final target = match('Air Bike', km: 5, seconds: 600);
    expect(target.isNew, isTrue);
    expect(target.exercise.type, ExerciseType.distanceDuration);
    expect(target.exercise.name, 'Air Bike (Distance & duration)');
    expect(match('Air Bike', km: 0, seconds: 600).exercise.id, 'ex_air_bike');
    // A repeated import finds the exercise it created.
    final again = match(
      'Air Bike',
      km: 5,
      seconds: 600,
      own: [target.exercise],
    );
    expect(again.isNew, isFalse);
    expect(again.exercise, target.exercise);
  });

  test("the user's own exercise wins, archived ones come last", () {
    final own = custom('Push up', ExerciseType.bodyweightReps);
    expect(match('Push Up', reps: 5, own: [own]).exercise, own);
    final old = custom(
      'Push up',
      ExerciseType.bodyweightReps,
      isArchived: true,
    );
    expect(match('Push Up', reps: 5, own: [old]).exercise.id, 'ex_push_up');
    final hidden = custom('Zercher', ExerciseType.weightReps, isArchived: true);
    expect(match('Zercher', kg: 5, reps: 5, own: [hidden]).exercise, hidden);
  });

  test('every mix of values finds its own draft again', () {
    for (var mask = 1; mask < 16; mask++) {
      ExerciseTarget go([List<Exercise> own = const []]) => match(
        'Odd Thing',
        kg: mask & 1 > 0 ? 5 : '',
        reps: mask & 2 > 0 ? 5 : '',
        km: mask & 4 > 0 ? 5 : '',
        seconds: mask & 8 > 0 ? 5 : '',
        own: own,
      );
      final draft = go();
      expect(draft.isNew, isTrue);
      expect(go([draft.exercise]).isNew, isFalse, reason: 'mask $mask');
    }
  });

  test('infers type, equipment, and muscle from the title', () {
    final squat = match('Zercher Squat (Barbell)', kg: 50, reps: 5).exercise;
    expect(squat.type, ExerciseType.weightReps);
    expect(squat.equipment, Equipment.barbell);
    expect(squat.primaryMuscle, Muscle.quadriceps);
    expect(
      match('Crunch (Weighted)', kg: 5, reps: 5).exercise.type,
      ExerciseType.weightedBodyweight,
    );
    expect(
      match('Chin Up (Assisted)', kg: 5, reps: 5).exercise.type,
      ExerciseType.assistedBodyweight,
    );
    for (final (title, muscle) in [
      ('Squat Row', Muscle.upperBack),
      ('Lying Neck Curls', Muscle.neck),
      ('Standing Leg Curls', Muscle.hamstrings),
      ('Single Leg Extensions', Muscle.quadriceps),
      ('Triceps Extension (Barbell)', Muscle.triceps),
      ('Chest Supported Y Raise (Dumbbell)', Muscle.other),
      ('Chest Supported Reverse Fly (Dumbbell)', Muscle.shoulders),
      ('Lateral Leg Raises', Muscle.abductors),
      ('Treadmill', Muscle.cardio),
      ('Kniebeuge', Muscle.other),
    ]) {
      expect(inferMuscle(title), muscle, reason: title);
    }
  });
}
