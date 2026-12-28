import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../widgets/settings_tiles.dart';

const _maxWarmupSets = 8;
const _maxWeight = 1000.0;

class CalculatorSettingsScreen extends ConsumerStatefulWidget {
  const CalculatorSettingsScreen({super.key});

  @override
  ConsumerState<CalculatorSettingsScreen> createState() =>
      _CalculatorSettingsScreenState();
}

class _CalculatorSettingsScreenState
    extends ConsumerState<CalculatorSettingsScreen> {
  late WeightUnit _unit = ref.read(settingsProvider).weightUnit;

  void _change(CalculatorSettings Function(CalculatorSettings) edit) => ref
      .read(settingsProvider.notifier)
      .update((s) => s.copyWith(calculators: edit(s.calculators)));

  void _changeSet(PlateSet Function(PlateSet) edit) =>
      _change((c) => c.withUnit(_unit, edit(c.forUnit(_unit))));

  void _changeScheme(void Function(List<WarmupStep>) edit) => _change((c) {
    final scheme = [...c.warmupScheme];
    edit(scheme);
    return c.copyWith(warmupScheme: scheme);
  });

  @override
  Widget build(BuildContext context) {
    final calculators = ref.watch(
      settingsProvider.select((s) => s.calculators),
    );
    final set = calculators.forUnit(_unit);
    final scheme = calculators.warmupScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calculators'),
        actions: [
          TextButton(onPressed: _reset, child: const Text('Reset')),
          const SizedBox(width: Gap.s),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Gap.s),
        children: [
          SettingsGroup(
            footer: 'Each unit has its own bars, plates, and rounding.',
            children: [
              SettingsSegments(
                title: 'Equipment in',
                options: WeightUnit.values,
                selected: _unit,
                labelOf: (u) => u.label,
                onSelected: (u) => setState(() => _unit = u),
              ),
            ],
          ),
          SettingsGroup(
            title: 'Bars',
            footer: 'Tap a bar to make it the default.',
            children: [
              _ChipWrap(
                children: [
                  for (final bar in set.bars)
                    _WeightChip(
                      label: '${formatDecimal(bar)} ${_unit.label}',
                      isSelected: bar == set.selectedBar,
                      onTap:
                          () => _changeSet((s) => s.copyWith(selectedBar: bar)),
                      // The calculator needs one bar.
                      onDelete:
                          set.bars.length == 1 ? null : () => _removeBar(bar),
                    ),
                  _AddChip(label: 'Add a bar', onTap: () => _add(isBar: true)),
                ],
              ),
            ],
          ),
          SettingsGroup(
            title: 'Plates',
            footer: 'Sizes you have in your gym.',
            children: [
              _ChipWrap(
                children: [
                  for (final plate in set.plates)
                    _WeightChip(
                      label: '${formatDecimal(plate)} ${_unit.label}',
                      onDelete:
                          set.plates.length == 1
                              ? null
                              : () => _changeSet(
                                (s) => s.copyWith(
                                  plates: [...s.plates]..remove(plate),
                                ),
                              ),
                    ),
                  _AddChip(
                    label: 'Add a plate',
                    onTap: () => _add(isBar: false),
                  ),
                ],
              ),
            ],
          ),
          SettingsGroup(
            title: 'Rounding',
            footer: 'Warm-up weights round to the nearest step.',
            children: [
              SettingsRow(
                title: 'Barbell step',
                value: '${formatDecimal(set.barbellStep)} ${_unit.label}',
                onTap: () => _pickStep(set.barbellStep, isBarbell: true),
              ),
              SettingsRow(
                title: 'Dumbbell step',
                value: '${formatDecimal(set.dumbbellStep)} ${_unit.label}',
                onTap: () => _pickStep(set.dumbbellStep, isBarbell: false),
              ),
            ],
          ),
          SettingsGroup(
            title: 'Warm-up sets',
            footer: _example(set, scheme),
            action:
                scheme.length >= _maxWarmupSets
                    ? null
                    : TextButton.icon(
                      onPressed:
                          () => _changeScheme(
                            (s) => s.add(
                              WarmupStep(
                                percent:
                                    s.isEmpty
                                        ? 50
                                        : min(95, s.last.percent + 10),
                                reps: s.isEmpty ? 5 : s.last.reps,
                              ),
                            ),
                          ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add set'),
                    ),
            children: [
              for (final (i, step) in scheme.indexed)
                _WarmupRow(
                  number: i + 1,
                  step: step,
                  onChanged: (next) => _changeScheme((s) => s[i] = next),
                  onRemove:
                      scheme.length == 1
                          ? null
                          : () => _changeScheme((s) => s.removeAt(i)),
                ),
              if (scheme.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(Gap.l),
                  child: Text('No warm-up sets.'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String? _example(PlateSet set, List<WarmupStep> scheme) {
    if (scheme.isEmpty) return null;
    final working = _unit == WeightUnit.kg ? 100.0 : 225.0;
    final sets = buildWarmup(
      working: working,
      scheme: scheme,
      roundingStep: set.barbellStep,
      minimum: set.selectedBar,
    );
    return 'For ${formatDecimal(working)} ${_unit.label} with a barbell: '
        '${sets.map((s) => '${formatDecimal(s.weight)} × ${s.reps}').join(', ')}';
  }

  void _removeBar(double bar) => _changeSet((s) {
    final bars = [...s.bars]..remove(bar);
    return s.copyWith(
      bars: bars,
      selectedBar: s.selectedBar == bar ? bars.first : s.selectedBar,
    );
  });

  Future<void> _add({required bool isBar}) async {
    final unit = _unit;
    final set = ref.read(settingsProvider).calculators.forUnit(unit);
    final value = await showDialog<double>(
      context: context,
      builder:
          (_) => _WeightDialog(
            title: isBar ? 'Add a bar' : 'Add a plate',
            unit: unit,
            existing: isBar ? set.bars : set.plates,
          ),
    );
    if (value == null) return;
    List<double> insert(List<double> all) =>
        [...all, value]..sort((a, b) => b.compareTo(a));
    _changeSet(
      (s) =>
          isBar
              ? s.copyWith(bars: insert(s.bars))
              : s.copyWith(plates: insert(s.plates)),
    );
  }

  Future<void> _pickStep(double current, {required bool isBarbell}) async {
    final steps =
        {
            ..._unit == WeightUnit.kg
                ? const [0.5, 1.0, 1.25, 2.0, 2.5, 5.0]
                : const [1.0, 2.5, 5.0, 10.0],
            current,
          }.toList()
          ..sort();
    final step = await showActionSheet(
      context,
      title: isBarbell ? 'Barbell step' : 'Dumbbell step',
      actions: [
        for (final s in steps)
          SheetAction(
            value: s,
            label: s == 0 ? 'Exact' : '${formatDecimal(s)} ${_unit.label}',
            isSelected: s == current,
          ),
      ],
    );
    if (step == null) return;
    _changeSet(
      (s) =>
          isBarbell
              ? s.copyWith(barbellStep: step)
              : s.copyWith(dumbbellStep: step),
    );
  }

  Future<void> _reset() async {
    final isConfirmed = await confirmDialog(
      context,
      title: 'Reset calculators?',
      message:
          'Bars, plates, rounding, and warm-up sets return to their defaults '
          'for both units.',
      confirmLabel: 'Reset',
      isDestructive: true,
    );
    if (isConfirmed) _change((_) => const CalculatorSettings());
  }
}

class _ChipWrap extends StatelessWidget {
  const _ChipWrap({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.s),
    child: Wrap(spacing: Gap.s, children: children),
  );
}

class _WeightChip extends StatelessWidget {
  const _WeightChip({
    required this.label,
    this.isSelected = false,
    this.onTap,
    this.onDelete,
  });

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = isSelected ? t.onInk : t.text;
    return RawChip(
      label: Text(label),
      labelStyle: context.textStyles.labelLarge?.copyWith(color: color),
      backgroundColor: t.raised,
      side: BorderSide.none,
      selected: isSelected,
      onSelected: onTap == null ? null : (_) => onTap!(),
      onDeleted: onDelete,
      deleteIcon: const Icon(Icons.close, size: 16),
      deleteIconColor: isSelected ? t.onInk : t.textMuted,
      deleteButtonTooltipMessage: 'Remove $label',
    );
  }
}

class _AddChip extends StatelessWidget {
  const _AddChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: Icon(Icons.add, size: 18, color: context.tokens.text),
    label: const Text('Add'),
    labelStyle: context.textStyles.labelLarge?.copyWith(
      color: context.tokens.text,
    ),
    tooltip: label,
    onPressed: onTap,
  );
}

class _WarmupRow extends StatelessWidget {
  const _WarmupRow({
    required this.number,
    required this.step,
    required this.onChanged,
    required this.onRemove,
  });

  final int number;
  final WarmupStep step;
  final ValueChanged<WarmupStep> onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: Gap.l, right: Gap.xs),
    child: Row(
      children: [
        SizedBox(
          width: 20,
          child: Text(
            '$number',
            style: context.textStyles.labelLarge?.copyWith(
              color: context.tokens.text,
            ),
          ),
        ),
        Expanded(
          child: _Stepper(
            name: 'Percent of set $number',
            text: '${formatDecimal(step.percent)}%',
            onLess:
                step.percent <= 5
                    ? null
                    : () => onChanged(
                      step.copyWith(percent: max(5, step.percent - 5)),
                    ),
            onMore:
                step.percent >= 95
                    ? null
                    : () => onChanged(
                      step.copyWith(percent: min(95, step.percent + 5)),
                    ),
          ),
        ),
        Expanded(
          child: _Stepper(
            name: 'Reps of set $number',
            text: '${step.reps} ${step.reps == 1 ? 'rep' : 'reps'}',
            onLess:
                step.reps <= 1
                    ? null
                    : () => onChanged(step.copyWith(reps: step.reps - 1)),
            onMore:
                step.reps >= 30
                    ? null
                    : () => onChanged(step.copyWith(reps: step.reps + 1)),
          ),
        ),
        IconButton(
          onPressed: onRemove,
          tooltip: 'Remove set $number',
          icon: const Icon(Icons.close, size: 18),
          color: context.tokens.textMuted,
        ),
      ],
    ),
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.name,
    required this.text,
    required this.onLess,
    required this.onMore,
  });

  final String name;
  final String text;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String tooltip, VoidCallback? onTap) =>
        IconButton(
          onPressed:
              onTap == null
                  ? null
                  : () {
                    Haptics.selection();
                    onTap();
                  },
          tooltip: '$tooltip. $name',
          icon: Icon(icon, size: 18),
          constraints: const BoxConstraints.tightFor(
            width: 40,
            height: minTouchTarget,
          ),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        );
    return Row(
      children: [
        button(Icons.remove, 'Less', onLess),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: context.textStyles.titleSmall),
          ),
        ),
        button(Icons.add, 'More', onMore),
      ],
    );
  }
}

class _WeightDialog extends StatefulWidget {
  const _WeightDialog({
    required this.title,
    required this.unit,
    required this.existing,
  });

  final String title;
  final WeightUnit unit;
  final List<double> existing;

  @override
  State<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<_WeightDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = parseDecimal(_controller.text);
    final error = switch (value) {
      null || <= 0 => 'Enter a weight above 0.',
      > _maxWeight => 'Enter at most ${formatDecimal(_maxWeight)}.',
      _ when widget.existing.contains(value) => 'You already have this weight.',
      _ => null,
    };
    if (error == null) {
      Navigator.pop(context, value);
    } else {
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const <TextInputFormatter>[DecimalInputFormatter()],
      decoration: InputDecoration(
        labelText: 'Weight',
        suffixText: widget.unit.label,
        errorText: _error,
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submit, child: const Text('Add')),
    ],
  );
}
