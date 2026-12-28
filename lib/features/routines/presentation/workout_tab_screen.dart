import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../exercises/widgets/prompt_text.dart';
import '../application/routine_order.dart';
import '../widgets/reorder_sheet.dart';
import '../widgets/routine_actions.dart';
import '../widgets/routine_card.dart';
import 'starter_routines_screen.dart';

class WorkoutTabScreen extends ConsumerStatefulWidget {
  const WorkoutTabScreen({super.key});

  @override
  ConsumerState<WorkoutTabScreen> createState() => _WorkoutTabScreenState();
}

class _WorkoutTabScreenState extends ConsumerState<WorkoutTabScreen> {
  /// The order after a drop, until the database emits it.
  List<RoutineSummary>? _pending;

  Future<void> _onReorder(List<RoutineRow> rows, int from, int to) async {
    final drop = resolveDrop(rows, from, to > from ? to - 1 : to);
    final row = rows[from];
    final routines = ref.read(routinesProvider).valueOrNull;
    if (drop == null || row is! RoutineItemRow || routines == null) return;
    final id = row.summary.routine.id;
    setState(() => _pending = applyDrop(_pending ?? routines, id, drop));
    try {
      await ref
          .read(routineRepositoryProvider)
          .moveRoutine(id, folderId: drop.folderId, position: drop.position);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pending = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not move the routine.')),
      );
    }
  }

  void _openStarters() => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => const StarterRoutinesScreen()),
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(routinesProvider, (_, next) {
      if (_pending != null && next is AsyncData) {
        setState(() => _pending = null);
      }
    });
    final folders = ref.watch(foldersProvider);
    final routines = ref.watch(routinesProvider);
    final folderList = folders.valueOrNull;
    final routineList = _pending ?? routines.valueOrNull;

    final Widget list;
    if (folderList != null && routineList != null) {
      list =
          folderList.isEmpty && routineList.isEmpty
              ? SliverToBoxAdapter(child: _NoRoutines(onBrowse: _openStarters))
              : _routineList(buildRoutineRows(folderList, routineList));
    } else if (folders.hasError || routines.hasError) {
      list = SliverToBoxAdapter(
        child: ErrorRetry(
          message: 'Could not load your routines.',
          onRetry: () {
            ref.invalidate(foldersProvider);
            ref.invalidate(routinesProvider);
          },
        ),
      );
    } else {
      list = const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(Gap.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return Scaffold(
      appBar: TabAppBar(context, 'Workout'),
      body: CustomScrollView(
        slivers: [
          SliverList.list(
            children: [
              Panel(
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l),
                child: Column(
                  children: [
                    PrimaryButton(
                      label: 'Start empty workout',
                      icon: Icons.play_arrow,
                      onPressed: () => WorkoutLauncher.startEmpty(context, ref),
                    ),
                    const SizedBox(height: Gap.xs),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickButton(
                            icon: Icons.add,
                            label: 'New routine',
                            onPressed: () => context.push(Routes.routineNew()),
                          ),
                        ),
                        const SizedBox(width: Gap.s),
                        Expanded(
                          child: _QuickButton(
                            icon: Icons.auto_stories_outlined,
                            label: 'Starter routines',
                            onPressed: _openStarters,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SectionHeader(
                'Routines',
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.xs, 0),
                action: IconButton(
                  tooltip: 'New folder',
                  icon: const Icon(Icons.create_new_folder_outlined),
                  onPressed: () => createFolder(context, ref),
                ),
              ),
            ],
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              Gap.l,
              0,
              Gap.l,
              Gap.xl + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: list,
          ),
        ],
      ),
    );
  }

  Widget _routineList(List<RoutineRow> rows) => SliverReorderableList(
    itemCount: rows.length,
    onReorderStart: (_) => Haptics.success(),
    onReorder: (from, to) => _onReorder(rows, from, to),
    proxyDecorator:
        (child, _, animation) => AnimatedBuilder(
          animation: animation,
          child: child,
          builder:
              (_, child) => Transform.scale(
                scale: 1 + 0.03 * Curves.easeOut.transform(animation.value),
                child: Material(
                  type: MaterialType.transparency,
                  child: Opacity(opacity: 0.92, child: child),
                ),
              ),
        ),
    itemBuilder:
        (context, i) => switch (rows[i]) {
          FolderHeaderRow(:final folder?, :final count) => _FolderHeader(
            key: ValueKey('folder-${folder.id}'),
            folder: folder,
            count: count,
          ),
          FolderHeaderRow(:final count) => _LooseHeader(
            key: const ValueKey('loose'),
            count: count,
          ),
          EmptyFolderRow(:final folderId) => _EmptyFolder(
            key: ValueKey('empty-$folderId'),
          ),
          RoutineItemRow(:final summary) => ReorderableDelayedDragStartListener(
            key: ValueKey(summary.routine.id),
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: RoutineCard(summary: summary),
            ),
          ),
        },
  );
}

class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(
      backgroundColor: context.tokens.raised,
      foregroundColor: context.tokens.text,
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: Gap.s),
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

class _NoRoutines extends StatelessWidget {
  const _NoRoutines({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.assignment_outlined,
    title: 'No routines yet',
    message: 'Build your own, or start from a ready-made plan.',
    action: OutlinedButton(
      onPressed: onBrowse,
      child: const Text('Browse starter routines'),
    ),
  );
}

enum _FolderAction { add, rename, reorder, delete }

class _FolderHeader extends ConsumerWidget {
  const _FolderHeader({super.key, required this.folder, required this.count});

  final RoutineFolder folder;
  final int count;

  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(routineRepositoryProvider);
    final folders = ref.read(foldersProvider).valueOrNull ?? const [];
    final action = await showActionSheet<_FolderAction>(
      context,
      title: folder.name,
      actions: [
        const SheetAction(
          value: _FolderAction.add,
          label: 'New routine here',
          icon: Icons.add,
        ),
        const SheetAction(
          value: _FolderAction.rename,
          label: 'Rename',
          icon: Icons.edit_outlined,
        ),
        if (folders.length > 1)
          const SheetAction(
            value: _FolderAction.reorder,
            label: 'Reorder folders',
            icon: Icons.swap_vert,
          ),
        const SheetAction(
          value: _FolderAction.delete,
          label: 'Delete folder',
          icon: Icons.delete_outline,
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _FolderAction.add:
        await context.push(Routes.routineNew(folderId: folder.id));
      case _FolderAction.rename:
        final name = await promptText(
          context,
          title: 'Rename folder',
          initial: folder.name,
          hint: 'Folder name',
        );
        if (name != null) await repository.renameFolder(folder.id, name);
      case _FolderAction.reorder:
        final order = await showReorderSheet(
          context,
          title: 'Reorder folders',
          items: folders,
          labelOf: (f) => f.name,
          leadingOf: (_) => const Icon(Icons.folder_outlined),
        );
        if (order != null) {
          await repository.reorderFolders([for (final f in order) f.id]);
        }
      case _FolderAction.delete:
        final confirmed = await confirmDialog(
          context,
          title: 'Delete ${folder.name}?',
          message:
              count == 0
                  ? null
                  : 'Its routines stay. They move out of the folder.',
          confirmLabel: 'Delete',
          isDestructive: true,
        );
        if (confirmed) await repository.deleteFolder(folder.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    return Semantics(
      expanded: folder.isExpanded,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.m),
        onTap: () {
          Haptics.selection();
          ref
              .read(routineRepositoryProvider)
              .setFolderExpanded(folder.id, !folder.isExpanded);
        },
        child: Row(
          children: [
            AnimatedRotation(
              turns: folder.isExpanded ? 0.25 : 0,
              duration: context.motion(180),
              child: Icon(Icons.chevron_right, size: 20, color: t.textMuted),
            ),
            const SizedBox(width: Gap.xs),
            Expanded(
              child: Text(
                '${folder.name} ($count)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.titleSmall?.copyWith(
                  color: t.textMuted,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Options for ${folder.name}',
              color: t.textMuted,
              icon: const Icon(Icons.more_horiz),
              onPressed: () => _openMenu(context, ref),
            ),
            const SizedBox(width: Gap.xs),
          ],
        ),
      ),
    );
  }
}

class _LooseHeader extends StatelessWidget {
  const _LooseHeader({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: minTouchTarget),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.only(left: Gap.xs),
    child: Text(
      'No folder ($count)',
      style: context.textStyles.titleSmall?.copyWith(
        color: context.tokens.textMuted,
      ),
    ),
  );
}

class _EmptyFolder extends StatelessWidget {
  const _EmptyFolder({super.key});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: Gap.s),
    padding: const EdgeInsets.all(Gap.l),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: context.tokens.outline),
      borderRadius: BorderRadius.circular(Radii.m),
    ),
    child: Text(
      'Hold a routine and drag it here',
      style: context.textStyles.bodySmall?.copyWith(
        color: context.tokens.textMuted,
      ),
    ),
  );
}
