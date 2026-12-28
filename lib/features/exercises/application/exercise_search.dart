import '../../../domain/domain.dart';
import '../../../shared/format/labels.dart';

/// Lower case, with punctuation as spaces.
String normaliseSearch(String text) =>
    text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .trim();

class _Entry {
  _Entry(this.exercise) : name = normaliseSearch(exercise.name) {
    words =
        ' $name ${normaliseSearch(exercise.equipment.label)}'
        ' ${normaliseSearch(exercise.primaryMuscle.label)}';
    compactName = name.replaceAll(' ', '');
  }

  final Exercise exercise;
  final String name;
  late final String words;

  /// Lets "pushup" find "Push-up".
  late final String compactName;

  /// Terms match the start of a word, so "lat" does not find "plate".
  bool matches(String term) =>
      words.contains(' $term') || term.length > 4 && compactName.contains(term);
}

/// Holds prepared search text, so each keystroke only compares strings.
class ExerciseIndex {
  ExerciseIndex(List<Exercise> exercises)
    : _entries = [for (final e in exercises) _Entry(e)];

  final List<_Entry> _entries;

  /// Every word of [query] must match the name, the equipment, or the primary
  /// muscle. Names that start with the query come first. Otherwise the input
  /// order stays.
  List<Exercise> search({
    String query = '',
    Equipment? equipment,
    Muscle? muscle,
  }) {
    final text = normaliseSearch(query);
    final terms = [
      for (final t in text.split(' '))
        // "curls" finds "Curl".
        if (t.length > 2 && t.endsWith('s') && !t.endsWith('ss'))
          t.substring(0, t.length - 1)
        else if (t.isNotEmpty)
          t,
    ];
    final ranked = [<Exercise>[], <Exercise>[], <Exercise>[]];
    for (final entry in _entries) {
      final e = entry.exercise;
      if (equipment != null && e.equipment != equipment) continue;
      // Secondary muscles count for the filter, but rank last.
      if (muscle != null &&
          e.primaryMuscle != muscle &&
          !e.secondaryMuscles.contains(muscle)) {
        continue;
      }
      if (!terms.every(entry.matches)) continue;
      final rank =
          muscle != null && e.primaryMuscle != muscle
              ? 2
              : terms.isEmpty || entry.name.startsWith(terms.first)
              ? 0
              : 1;
      ranked[rank].add(e);
    }
    return [for (final group in ranked) ...group];
  }
}
