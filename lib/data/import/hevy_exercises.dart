import '../../domain/domain.dart';
import '../../shared/format/labels.dart';
import 'hevy_parser.dart';

/// Hevy titles whose words differ from ours, in the form of [exerciseKey].
///
/// List a title only if both names mean the same movement with the same
/// equipment. Any other title becomes a custom exercise, because a wrong match
/// mixes two histories.
const hevyAliases = {
  // Chest
  'bench press close grip barbell': 'ex_barbell_close_grip_bench_press',
  'butterfly pec deck': 'ex_machine_pec_deck',
  'cable fly crossovers': 'ex_cable_chest_fly',
  'low cable fly crossovers': 'ex_cable_low_to_high_fly',
  'plate squeeze svend press': 'ex_plate_svend_press',
  'incline push ups': 'ex_incline_push_up',
  'pike pushup': 'ex_pike_push_up',
  'push up weighted': 'ex_weighted_push_up',
  'chest dip assisted': 'ex_machine_assisted_dip',
  'chest dip weighted': 'ex_weighted_dip',
  'ring dips': 'ex_ring_dip',
  // Back
  'dumbbell row': 'ex_dumbbell_single_arm_row',
  'chest supported incline row dumbbell': 'ex_dumbbell_chest_supported_row',
  'seated cable row v grip cable': 'ex_cable_seated_row',
  't bar row': 'ex_barbell_t_bar_row',
  'low row suspension': 'ex_suspension_row',
  'lat pulldown close grip cable': 'ex_cable_close_grip_lat_pulldown',
  'straight arm lat pulldown cable': 'ex_cable_straight_arm_pulldown',
  'wide pull up': 'ex_wide_grip_pull_up',
  'pull up assisted': 'ex_machine_assisted_pull_up',
  'pull up weighted': 'ex_weighted_pull_up',
  'face pull': 'ex_cable_face_pull',
  'band pullaparts': 'ex_band_pull_apart',
  'rack pull': 'ex_barbell_rack_pull',
  'back extension hyperextension': 'ex_back_extension',
  'back extension weighted hyperextension': 'ex_weighted_back_extension',
  // Shoulders
  'standing military press barbell': 'ex_barbell_overhead_press',
  'seated overhead press dumbbell': 'ex_dumbbell_seated_shoulder_press',
  'seated shoulder press machine': 'ex_machine_shoulder_press',
  'kettlebell shoulder press': 'ex_kettlebell_overhead_press',
  'single arm landmine press barbell': 'ex_barbell_landmine_press',
  'push press': 'ex_barbell_push_press',
  'plate front raise': 'ex_plate_front_raise',
  'rear delt reverse fly dumbbell': 'ex_dumbbell_rear_delt_fly',
  'rear delt reverse fly machine': 'ex_machine_rear_delt_fly',
  // Arms
  'ez bar biceps curl': 'ex_ez_bar_curl',
  'seated incline curl dumbbell': 'ex_dumbbell_incline_curl',
  'concentration curl': 'ex_dumbbell_concentration_curl',
  'triceps pushdown': 'ex_cable_triceps_pushdown',
  'triceps rope pushdown': 'ex_cable_rope_pushdown',
  'seated wrist curl barbell': 'ex_barbell_wrist_curl',
  // Core
  'cable crunch': 'ex_cable_crunch',
  'ab wheel': 'ex_ab_wheel_rollout',
  'sit up weighted': 'ex_weighted_sit_up',
  'russian twist bodyweight': 'ex_russian_twist',
  'cable core pallof press': 'ex_cable_pallof_press',
  'cable core palloff press': 'ex_cable_pallof_press',
  'l sit hold': 'ex_l_sit',
  // Legs
  'squat barbell': 'ex_barbell_back_squat',
  'squat bodyweight': 'ex_air_squat',
  'front squat': 'ex_barbell_front_squat',
  'overhead squat': 'ex_barbell_overhead_squat',
  'goblet squat': 'ex_dumbbell_goblet_squat',
  'kettlebell goblet squat': 'ex_kettlebell_goblet_squat',
  'lunge': 'ex_bodyweight_lunge',
  'dumbbell step up': 'ex_dumbbell_step_up',
  'deadlift trap bar': 'ex_trap_bar_deadlift',
  'sumo deadlift': 'ex_barbell_sumo_deadlift',
  'nordic hamstrings curls': 'ex_nordic_curl',
  'glute ham raise': 'ex_machine_glute_ham_raise',
  'cable pull through': 'ex_cable_pull_through',
  'standing cable glute kickbacks': 'ex_cable_glute_kickback',
  'lateral band walks': 'ex_band_lateral_walk',
  'seated calf raise': 'ex_machine_seated_calf_raise',
  'standing calf raise': 'ex_calf_raise',
  'single leg standing calf raise dumbbell':
      'ex_dumbbell_single_leg_calf_raise',
  // Full body and cardio
  'power clean': 'ex_barbell_power_clean',
  'power snatch': 'ex_barbell_power_snatch',
  'clean and jerk': 'ex_barbell_clean_and_jerk',
  'dumbbell snatch': 'ex_dumbbell_snatch',
  'kettlebell swing': 'ex_kettlebell_swing',
  'kettlebell turkish get up': 'ex_kettlebell_turkish_get_up',
  'ball slams': 'ex_medicine_ball_slam',
  'elliptical trainer': 'ex_elliptical',
};

