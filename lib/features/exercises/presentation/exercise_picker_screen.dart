import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../widgets/exercise_browser.dart';

/// Pops with the chosen IDs in the order of selection.
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key, this.single = false});

  final bool single;

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  final _selected = <String>[];

  void _toggle(String id) {
    Haptics.selection();
    if (widget.single) {
      context.pop([id]);
      return;
    }
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  Future<void> _create() async {
    final id = await context.push<String>(Routes.exerciseNew());
    if (id != null && mounted) _toggle(id);
  }

  @override
  Widget build(BuildContext context) {
    // The info button opens the detail screen, which can delete an exercise.
    ref.listen(exercisesProvider, (previous, next) {
      final before = {...?previous?.valueOrNull?.map((e) => e.id)};
      final after = {...?next.valueOrNull?.map((e) => e.id)};
      final deleted = before.difference(after);
      if (next.hasValue && _selected.any(deleted.contains)) {
        setState(() => _selected.removeWhere(deleted.contains));
      }
    });
    final count = _selected.length;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
        title: Text(widget.single ? 'Choose an exercise' : 'Add exercises'),
        actions: [
          TextButton(onPressed: _create, child: const Text('Create')),
          const SizedBox(width: Gap.s),
        ],
      ),
      body: ExerciseBrowser(
        onCreate: _create,
        onTap: (e) => _toggle(e.id),
        isSelected: (e) => _selected.contains(e.id),
        trailing: _trailing,
      ),
      bottomNavigationBar:
          count == 0
              ? null
              : SafeArea(
                // A scaffold does not lift its bottom bar above the keyboard.
                minimum:
                    const EdgeInsets.all(Gap.l) +
                    EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom,
                    ),
                child: PrimaryButton(
                  label: count == 1 ? 'Add 1 exercise' : 'Add $count exercises',
                  onPressed: () => context.pop(List.of(_selected)),
                ),
              ),
    );
  }

  Widget _trailing(Exercise e) {
    final order = _selected.indexOf(e.id) + 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'About ${e.name}',
          iconSize: 20,
          color: context.tokens.textMuted,
          icon: const Icon(Icons.info_outline),
          onPressed: () => context.push(Routes.exercise(e.id)),
        ),
        if (!widget.single) _OrderMark(order),
      ],
    );
  }
}

/// The position in the selection, or an empty ring for 0.
class _OrderMark extends StatelessWidget {
  const _OrderMark(this.order);

  final int order;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isOn = order > 0;
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isOn ? t.accent : null,
        border: isOn ? null : Border.all(color: t.textMuted, width: 1.5),
      ),
      child:
          isOn
              ? Text(
                '$order',
                style: context.textStyles.labelMedium?.copyWith(
                  color: t.onAccent,
                ),
              )
              : null,
    );
  }
}
