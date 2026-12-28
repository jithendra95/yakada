import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/routine_providers.dart';
import '../widgets/routine_overview.dart';

/// Lists the bundled templates. The user can preview and save each one.
class StarterRoutinesScreen extends ConsumerStatefulWidget {
  const StarterRoutinesScreen({super.key});

  @override
  ConsumerState<StarterRoutinesScreen> createState() =>
      _StarterRoutinesScreenState();
}

class _StarterRoutinesScreenState extends ConsumerState<StarterRoutinesScreen> {
  /// Names saved during this visit.
  final _saved = <String>{};

  Future<void> _save(RoutineDetail template) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final name = template.routine.name;
    try {
      final id = await ref.read(routineRepositoryProvider).save(template);
      Haptics.success();
      if (mounted) {
        setState(() => _saved.add(name));
        // The saved IDs are taken now, so get new ones.
        ref.invalidate(starterTemplatesProvider);
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Saved $name to your routines.'),
            action: SnackBarAction(
              label: 'Open',
              onPressed: () => router.push(Routes.routine(id)),
            ),
          ),
        );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save the routine.')),
      );
    }
  }

  Future<void> _preview(RoutineDetail template) async {
    final save = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _TemplatePreview(detail: template)),
    );
    if ((save ?? false) && mounted) await _save(template);
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(starterTemplatesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Starter routines')),
      body: switch (templates) {
        AsyncValue(:final value?) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(Gap.m, Gap.m, Gap.m, Gap.xl),
          itemCount: value.length,
          separatorBuilder: (_, _) => const SizedBox(height: Gap.s),
          itemBuilder:
              (_, i) => _TemplateCard(
                detail: value[i],
                isSaved: _saved.contains(value[i].routine.name),
                onOpen: () => _preview(value[i]),
                onSave: () => _save(value[i]),
              ),
        ),
        AsyncError() => ErrorRetry(
          message: 'Could not load the routines.',
          onRetry: () => ref.invalidate(starterTemplatesProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _TemplateCard extends ConsumerWidget {
  const _TemplateCard({
    required this.detail,
    required this.isSaved,
    required this.onOpen,
    required this.onSave,
  });

  final RoutineDetail detail;
  final bool isSaved;
  final VoidCallback onOpen;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final muted = context.textStyles.bodySmall?.copyWith(color: t.textMuted);
    final count = detail.exercises.length;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.s, Gap.m),
      onTap: onOpen,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detail.routine.name,
                  style: context.textStyles.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  detail.exercises.map((e) => e.exercise.name).join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.bodyMedium?.copyWith(
                    color: t.textMuted,
                  ),
                ),
                const SizedBox(height: Gap.xs),
                Text(
                  '$count exercises · ~${estimateText(ref, detail.exercises)}',
                  style: muted,
                ),
              ],
            ),
          ),
          isSaved
              ? Padding(
                padding: const EdgeInsets.all(Gap.m),
                child: Icon(
                  Icons.check_circle,
                  color: t.accentText,
                  semanticLabel: 'Saved',
                ),
              )
              : IconButton(
                tooltip: 'Save ${detail.routine.name}',
                icon: const Icon(Icons.add_circle_outline),
                color: t.text,
                onPressed: onSave,
              ),
        ],
      ),
    );
  }
}

/// Pops with true if the user wants to save the template.
class _TemplatePreview extends StatelessWidget {
  const _TemplatePreview({required this.detail});

  final RoutineDetail detail;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(detail.routine.name)),
    body: RoutineOverview(detail: detail),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(Gap.l),
      child: PrimaryButton(
        label: 'Save to my routines',
        icon: Icons.add,
        onPressed: () => Navigator.pop(context, true),
      ),
    ),
  );
}
