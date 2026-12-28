import 'dart:async';

import '../../../domain/domain.dart';
import 'live_state.dart';

/// Writes the live workout to storage, one batch at a time.
///
/// Memory is the source of truth. The queue holds only the IDs of changed rows
/// and reads their values when it writes. Failed rows stay in the queue.
class LiveWriteQueue {
  LiveWriteQueue(
    this._repository, {
    required this.workoutId,
    required LiveState? Function() read,
    required void Function(bool failed) onStatus,
  }) : _read = read,
       _onStatus = onStatus;

  /// Typing waits this long at most, so a crash loses no more than this.
  static const delay = Duration(milliseconds: 250);

  final ActiveWorkoutRepository _repository;
  final String workoutId;
  final LiveState? Function() _read;
  final void Function(bool failed) _onStatus;

  final _sets = <String>{};
  final _exercises = <String>{};
  final _deletedSets = <String>{};
  final _deletedExercises = <String>{};
  bool _header = false;
  bool _dropped = false;
  bool _failed = false;
  Timer? _timer;
  Future<bool> _tail = Future.value(true);

  bool get _isEmpty =>
      !_header &&
      _sets.isEmpty &&
      _exercises.isEmpty &&
      _deletedSets.isEmpty &&
      _deletedExercises.isEmpty;

  void mark({
    Iterable<String> sets = const [],
    Iterable<String> exercises = const [],
    Iterable<String> deletedSets = const [],
    Iterable<String> deletedExercises = const [],
    bool header = false,
    bool now = true,
  }) {
    if (_dropped) return;
    _sets.addAll(sets);
    _exercises.addAll(exercises);
    _deletedSets.addAll(deletedSets);
    _deletedExercises.addAll(deletedExercises);
    _header |= header;
    if (now) {
      unawaited(flush());
    } else {
      // Later keystrokes do not restart the timer.
      _timer ??= Timer(delay, flush);
    }
  }

  /// Returns false if changes remain unsaved.
  Future<bool> flush() {
    _timer?.cancel();
    _timer = null;
    return _tail = _tail.then((_) => _drain());
  }

  /// Forgets all pending writes. Call it when the workout is gone.
  void drop() {
    _dropped = true;
    _timer?.cancel();
    _timer = null;
  }

  Future<bool> _drain() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      if (_dropped || _isEmpty) return true;
      try {
        await _write();
        _setFailed(false);
        return true;
      } catch (_) {
        if (_dropped || !await _isActive()) {
          drop();
          return true;
        }
      }
    }
    _setFailed(true);
    return false;
  }

  void _setFailed(bool value) {
    if (_dropped || value == _failed) return;
    _failed = value;
    _onStatus(value);
  }

  Future<bool> _isActive() async {
    try {
      return (await _repository.load())?.workout.id == workoutId;
    } catch (_) {
      // Storage is unavailable, so nothing shows that the workout is gone.
      return true;
    }
  }

  Future<void> _write() async {
    final state = _read();
    if (state == null) return;
    final sets = {..._sets};
    final exercises = {..._exercises};
    final deletedSets = {..._deletedSets};
    final deletedExercises = {..._deletedExercises};
    final header = _header;
    _sets.clear();
    _exercises.clear();
    _deletedSets.clear();
    _deletedExercises.clear();
    _header = false;

    try {
      // `upsertExercises` attaches rows to whichever workout is active. A new
      // one can replace ours before the active ID reaches this isolate.
      if (exercises.isNotEmpty && !await _isActive()) return drop();
      // An undo can bring a row back before its delete runs.
      final goneSets = [
        for (final id in deletedSets)
          if (!state.sets.containsKey(id)) id,
      ];
      final goneExercises = [
        for (final id in deletedExercises)
          if (!state.exercises.containsKey(id)) id,
      ];
      if (goneSets.isNotEmpty) await _repository.deleteSets(goneSets);
      if (goneExercises.isNotEmpty) {
        await _repository.deleteExercises(goneExercises);
      }
      if (header) await _repository.saveHeader(state.workout);
      if (exercises.isNotEmpty) {
        await _repository.upsertExercises([
          for (final e in state.items)
            if (exercises.contains(e.id)) e,
        ]);
      }
      final rows = {
        for (final e in state.items)
          e.id: [
            for (final s in e.sets)
              if (sets.contains(s.id)) s,
          ],
      }..removeWhere((_, value) => value.isEmpty);
      if (rows.isNotEmpty) await _repository.upsertSets(rows);
    } catch (_) {
      _sets.addAll(sets);
      _exercises.addAll(exercises);
      _deletedSets.addAll(deletedSets);
      _deletedExercises.addAll(deletedExercises);
      _header |= header;
      rethrow;
    }
  }
}
