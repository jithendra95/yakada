import '../../../core/epoch_day.dart';
import '../../../domain/domain.dart';
import '../../../shared/format/formatters.dart';

/// The targets of one set, such as "60 kg × 8–12 reps". Null without targets.
String? targetText(ExerciseType type, SetTargets t, Formatters f) {
  final weight = t.weightKg == null ? null : f.weight(t.weightKg!);
  final parts =
      [
        for (final field in type.fields)
          switch (field) {
            SetField.weight => switch (type) {
              _ when weight == null => null,
              ExerciseType.weightedBodyweight => '+$weight',
              ExerciseType.assistedBodyweight => '−$weight',
              _ => weight,
            },
            SetField.reps => f.repTarget(t),
            SetField.duration =>
              t.durationS == null ? null : f.duration(t.durationS!),
            SetField.distance =>
              t.distanceM == null
                  ? null
                  : f.distance(
                    t.distanceM!,
                    short: type == ExerciseType.weightDistance,
                  ),
          },
      ].nonNulls;
  return parts.isEmpty ? null : parts.join(' × ');
}

typedef SetGroup = ({SetType type, int count, SetTargets targets});

/// Joins neighbouring sets with the same type and targets.
List<SetGroup> groupSets(List<RoutineSet> sets) {
  final groups = <SetGroup>[];
  for (final s in sets) {
    final last = groups.lastOrNull;
    if (last != null && last.type == s.type && last.targets == s.targets) {
      groups.last = (
        type: last.type,
        count: last.count + 1,
        targets: last.targets,
      );
    } else {
      groups.add((type: s.type, count: 1, targets: s.targets));
    }
  }
  return groups;
}

/// "Today", "Yesterday", "5 days ago", or a date after four weeks.
/// [today] is an epoch day.
String relativeDay(DateTime date, int today, Formatters f) {
  final days = today - epochDayOf(date);
  return switch (days) {
    0 => 'Today',
    1 => 'Yesterday',
    > 1 && <= 28 => '$days days ago',
    _ => f.date(date),
  };
}

/// Letters for superset groups in order of appearance: A, B, C.
Map<int, String> supersetLetters(Iterable<int?> groups) {
  final letters = <int, String>{};
  for (final g in groups.nonNulls) {
    letters.putIfAbsent(g, () => String.fromCharCode(65 + letters.length % 26));
  }
  return letters;
}