/// Lower-case words without punctuation. "Push-Up" equals "Push Up".
String exerciseKey(String name) {
  final key = name.toLowerCase().replaceAll(_notWord, ' ').trim();
  return key.isEmpty ? name.trim() : key;
}

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// The ID of the custom exercise for a title. It stays the same after the user
/// renames the exercise, so the next import finds it.
String hevyExerciseId(String key, ExerciseType type) =>
    'hevy_ex_${stableHash(key)}_${type.name}';

/// Where the sets of one title go.
class ExerciseTarget {
  const ExerciseTarget(this.exercise, {this.isNew = false});

  final Exercise exercise;
  final bool isNew;
}

/// Finds or drafts an exercise for each title of [file], by [exerciseKey].
///
/// The order is: the exercise of an earlier import, the user's own exercise of
/// that name, the built-in one, then [hevyAliases]. A candidate counts only if
/// its type shows as many of the used values as any type can. [library]
/// includes archived exercises.
Map<String, ExerciseTarget> matchExercises(
  ImportFile file,
  List<Exercise> library,
) {
  final used = <String, Set<SetField>>{};
  final titles = <String, String>{};
  for (final workout in file.workouts) {
    for (final item in workout.exercises) {
      final key = exerciseKey(item.title);
      titles.putIfAbsent(key, () => item.title);
      final fields = used[key] ??= {};
      for (final set in item.sets) {
        for (final field in SetField.values) {
          // Some exports write 0 for a value that does not apply.
          if ((set.values[field] ?? 0) != 0) fields.add(field);
        }
      }
    }
  }

  final byId = {for (final e in library) e.id: e};
  final byName = <String, List<Exercise>>{};
  for (final e in library) {
    (byName[exerciseKey(e.name)] ??= []).add(e);
  }
  final names = {
    for (final e in library)
      if (!e.isArchived) exerciseKey(e.name),
  };

  ExerciseTarget target(String key, Set<SetField> fields) {
    int covered(ExerciseType type) => type.fields.where(fields.contains).length;
    final best = ExerciseType.values
        .map(covered)
        .reduce((a, b) => a > b ? a : b);
    final named = byName[key] ?? const <Exercise>[];
    final candidates = [
      for (final type in ExerciseType.values) byId[hevyExerciseId(key, type)],
      ...named.where((e) => e.isCustom && !e.isArchived),
      ...named.where((e) => !e.isCustom),
      byId[hevyAliases[key]],
      ...named.where((e) => e.isCustom && e.isArchived),
    ];
    for (final candidate in candidates.nonNulls) {
      if (covered(candidate.type) == best) return ExerciseTarget(candidate);
    }
    final title = titles[key]!;
    final type = inferType(title, fields);
    return ExerciseTarget(
      Exercise(
        id: hevyExerciseId(key, type),
        // An exercise with this name exists, but it cannot show the values.
        name: names.contains(key) ? '$title (${type.label})' : title,
        equipment: inferEquipment(title),
        type: type,
        primaryMuscle: inferMuscle(title),
        isCustom: true,
      ),
      isNew: true,
    );
  }

  return {
    for (final MapEntry(:key, value: fields) in used.entries)
      key: target(key, fields),
  };
}

