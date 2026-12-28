import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

final _startersProvider = FutureProvider.autoDispose<List<RoutineDetail>>(
  (ref) => ref.watch(routineRepositoryProvider).starterTemplates(),
);

/// Shown until the first finished workout.
class FirstRun extends ConsumerStatefulWidget {
  const FirstRun({super.key});

  @override
  ConsumerState<FirstRun> createState() => _FirstRunState();
}

class _FirstRunState extends ConsumerState<FirstRun> {
  bool _isStarting = false;

  /// Adds the routine once. A second tap uses the saved copy of the same name.
  Future<void> _start(RoutineDetail starter) async {
    if (_isStarting) return;
    _isStarting = true;
    try {
      final repository = ref.read(routineRepositoryProvider);
      final saved = await repository.watchRoutines().first;
      var id =
          saved
              .where((r) => r.routine.name == starter.routine.name)
              .firstOrNull
              ?.routine
              .id;
      id ??= await repository.save(starter);
      if (mounted) await WorkoutLauncher.startRoutine(context, ref, id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start this routine')),
        );
      }
    } finally {
      _isStarting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final starters = ref.watch(_startersProvider).valueOrNull ?? const [];
    return ListView(
      padding: EdgeInsets.only(
        bottom: Gap.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Log your first workout',
                style: context.textStyles.headlineSmall,
              ),
              const SizedBox(height: Gap.xs),
              Text(
                'Add exercises as you go, or follow a starter routine. '
                'Everything stays on this phone.',
                style: context.textStyles.bodyMedium?.copyWith(
                  color: context.tokens.textMuted,
                ),
              ),
              const SizedBox(height: Gap.l),
              PrimaryButton(
                label: 'Start empty workout',
                icon: Icons.add,
                onPressed: () => WorkoutLauncher.startEmpty(context, ref),
              ),
              const SizedBox(height: Gap.xs),
              Center(
                child: TextButton(
                  onPressed: () => context.push(Routes.importHevy),
                  child: const Text('Import from Hevy'),
                ),
              ),
            ],
          ),
        ),
        if (starters.isNotEmpty) ...[
          SectionHeader(
            'Starter routines',
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.s, Gap.xs),
            action: TextButton(
              onPressed: () => context.go(Routes.workout),
              child: const Text('All routines'),
            ),
          ),
          for (final starter in starters)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
              child: _StarterCard(starter, onStart: () => _start(starter)),
            ),
        ],
      ],
    );
  }
}

class _StarterCard extends StatelessWidget {
  const _StarterCard(this.starter, {required this.onStart});

  final RoutineDetail starter;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.m, Gap.m),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(starter.routine.name, style: context.textStyles.titleMedium),
              const SizedBox(height: 2),
              Text(
                [for (final e in starter.exercises) e.exercise.name].join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.bodySmall?.copyWith(
                  color: context.tokens.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: Gap.m),
        OutlinedButton(
          onPressed: onStart,
          child: Text('Start', semanticsLabel: 'Start ${starter.routine.name}'),
        ),
      ],
    ),
  );
}
