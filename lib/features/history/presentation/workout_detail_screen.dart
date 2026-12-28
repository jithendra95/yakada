import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../stats/widgets/held_async.dart';
import '../../stats/widgets/muscle_split.dart';
import '../../stats/widgets/stat_row.dart';
import '../application/workout_actions.dart';
import '../widgets/superset_label.dart';
import '../widgets/workout_not_found.dart';

class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workoutDetailProvider(workoutId);
    final value = ref.watch(provider);
    final detail = value.valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout'),
        actions: [
          if (detail != null) ...[
            IconButton(
              tooltip: 'Edit workout',
              onPressed: () => context.push(Routes.workoutEdit(workoutId)),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'More actions',
              onPressed:
                  () => showWorkoutActions(
                    context,
                    ref,
                    workoutId: workoutId,
                    title: detail.workout.title,
                    // Leave first, or the screen shows "not found" briefly.
                    onDelete:
                        () =>
                            context.canPop()
                                ? context.pop()
                                : context.go(Routes.home),
                  ),
              icon: const Icon(Icons.more_vert),
            ),
          ],
        ],
      ),
      body: HeldAsync(
        value: value,
        onRetry: () => ref.invalidate(provider),
        builder:
            (detail) =>
                detail == null ? const WorkoutNotFound() : _Body(detail),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.detail);

  final WorkoutDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final includeWarmups = ref.watch(
      settingsProvider.select((s) => s.includeWarmups),
    );
    final workout = detail.workout;
    final records =
        detail.records.where((r) => !r.isBaseline).toList()
          ..sort((a, b) => a.kind.index.compareTo(b.kind.index));
    final bySet = records.groupListsBy((r) => r.setId);
    final supersets = supersetNumbers(detail.exercises);
    final muscles = muscleSetCounts([
      for (final e in detail.exercises)
        (
          exercise: e.exercise,
          sets:
              e.sets
                  .where(
                    (s) =>
                        s.isCompleted &&
                        countsInStats(s.type, includeWarmups: includeWarmups),
                  )
                  .length,
        ),
    ]);
    final muted = context.textStyles.bodyMedium?.copyWith(
      color: context.tokens.textMuted,
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(workout.title, style: context.textStyles.headlineSmall),
              const SizedBox(height: Gap.xs),
              Text(
                '${format.dateShort(workout.startedAt)} ${workout.startedAt.year}, '
                '${format.time(workout.startedAt)}',
                style: muted,
              ),
              if (workout.notes case final notes? when notes.isNotEmpty) ...[
                const SizedBox(height: Gap.s),
                Text(notes, style: context.textStyles.bodyMedium),
              ],
              const SizedBox(height: Gap.l),
              StatRow([
                ('Duration', format.durationLong(workout.durationS)),
                (
                  'Volume',
                  format.volume(
                    workout.totals.volumeKg(includeWarmups: includeWarmups),
                  ),
                ),
                (
                  'Sets',
                  '${workout.totals.sets(includeWarmups: includeWarmups)}',
                ),
                ('Records', '${workout.recordCount}'),
              ]),
            ],
          ),
        ),
        if (muscles.isNotEmpty) ...[
          const SizedBox(height: Gap.s),
          Panel(child: MuscleSplit(sets: muscles)),
        ],
        if (records.isNotEmpty) ...[
          const SizedBox(height: Gap.s),
          _Records(detail, records),
        ],
        const SizedBox(height: Gap.s),
        for (final item in detail.exercises)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: _ExerciseCard(
              item: item,
              superset: supersets[item.supersetGroup],
              records: bySet,
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(Gap.l),
          child: PrimaryButton(
            label: 'Repeat workout',
            icon: Icons.replay,
            onPressed:
                () => WorkoutLauncher.repeatWorkout(context, ref, workout.id),
          ),
        ),
      ],
    );
  }
}

class _Records extends ConsumerWidget {
  const _Records(this.detail, this.records);

  final WorkoutDetail detail;
  final List<PersonalRecord> records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final byExercise = records.groupListsBy((r) => r.exerciseId);
    final seen = <String>{};
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.military_tech,
                size: 20,
                color: context.tokens.accentText,
              ),
              const SizedBox(width: Gap.xs),
              Text(
                records.length == 1 ? '1 record' : '${records.length} records',
                style: context.textStyles.titleMedium,
              ),
            ],
          ),
          for (final item in detail.exercises)
            if (byExercise.containsKey(item.exercise.id) &&
                seen.add(item.exercise.id)) ...[
              Padding(
                padding: const EdgeInsets.only(top: Gap.s, bottom: 2),
                child: Text(
                  item.exercise.name,
                  style: context.textStyles.titleSmall,
                ),
              ),
              for (final record in byExercise[item.exercise.id]!)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text(record.kind.label, style: muted)),
                        if (record.previousValue case final before?) ...[
                          Text(
                            format.record(record.kind, before),
                            style: muted,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              Icons.arrow_forward,
                              size: 12,
                              semanticLabel: 'to',
                              color: context.tokens.textMuted,
                            ),
                          ),
                        ],
                        Text(
                          format.record(record.kind, record.value),
                          style: context.textStyles.bodySmall?.strong,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({
    required this.item,
    required this.superset,
    required this.records,
  });

  final WorkoutExercise item;
  final int? superset;

  /// By set ID. Session records have no set.
  final Map<String?, List<PersonalRecord>> records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final exercise = item.exercise;
    var number = 0;
    return Panel(
      padding: EdgeInsets.zero,
      child: SupersetFrame(
        group: superset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => context.push(Routes.exercise(exercise.id)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.s),
                child: Row(
                  children: [
                    ExerciseThumbnail(exercise, size: 40),
                    const SizedBox(width: Gap.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            exercise.name,
                            style: context.textStyles.titleMedium,
                          ),
                          if (superset != null) SupersetLabel(superset!),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: context.tokens.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            if (item.notes case final notes? when notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
                child: Text(
                  notes,
                  style: context.textStyles.bodySmall?.copyWith(
                    color: context.tokens.textMuted,
                  ),
                ),
              ),
            for (final (i, set) in item.sets.indexed)
              _SetRow(
                set: set,
                number: set.type == SetType.normal ? ++number : null,
                text: format.setLine(exercise.type, set.values),
                kinds: [
                  for (final r in records[set.id] ?? const <PersonalRecord>[])
                    r.kind,
                ],
                isShaded: i.isOdd,
              ),
            const SizedBox(height: Gap.s),
          ],
        ),
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.set,
    required this.number,
    required this.text,
    required this.kinds,
    required this.isShaded,
  });

  final WorkoutSet set;
  final int? number;
  final String text;
  final List<RecordKind> kinds;
  final bool isShaded;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final mark = set.type.mark ?? '$number';
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: Gap.l),
      color: isShaded ? tokens.raised.withValues(alpha: 0.6) : null,
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              mark,
              textAlign: TextAlign.center,
              semanticsLabel: number == null ? set.type.label : 'Set $number',
              style: context.textStyles.labelLarge?.copyWith(
                color: tokens.setTypeColor(set.type),
              ),
            ),
          ),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(text, style: context.textStyles.bodyMedium),
                ),
                if (kinds.isNotEmpty) ...[
                  const SizedBox(width: Gap.s),
                  RecordMedal(kinds: kinds),
                ],
              ],
            ),
          ),
          if (set.rpe case final rpe?)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: tokens.rpeColor(rpe),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'RPE ${formatDecimal(rpe)}',
                  style: context.textStyles.labelMedium,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
