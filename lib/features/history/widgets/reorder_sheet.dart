import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Returns the exercise row IDs in their new order, or null after a cancel.
Future<List<String>?> showReorderSheet(
  BuildContext context,
  List<WorkoutExercise> exercises,
) => showModalBottomSheet<List<String>>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _ReorderSheet(exercises),
);

class _ReorderSheet extends StatefulWidget {
  const _ReorderSheet(this.exercises);

  final List<WorkoutExercise> exercises;

  @override
  State<_ReorderSheet> createState() => _ReorderSheetState();
}

class _ReorderSheetState extends State<_ReorderSheet> {
  late final _items = [...widget.exercises];

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Reorder exercises', style: context.textStyles.titleLarge),
        const SizedBox(height: Gap.s),
        Flexible(
          child: ReorderableListView.builder(
            shrinkWrap: true,
            buildDefaultDragHandles: false,
            itemCount: _items.length,
            onReorderStart: (_) => Haptics.selection(),
            onReorder:
                (from, to) => setState(() {
                  final item = _items.removeAt(from);
                  _items.insert(to > from ? to - 1 : to, item);
                }),
            itemBuilder:
                (context, i) => ListTile(
                  key: ValueKey(_items[i].id),
                  leading: ExerciseThumbnail(_items[i].exercise, size: 36),
                  title: Text(
                    _items[i].exercise.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: ReorderableDragStartListener(
                    index: i,
                    child: const SizedBox.square(
                      dimension: minTouchTarget,
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
                ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Gap.l),
          child: PrimaryButton(
            label: 'Done',
            onPressed:
                () => Navigator.pop(context, [for (final e in _items) e.id]),
          ),
        ),
      ],
    ),
  );
}
