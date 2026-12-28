import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/workout_draft.dart';
import 'superset_label.dart';

/// One exercise in the workout editor: notes, sets, and "Add set".
class DraftExerciseCard extends ConsumerWidget {
  const DraftExerciseCard({
    super.key,
    required this.draft,
    required this.item,
    required this.superset,
    required this.rowKeyOf,
    required this.onMenu,
    required this.onRemoveSet,
  });

  final WorkoutDraft draft;
  final WorkoutExercise item;
  final int? superset;
  final Key Function(String setId) rowKeyOf;
  final VoidCallback onMenu;
  final ValueChanged<String> onRemoveSet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = item.exercise.type;
    // Keep the column if older sets have ratings, even with the setting off.
    final showRpe =
        type.allowsRpe &&
        (ref.watch(settingsProvider.select((s) => s.rpeEnabled)) ||
            item.sets.any((s) => s.rpe != null));
    var number = 0;
    return Panel(
      padding: EdgeInsets.zero,
      child: SupersetFrame(
        group: superset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.xs, 0),
              child: Row(
                children: [
                  ExerciseThumbnail(item.exercise, size: 40),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.exercise.name,
                          style: context.textStyles.titleMedium,
                        ),
                        if (superset != null) SupersetLabel(superset!),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Exercise menu',
                    onPressed: onMenu,
                    icon: const Icon(Icons.more_vert),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.l),
              child: TextFormField(
                initialValue: item.notes,
                onChanged: (text) => draft.setExerciseNotes(item.id, text),
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: context.textStyles.bodyMedium,
                decoration: const InputDecoration(
                  hintText: 'Add notes',
                  isDense: true,
                  filled: false,
                  contentPadding: EdgeInsets.symmetric(vertical: Gap.s),
                ),
              ),
            ),
            if (item.sets.isNotEmpty)
              SetGridHeader(type: type, showRpe: showRpe),
            for (final set in item.sets)
              _DraftSetRow(
                key: rowKeyOf(set.id),
                draft: draft,
                type: type,
                set: set,
                number: set.type == SetType.normal ? ++number : null,
                showRpe: showRpe,
                onRemove: () => onRemoveSet(set.id),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l),
              child: PrimaryButton(
                tone: ButtonTone.quiet,
                onPressed: () => draft.addSet(item.id),
                icon: Icons.add,
                label: 'Add set',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftSetRow extends StatelessWidget {
  const _DraftSetRow({
    super.key,
    required this.draft,
    required this.type,
    required this.set,
    required this.number,
    required this.showRpe,
    required this.onRemove,
  });

  final WorkoutDraft draft;
  final ExerciseType type;
  final WorkoutSet set;
  final int? number;
  final bool showRpe;
  final VoidCallback onRemove;

  Future<void> _chooseType(BuildContext context) async {
    final choice = await showSetTypeSheet(context, current: set.type);
    if (choice == null || !context.mounted) return;
    if (choice.delete) {
      onRemove();
    } else if (choice.type case final type?) {
      draft.setType(set.id, type);
    }
  }

  Future<void> _chooseRpe(BuildContext context) async {
    final choice = await showRpeSheet(context, current: set.rpe);
    if (choice != null && context.mounted) draft.setRpe(set.id, choice.rpe);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final problem = draft.problem;
    return Dismissible(
      key: ValueKey('dismiss_${set.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: const DeleteBackground(),
      child: SetGrid(
        type: type,
        badge: SetTypeBadge(
          type: set.type,
          number: number,
          onTap: () => _chooseType(context),
        ),
        fields: [
          for (final field in type.fields)
            MetricInputField(
              key: ValueKey(field),
              field: field,
              canonicalValue: set.values[field],
              placeholder: null,
              shortDistance: type == ExerciseType.weightDistance,
              hasError: problem?.setId == set.id && problem?.field == field,
              onChanged: (value) => draft.setValue(set.id, field, value),
            ),
        ],
        rpe:
            showRpe
                ? InkResponse(
                  onTap: () => _chooseRpe(context),
                  radius: minTouchTarget / 2,
                  child: SizedBox.square(
                    dimension: minTouchTarget,
                    child: Center(
                      child: Text(
                        set.rpe == null ? '–' : formatDecimal(set.rpe!),
                        semanticsLabel:
                            set.rpe == null
                                ? 'Add RPE'
                                : 'RPE ${formatDecimal(set.rpe!)}',
                        style: context.textStyles.titleSmall?.copyWith(
                          color:
                              set.rpe == null
                                  ? tokens.textMuted
                                  : tokens.rpeColor(set.rpe!),
                        ),
                      ),
                    ),
                  ),
                )
                : null,
      ),
    );
  }
}
