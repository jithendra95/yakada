import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Lets the user choose the partners of [current]. Returns all member IDs with
/// [current], or null if the sheet closes without "Done".
Future<Set<String>?> showSupersetSheet(
  BuildContext context, {
  required List<RoutineExercise> all,
  required RoutineExercise current,
}) => showModalBottomSheet<Set<String>>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _SupersetSheet(all: all, current: current),
);

class _SupersetSheet extends StatefulWidget {
  const _SupersetSheet({required this.all, required this.current});

  final List<RoutineExercise> all;
  final RoutineExercise current;

  @override
  State<_SupersetSheet> createState() => _SupersetSheetState();
}

class _SupersetSheetState extends State<_SupersetSheet> {
  late final _ids = {
    widget.current.id,
    if (widget.current.supersetGroup case final group?)
      for (final e in widget.all)
        if (e.supersetGroup == group) e.id,
  };

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            'Superset with ${widget.current.exercise.name}',
            onDone: () => Navigator.pop(context, _ids),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final e in widget.all)
                  if (e.id != widget.current.id)
                    CheckboxListTile(
                      value: _ids.contains(e.id),
                      secondary: ExerciseThumbnail(e.exercise, size: 36),
                      title: Text(e.exercise.name),
                      onChanged:
                          (on) => setState(
                            () => on! ? _ids.add(e.id) : _ids.remove(e.id),
                          ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
        ],
      ),
    ),
  );
}
