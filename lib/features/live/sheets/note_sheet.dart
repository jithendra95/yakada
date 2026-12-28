import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';
import '../widgets/labelled_field.dart';

/// Edits the note for this workout and the note pinned to the exercise.
Future<void> showNoteSheet(BuildContext context, String exerciseId) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _NoteSheet(exerciseId: exerciseId),
    );

class _NoteSheet extends ConsumerStatefulWidget {
  const _NoteSheet({required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends ConsumerState<_NoteSheet> {
  late final _item = ref.read(liveExerciseProvider(widget.exerciseId));
  late final _note = TextEditingController(text: _item?.notes);
  late final _pinned = TextEditingController(text: _item?.exercise.pinnedNote);

  @override
  void dispose() {
    _note.dispose();
    _pinned.dispose();
    super.dispose();
  }

  void _save() {
    final controller = ref.read(liveWorkoutProvider.notifier);
    controller.setNote(widget.exerciseId, _note.text);
    controller.setPinnedNote(widget.exerciseId, _pinned.text);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Notes', style: context.textStyles.titleLarge),
            const SizedBox(height: Gap.m),
            LabelledField(
              controller: _note,
              label: 'This workout only',
              icon: Icons.notes,
              maxLines: 4,
              autofocus: true,
            ),
            const SizedBox(height: Gap.m),
            LabelledField(
              controller: _pinned,
              label: 'Pinned to the exercise',
              icon: Icons.push_pin_outlined,
              maxLines: 4,
            ),
            const SizedBox(height: Gap.l),
            PrimaryButton(label: 'Save', onPressed: _save),
          ],
        ),
      ),
    ),
  );
}
