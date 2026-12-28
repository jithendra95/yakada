import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';

/// A compact list with drag handles.
Future<void> showReorderSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _ReorderSheet(),
    );

class _ReorderSheet extends ConsumerWidget {
  const _ReorderSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveWorkoutProvider).valueOrNull;
    if (live == null) return const SizedBox.shrink();
    final tokens = context.tokens;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              'Reorder exercises',
              onDone: () => Navigator.pop(context),
            ),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: live.exerciseOrder.length,
                onReorderStart: (_) => Haptics.selection(),
                onReorder: (from, to) {
                  Haptics.selection();
                  final order = [...live.exerciseOrder];
                  final id = order.removeAt(from);
                  order.insert(to > from ? to - 1 : to, id);
                  ref.read(liveWorkoutProvider.notifier).reorder(order);
                },
                itemBuilder: (context, index) {
                  final item = live.exercises[live.exerciseOrder[index]]!;
                  final label = live.supersetLabel(item.id);
                  return ReorderableDragStartListener(
                    key: ValueKey(item.id),
                    index: index,
                    child: ListTile(
                      leading: ExerciseThumbnail(item.exercise, size: 36),
                      title: Text(
                        item.exercise.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle:
                          label == null
                              ? null
                              : Text(
                                'Superset $label',
                                style: TextStyle(
                                  color: tokens.supersetColor(
                                    item.supersetGroup!,
                                  ),
                                ),
                              ),
                      trailing: Icon(
                        Icons.drag_handle,
                        color: tokens.textMuted,
                        semanticLabel: 'Drag to reorder',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
