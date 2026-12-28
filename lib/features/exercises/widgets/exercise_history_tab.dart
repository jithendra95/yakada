import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/exercise_providers.dart';
import 'set_lines.dart';

class ExerciseHistoryTab extends ConsumerWidget {
  const ExerciseHistoryTab({super.key, required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = exerciseHistoryProvider(exercise.id);
    final page = ref.watch(provider);
    if (page.valueOrNull case final value?) {
      if (value.sessions.isEmpty) {
        return const EmptyState(
          icon: Icons.history,
          title: 'No history yet',
          message: 'Every session with this exercise appears here.',
        );
      }
      final medals = <String, List<RecordKind>>{};
      for (final r
          in ref.watch(exerciseRecordsProvider(exercise.id)).valueOrNull ??
              const <PersonalRecord>[]) {
        if (r.setId case final id?) (medals[id] ??= []).add(r.kind);
      }
      return ListView.separated(
        padding: const EdgeInsets.only(top: Gap.s, bottom: Gap.xl),
        itemCount: value.sessions.length + (value.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: Gap.s),
        itemBuilder: (context, i) {
          if (i == value.sessions.length) {
            // Building the last row means the user is near the end.
            Future.microtask(() {
              if (context.mounted) ref.read(provider.notifier).loadMore();
            });
            return const Padding(
              padding: EdgeInsets.all(Gap.l),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _SessionCard(
            type: exercise.type,
            session: value.sessions[i],
            medals: medals,
          );
        },
      );
    }
    return page.hasError
        ? ErrorRetry(onRetry: () => ref.invalidate(provider))
        : const Center(child: CircularProgressIndicator());
  }
}

class _SessionCard extends ConsumerWidget {
  const _SessionCard({
    required this.type,
    required this.session,
    required this.medals,
  });

  final ExerciseType type;
  final ExerciseSession session;
  final Map<String, List<RecordKind>> medals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final marks = setMarks(session.sets.map((s) => s.type));
    return Panel(
      onTap: () => context.push(Routes.workoutDetail(session.workoutId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.titleMedium,
                ),
              ),
              const SizedBox(width: Gap.s),
              Text(format.date(session.startedAt), style: muted),
            ],
          ),
          const SizedBox(height: Gap.xs),
          for (final (i, set) in session.sets.indexed)
            SetLine(
              type: set.type,
              mark: marks[i],
              text: [
                format.setLine(type, set.values),
                if (set.rpe case final rpe?) 'RPE ${formatDecimal(rpe)}',
              ].join('  ·  '),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (medals[set.id] case final kinds?)
                    RecordMedal(kinds: kinds, size: 18),
                  if (type.recordKinds.contains(RecordKind.bestE1rm) &&
                      set.type != SetType.warmup &&
                      set.e1rmKg != null)
                    Padding(
                      padding: const EdgeInsets.only(left: Gap.xs),
                      child: Text(
                        '1RM ${formatDecimal(weightToDisplay(set.e1rmKg!, format.weightUnit), maxDecimals: 0)}',
                        style: muted,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
