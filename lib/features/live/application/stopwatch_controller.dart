import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

/// The set that is being timed. `baseSeconds` was on the clock at the start.
typedef RunningStopwatch =
    ({String setId, DateTime startedAt, int baseSeconds});

final stopwatchProvider =
    NotifierProvider<StopwatchController, RunningStopwatch?>(
      StopwatchController.new,
    );

/// Times one duration set. It lives outside the row, so scrolling and
/// minimising do not stop it.
class StopwatchController extends Notifier<RunningStopwatch?> {
  @override
  RunningStopwatch? build() {
    ref.watch(activeWorkoutIdProvider.select((id) => id.valueOrNull));
    return null;
  }

  void start(String setId, {int baseSeconds = 0}) =>
      state = (
        setId: setId,
        startedAt: ref.read(clockProvider)(),
        baseSeconds: baseSeconds,
      );

  /// Returns the timed set and its total seconds.
  ({String setId, int seconds})? stop() {
    final running = state;
    if (running == null) return null;
    state = null;
    final run = ref.read(clockProvider)().difference(running.startedAt);
    return (
      setId: running.setId,
      seconds: running.baseSeconds + (run.isNegative ? 0 : run.inSeconds),
    );
  }
}
