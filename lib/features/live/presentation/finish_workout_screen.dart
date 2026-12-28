import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';
import '../sheets/workout_time_sheet.dart';
import '../widgets/labelled_field.dart';

enum _RoutineChoice { update, keep }

/// The last step before the workout is saved.
class FinishWorkoutScreen extends ConsumerStatefulWidget {
  const FinishWorkoutScreen({super.key});

  @override
  ConsumerState<FinishWorkoutScreen> createState() =>
      _FinishWorkoutScreenState();
}

class _FinishWorkoutScreenState extends ConsumerState<FinishWorkoutScreen> {
  final _title = TextEditingController();
  final _notes = TextEditingController();

  /// The time stands still while the user fills in this screen.
  int? _durationS;
  bool _isSaving = false;

  LiveWorkoutController get _controller =>
      ref.read(liveWorkoutProvider.notifier);

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _initialise(Workout workout) {
    if (_durationS != null) return;
    _durationS = elapsedSeconds(workout.clock, ref.read(clockProvider)());
    _title.text = workout.title;
    _notes.text = workout.notes ?? '';
  }

  Future<void> _editDuration() async {
    final seconds = await showDurationPicker(
      context,
      title: 'Workout duration',
      initialSeconds: _durationS ?? 0,
      showHours: true,
    );
    if (seconds == null || !mounted) return;
    _controller.setElapsedTime(seconds);
    setState(() => _durationS = seconds);
  }

  Future<void> _editStart(DateTime current) async {
    final controller = _controller;
    final start = await pickStart(
      context,
      initial: current,
      now: ref.read(clockProvider)(),
    );
    if (start != null) controller.setStart(start);
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      var updateRoutine = false;
      if (await _controller.routineChanged()) {
        if (!mounted) return;
        final choice = await showActionSheet<_RoutineChoice>(
          context,
          title: 'Update the routine?',
          message:
              'This workout differs from its routine. An update copies the '
              'exercises and sets you completed.',
          actions: const [
            SheetAction(
              value: _RoutineChoice.update,
              label: 'Update routine',
              icon: Icons.sync,
            ),
            SheetAction(
              value: _RoutineChoice.keep,
              label: 'Keep original routine',
              icon: Icons.lock_outline,
            ),
          ],
        );
        if (choice == null) return;
        updateRoutine = choice == _RoutineChoice.update;
      }
      if (!mounted) return;
      final workout = ref.read(liveWorkoutProvider).valueOrNull?.workout;
      if (workout == null) return;
      final title = _title.text.trim();
      final notes = _notes.text.trim();
      final result = await _controller.finish(
        FinishInput(
          title:
              title.isEmpty ? defaultTitle(workout.startedAt.toLocal()) : title,
          notes: notes.isEmpty ? null : notes,
          startedAt: workout.startedAt,
          durationS: _durationS ?? 0,
          photoPath: workout.photoPath,
        ),
        updateRoutine: updateRoutine,
      );
      if (!mounted) return;
      Haptics.celebrate();
      final router = GoRouter.of(context);
      // Leaves Finish and the logger, and keeps the tab below them.
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
      unawaited(router.push(Routes.workoutSummary(result.workoutId)));
      if (!result.routineUpdated) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Workout saved. The routine could not be updated.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      Haptics.error();
      messenger.showSnackBar(
        const SnackBar(content: Text('The workout could not be saved.')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveWorkoutProvider).valueOrNull;
    if (live == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    _initialise(live.workout);
    final format = ref.watch(formattersProvider);
    final includeWarmups = ref.watch(
      settingsProvider.select((s) => s.includeWarmups),
    );
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final canSave = live.completedSets > 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Finish workout')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: Gap.s),
              children: [
                Panel(
                  child: Column(
                    children: [
                      LabelledField(
                        label: 'Title',
                        controller: _title,
                        style: context.textStyles.titleMedium,
                        onChanged: _controller.setTitle,
                      ),
                      const SizedBox(height: Gap.l),
                      Row(
                        children: [
                          Expanded(
                            child: StatTile(
                              label: 'Volume',
                              value: format.volume(
                                live.totals.volumeKg(
                                  includeWarmups: includeWarmups,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: StatTile(
                              label: 'Sets',
                              value:
                                  '${live.totals.sets(includeWarmups: includeWarmups)}',
                            ),
                          ),
                          Expanded(
                            child: StatTile(
                              label: 'Exercises',
                              value:
                                  '${live.items.where((e) => e.sets.any((s) => s.isCompleted)).length}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.s),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.timer_outlined),
                        title: const Text('Duration'),
                        trailing: Text(
                          formatDuration(_durationS ?? 0),
                          style: context.textStyles.titleSmall,
                        ),
                        onTap: _editDuration,
                      ),
                      ListTile(
                        leading: const Icon(Icons.event_outlined),
                        title: const Text('Start'),
                        // Large text shrinks the date before it breaks the label.
                        trailing: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              format.dateTime(live.workout.startedAt),
                              style: context.textStyles.titleSmall,
                            ),
                          ),
                        ),
                        onTap: () => _editStart(live.workout.startedAt),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.s),
                Panel(
                  child: LabelledField(
                    label: 'Description',
                    controller: _notes,
                    hint: 'How did it go?',
                    minLines: 3,
                    maxLines: 8,
                    onChanged: _controller.setWorkoutNotes,
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l),
              child: Column(
                children: [
                  if (!canSave)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.s),
                      child: Text(
                        'Check at least one set before you save.',
                        style: muted,
                      ),
                    ),
                  PrimaryButton(
                    label: 'Save workout',
                    isBusy: _isSaving,
                    onPressed: canSave ? _save : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
