import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/exercise_providers.dart';

/// Search field, filters, and the exercise list of the picker.
class ExerciseBrowser extends ConsumerStatefulWidget {
  const ExerciseBrowser({
    super.key,
    required this.onTap,
    required this.onCreate,
    this.isSelected,
    this.trailing,
  });

  final ValueChanged<Exercise> onTap;
  final VoidCallback onCreate;
  final bool Function(Exercise)? isSelected;
  final Widget Function(Exercise)? trailing;

  @override
  ConsumerState<ExerciseBrowser> createState() => _ExerciseBrowserState();
}

class _ExerciseBrowserState extends ConsumerState<ExerciseBrowser> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Equipment? _equipment;
  Muscle? _muscle;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change([VoidCallback? change]) {
    setState(change ?? () {});
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _reset() => _change(() {
    _search.clear();
    _equipment = null;
    _muscle = null;
  });

  Future<void> _pickFilter<T extends Enum>({
    required String title,
    required String allLabel,
    required List<T> options,
    required T? current,
    required String Function(T) labelOf,
    required ValueChanged<T?> onPicked,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final choice = await showActionSheet<({T? value})>(
      context,
      title: title,
      actions: [
        SheetAction(
          value: (value: null),
          label: allLabel,
          isSelected: current == null,
        ),
        for (final option in options)
          SheetAction(
            value: (value: option),
            label: labelOf(option),
            isSelected: option == current,
          ),
      ],
    );
    if (choice != null && mounted) _change(() => onPicked(choice.value));
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(exerciseIndexProvider);
    return Material(
      color: context.tokens.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.l, Gap.xs),
            child: TextField(
              controller: _search,
              onChanged: (_) => _change(),
              textInputAction: TextInputAction.search,
              autocorrect: false,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search exercises',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon:
                    _search.text.isEmpty
                        ? null
                        : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => _change(_search.clear),
                        ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.l),
            child: Row(
              children: [
                Expanded(
                  child: _FilterButton(
                    label: _equipment?.label ?? 'All equipment',
                    isActive: _equipment != null,
                    onClear: () => _change(() => _equipment = null),
                    onTap:
                        () => _pickFilter(
                          title: 'Equipment',
                          allLabel: 'All equipment',
                          options: Equipment.values,
                          current: _equipment,
                          labelOf: (e) => e.label,
                          onPicked: (e) => _equipment = e,
                        ),
                  ),
                ),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: _FilterButton(
                    label: _muscle?.label ?? 'All muscles',
                    isActive: _muscle != null,
                    onClear: () => _change(() => _muscle = null),
                    onTap:
                        () => _pickFilter(
                          title: 'Muscle',
                          allLabel: 'All muscles',
                          options: Muscle.values,
                          current: _muscle,
                          labelOf: (m) => m.label,
                          onPicked: (m) => _muscle = m,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.xs),
          Expanded(
            // Clips selected rows, which paint on the nearest Material.
            child: Material(
              color: context.tokens.surface,
              clipBehavior: Clip.hardEdge,
              child: switch (index) {
                AsyncValue(:final value?) => _list(
                  value.search(
                    query: _search.text,
                    equipment: _equipment,
                    muscle: _muscle,
                  ),
                ),
                AsyncError() => ErrorRetry(
                  message: 'Could not load the exercises.',
                  onRetry: () => ref.invalidate(exercisesProvider),
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<Exercise> found) {
    if (found.isEmpty) {
      return EmptyState(
        icon: Icons.search_off,
        title: 'No exercises found',
        message: 'Change the search or the filters, or create your own.',
        action: Wrap(
          spacing: Gap.s,
          runSpacing: Gap.s,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _reset,
              child: const Text('Clear filters'),
            ),
            FilledButton(
              onPressed: widget.onCreate,
              child: const Text('Create exercise'),
            ),
          ],
        ),
      );
    }

    final isSearching = _search.text.trim().isNotEmpty;
    // A header is a String, a row is an Exercise.
    final rows = <Object>[];
    if (isSearching || _muscle != null) {
      rows
        ..add(found.length == 1 ? '1 exercise' : '${found.length} exercises')
        ..addAll(found);
    } else {
      final byId = {for (final e in found) e.id: e};
      final recent = [
        for (final id
            in ref.watch(recentExerciseIdsProvider).valueOrNull ??
                const <String>[])
          if (byId[id] case final e?) e,
      ];
      if (recent.isNotEmpty) {
        rows
          ..add('Recent')
          ..addAll(recent);
      }
      for (final MapEntry(key: letter, value: group)
          in groupBy(
            found,
            (e) => e.name.characters.first.toUpperCase(),
          ).entries) {
        rows
          ..add(letter)
          ..addAll(group);
      }
    }

    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: Gap.xl),
      itemCount: rows.length,
      itemBuilder:
          (context, i) => switch (rows[i]) {
            final Exercise e => ExerciseTile(
              exercise: e,
              subtitle: [
                e.primaryMuscle.label,
                e.equipment.label,
                if (e.isCustom) 'Custom',
              ].join(' · '),
              isSelected: widget.isSelected?.call(e) ?? false,
              trailing: widget.trailing?.call(e),
              onTap: () => widget.onTap(e),
            ),
            final header => ListLabel('$header'),
          },
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.isActive,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = isActive ? t.onInk : t.text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.m),
      // The box is smaller than the touch target.
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.xs),
        child: Container(
          height: minTouchTarget - 2 * Gap.xs,
          decoration: BoxDecoration(
            color: isActive ? t.ink : t.raised,
            borderRadius: BorderRadius.circular(Radii.m),
          ),
          child: Row(
            children: [
              const SizedBox(width: Gap.m),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.labelLarge?.copyWith(color: color),
                ),
              ),
              if (isActive)
                IconButton(
                  tooltip: 'Clear $label',
                  iconSize: 18,
                  color: color,
                  icon: const Icon(Icons.close),
                  onPressed: onClear,
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: Gap.m),
                  child: Icon(Icons.expand_more, size: 20, color: t.textMuted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