/// The type that shows most of the [used] values. The title decides only
/// between types with the same inputs.
ExerciseType inferType(String title, Set<SetField> used) {
  final words = exerciseKey(title).split(' ');
  final weightAndReps =
      words.contains('weighted')
          ? ExerciseType.weightedBodyweight
          : words.contains('assisted')
          ? ExerciseType.assistedBodyweight
          : ExerciseType.weightReps;
  final hasWeight = used.contains(SetField.weight);
  final isCardio = used.containsAll(const [
    SetField.distance,
    SetField.duration,
  ]);
  if (used.contains(SetField.reps) && (hasWeight || !isCardio)) {
    return hasWeight ? weightAndReps : ExerciseType.bodyweightReps;
  }
  if (used.contains(SetField.distance)) {
    return hasWeight
        ? ExerciseType.weightDistance
        : ExerciseType.distanceDuration;
  }
  if (used.contains(SetField.duration)) {
    return hasWeight ? ExerciseType.durationWeight : ExerciseType.duration;
  }
  return weightAndReps;
}

Equipment inferEquipment(String title) {
  final words = exerciseKey(title).split(' ').toSet();
  for (final (word, equipment) in const [
    ('barbell', Equipment.barbell),
    ('dumbbell', Equipment.dumbbell),
    ('kettlebell', Equipment.kettlebell),
    ('cable', Equipment.cable),
    ('machine', Equipment.machine),
    ('smith', Equipment.machine),
    ('band', Equipment.band),
    ('suspension', Equipment.suspension),
    ('plate', Equipment.plate),
  ]) {
    if (words.contains(word)) return equipment;
  }
  return Equipment.other;
}

// The strings are patterns, so a space between the parts would break them.
// ignore_for_file: missing_whitespace_between_adjacent_strings

/// The first rule that fits wins, so narrow rules come first.
final _muscleRules = [
  for (final (words, muscle) in const [
    (
      'running|walking|treadmill|cycling|bike|elliptical|rowing machine|'
          'swimming|hiking|spinning|stair machine|jump rope|skating|skiing|'
          'sprints?|aerobics|boxing|hiit',
      Muscle.cardio,
    ),
    ('neck', Muscle.neck),
    ('burpees?|clean|snatch|thruster', Muscle.fullBody),
    ('calf|calves', Muscle.calves),
    ('wrist|forearms?', Muscle.forearms),
    ('triceps?|skullcrushers?|jm press', Muscle.triceps),
    (
      'leg curls?|hamstrings?|romanian|straight leg deadlift|good morning',
      Muscle.hamstrings,
    ),
    ('biceps?|curls?', Muscle.biceps),
    ('abduction|lateral leg raises?|clamshells?', Muscle.abductors),
    ('adduction', Muscle.adductors),
    ('glutes?|hip thrusts?|fire hydrants?', Muscle.glutes),
    ('back extension|hyperextension', Muscle.lowerBack),
    ('shrugs?|upright row', Muscle.traps),
    (
      'shoulder press|overhead press|military press|lateral raises?|'
          'front raises?|rear delt|rear deltoid|reverse fly',
      Muscle.shoulders,
    ),
    ('pulldowns?|pull ups?|chin ups?', Muscle.lats),
    ('rows?', Muscle.upperBack),
    (
      'crunch|crunches|sit ups?|plank|leg raises?|knee raises?|'
          'russian twist|oblique|ab|abs|core',
      Muscle.abdominals,
    ),
    ('squats?|lunges?|leg press|leg extensions?|step ups?', Muscle.quadriceps),
    ('bench press|chest (?:press|fly|flys|dip)|push ups?', Muscle.chest),
  ])
    (RegExp('(?:^| )(?:$words)(?: |\$)'), muscle),
];

Muscle inferMuscle(String title) {
  final key = exerciseKey(title);
  for (final (rule, muscle) in _muscleRules) {
    if (rule.hasMatch(key)) return muscle;
  }
  return Muscle.other;
}
