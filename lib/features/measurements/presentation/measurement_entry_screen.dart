import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/epoch_day.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/measurement_logic.dart';

/// Edits the measurements of one day. A day has one entry, so choosing a day
/// with data loads that data.
class MeasurementEntryScreen extends ConsumerStatefulWidget {
  const MeasurementEntryScreen({super.key, this.day});

  /// Epoch day. Null means today.
  final int? day;

  @override
  ConsumerState<MeasurementEntryScreen> createState() =>
      _MeasurementEntryScreenState();
}

class _MeasurementEntryScreenState
    extends ConsumerState<MeasurementEntryScreen> {
  late final Formatters _format = ref.read(formattersProvider);
  late final int _today = epochDayOf(ref.read(clockProvider)());
  late int _day = safeDay(widget.day, today: _today);

  final _fields = {
    for (final m in BodyMetric.values) m: TextEditingController(),
  };
  final _note = TextEditingController();

  /// Texts as loaded. A field that still has its loaded text keeps its exact
  /// stored value, because the display rounds.
  Map<BodyMetric, String> _loaded = const {};
  MeasurementEntry? _entry;
  Map<BodyMetric, double> _earlier = const {};
  Set<BodyMetric> _invalid = const {};
  bool _isReady = false;
  bool _hasChanges = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    for (final field in [..._fields.values, _note]) {
      field.addListener(_onEdit);
    }
    _load(_day);
  }

  @override
  void dispose() {
    for (final field in [..._fields.values, _note]) {
      field.dispose();
    }
    super.dispose();
  }

  bool _isEdited(BodyMetric metric) =>
      _fields[metric]!.text.trim() != (_loaded[metric] ?? '');

  bool get _isNoteEdited => _note.text.trim() != (_entry?.note ?? '');

  void _onEdit() {
    if (!_isReady) return;
    final hasChanges = _isNoteEdited || BodyMetric.values.any(_isEdited);
    if (hasChanges != _hasChanges || _invalid.isNotEmpty) {
      setState(() {
        _hasChanges = hasChanges;
        _invalid = const {};
      });
    }
  }

  /// Loads [day]. Text that the user typed moves along to the new day.
  Future<void> _load(int day) async {
    final entry = await ref.read(measurementRepositoryProvider).getDay(day);
    final all = await ref.read(measurementsProvider.future);
    if (!mounted) return;
    final loaded = {
      for (final MapEntry(:key, :value) in (entry?.values ?? const {}).entries)
        key: metricToText(key, value, _format),
    };
    final typed = {
      for (final m in BodyMetric.values)
        if (_isEdited(m) && _fields[m]!.text.trim().isNotEmpty)
          m: _fields[m]!.text,
    };
    final typedNote =
        _isNoteEdited && _note.text.trim().isNotEmpty ? _note.text : null;

    _isReady = false;
    for (final m in BodyMetric.values) {
      _fields[m]!.text = typed[m] ?? loaded[m] ?? '';
    }
    _note.text = typedNote ?? entry?.note ?? '';
    setState(() {
      _day = day;
      _entry = entry;
      _loaded = loaded;
      _earlier = valuesBefore(all, day);
      _invalid = const {};
      _isReady = true;
    });
    _onEdit();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: dateFromEpochDay(_day),
      firstDate: DateTime(1900),
      // An existing entry can lie in the future after a clock change.
      lastDate: dateFromEpochDay(max(_today, _day)),
    );
    if (picked != null && mounted) await _load(epochDayOf(picked));
  }

  Future<void> _save() async {
    final values = {...?_entry?.values};
    final invalid = <BodyMetric>{};
    for (final metric in BodyMetric.values.where(_isEdited)) {
      final text = _fields[metric]!.text.trim();
      final value = metricFromText(metric, text, _format);
      if (text.isEmpty) {
        values.remove(metric);
      } else if (value == null) {
        invalid.add(metric);
      } else {
        values[metric] = value;
      }
    }
    final note = _note.text.trim();
    if (invalid.isNotEmpty) {
      Haptics.error();
      setState(() => _invalid = invalid);
      return _tell('Check the marked values.');
    }
    if (values.isEmpty && note.isEmpty && _entry?.photoPath == null) {
      Haptics.error();
      return _tell('Enter at least one value.');
    }
    await _write(
      () => ref
          .read(measurementRepositoryProvider)
          .save(
            MeasurementEntry(
              day: _day,
              values: values,
              note: note.isEmpty ? null : note,
              photoPath: _entry?.photoPath,
            ),
          ),
    );
  }

  Future<void> _delete() async {
    final isConfirmed = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message:
          'This deletes all measurements of '
          '${_format.date(dateFromEpochDay(_day))}.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!isConfirmed) return;
    await _write(() => ref.read(measurementRepositoryProvider).delete(_day));
  }

  Future<void> _write(Future<void> Function() action) async {
    setState(() => _isSaving = true);
    try {
      await action();
      if (!mounted) return;
      setState(() => _hasChanges = false);
      Haptics.success();
      // Lets `PopScope` see the change first.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pop();
      });
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'measurements',
        ),
      );
      if (!mounted) return;
      setState(() => _isSaving = false);
      _tell('The entry was not saved. Try again.');
    }
  }

  void _tell(String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _onBlockedPop() async {
    if (_isSaving) return;
    final isConfirmed = await confirmDialog(
      context,
      title: 'Discard changes?',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      isDestructive: true,
    );
    if (isConfirmed && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_hasChanges,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _onBlockedPop();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(_entry == null ? 'New entry' : 'Edit entry'),
        actions: [
          if (_entry != null)
            IconButton(
              onPressed: _isSaving ? null : _delete,
              tooltip: 'Delete entry',
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body:
          _isReady
              ? Column(
                children: [
                  Expanded(child: _form(context)),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.l,
                        Gap.s,
                        Gap.l,
                        Gap.l,
                      ),
                      child: PrimaryButton(
                        label: 'Save',
                        isBusy: _isSaving,
                        onPressed: _hasChanges ? _save : null,
                      ),
                    ),
                  ),
                ],
              )
              : const Center(child: CircularProgressIndicator()),
    ),
  );

  Widget _form(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(vertical: Gap.s),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    children: [
      Panel(
        onTap: _pickDay,
        padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
        child: Row(
          children: [
            Icon(Icons.event, size: 20, color: context.tokens.textMuted),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Text(
                _day == _today ? 'Today' : _format.date(dateFromEpochDay(_day)),
                style: context.textStyles.titleMedium,
              ),
            ),
            Text(
              'Change',
              style: context.textStyles.labelLarge?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: Gap.m),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.s),
        child: Column(
          children: [
            for (final (label, metrics) in measurementRows)
              _row(context, label, metrics),
          ],
        ),
      ),
      const SizedBox(height: Gap.m),
      TextField(
        controller: _note,
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Note',
        ).copyWith(fillColor: context.tokens.surface),
      ),
    ],
  );

  Widget _row(BuildContext context, String label, List<BodyMetric> metrics) {
    final name = Text(label, style: context.textStyles.bodyLarge);
    final inputs = Row(
      children: [
        for (final (i, metric) in metrics.indexed) ...[
          if (i > 0) const SizedBox(width: Gap.s),
          Expanded(child: _input(context, metric)),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child:
          usesLargeText(context)
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [name, const SizedBox(height: Gap.xs), inputs],
              )
              : Row(
                children: [
                  Expanded(child: name),
                  SizedBox(width: 208, child: inputs),
                ],
              ),
    );
  }

  Widget _input(BuildContext context, BodyMetric metric) {
    final t = context.tokens;
    final earlier = _earlier[metric];
    final side = switch (metric) {
      _ when metric.name.startsWith('left') => 'L',
      _ when metric.name.startsWith('right') => 'R',
      _ => null,
    };
    return Semantics(
      label: metric.label,
      child: TextField(
        key: ValueKey(metric),
        controller: _fields[metric],
        style: context.textStyles.titleMedium,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        inputFormatters: const [DecimalInputFormatter()],
        decoration: InputDecoration(
          isDense: true,
          hintText:
              earlier == null ? '–' : metricToText(metric, earlier, _format),
          prefixIcon:
              side == null
                  ? null
                  : Padding(
                    padding: const EdgeInsets.only(left: Gap.s),
                    child: Text(
                      side,
                      style: context.textStyles.labelMedium?.copyWith(
                        color: t.textMuted,
                      ),
                    ),
                  ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: Padding(
            padding: const EdgeInsets.only(left: Gap.xs, right: Gap.s),
            child: SizedBox(
              // Equal widths line the numbers up.
              width: MediaQuery.textScalerOf(context).scale(20),
              child: Text(
                metricUnit(metric, _format),
                style: context.textStyles.labelMedium?.copyWith(
                  color: t.textMuted,
                ),
              ),
            ),
          ),
          suffixIconConstraints: const BoxConstraints(),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: Gap.xs,
            vertical: 10,
          ),
          enabledBorder:
              _invalid.contains(metric)
                  ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(Radii.s),
                    borderSide: BorderSide(color: t.ink, width: 2),
                  )
                  : null,
        ),
      ),
    );
  }
}
