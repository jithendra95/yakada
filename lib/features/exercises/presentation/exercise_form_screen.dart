import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/exercise_image_store.dart';
import '../application/exercise_providers.dart';
import '../widgets/unsaved_changes_guard.dart';

/// Creates, copies, or edits a custom exercise. Pops with its ID.
class ExerciseFormScreen extends ConsumerWidget {
  const ExerciseFormScreen({super.key, this.exerciseId, this.duplicateOf});

  /// Null creates an exercise.
  final String? exerciseId;

  /// Prefills a new exercise from this one.
  final String? duplicateOf;

  static const _blank = ExerciseDraft(
    name: '',
    equipment: Equipment.none,
    type: ExerciseType.weightReps,
    primaryMuscle: Muscle.other,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sourceId = exerciseId ?? duplicateOf;
    if (sourceId == null) return const _ExerciseForm(initial: _blank);

    Widget message(Widget child) => Scaffold(appBar: AppBar(), body: child);
    return switch (ref.watch(exerciseLookupProvider(sourceId))) {
      AsyncData(value: null) => message(
        const EmptyState(
          icon: Icons.search_off,
          title: 'Exercise not found',
          message: 'It may have been deleted.',
        ),
      ),
      AsyncData(:final value?) when exerciseId == null => _ExerciseForm(
        initial: ExerciseDraft.fromExercise(
          value,
        ).copyWith(name: '${value.name} (copy)'),
      ),
      AsyncData(:final value?) when value.isCustom => _ExerciseForm(
        exerciseId: exerciseId,
        initial: ExerciseDraft.fromExercise(value),
      ),
      AsyncData() => message(
        EmptyState(
          icon: Icons.lock_outline,
          title: 'You cannot edit a built-in exercise',
          message: 'Make a copy and change that instead.',
          action: FilledButton(
            onPressed:
                () => context.pushReplacement(
                  Routes.exerciseNew(duplicateOf: exerciseId),
                ),
            child: const Text('Duplicate'),
          ),
        ),
      ),
      AsyncError() => message(
        ErrorRetry(
          onRetry: () => ref.invalidate(exerciseLookupProvider(sourceId)),
        ),
      ),
      _ => message(const Center(child: CircularProgressIndicator())),
    };
  }
}

class _ExerciseForm extends ConsumerStatefulWidget {
  const _ExerciseForm({this.exerciseId, required this.initial});

  final String? exerciseId;
  final ExerciseDraft initial;

  @override
  ConsumerState<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends ConsumerState<_ExerciseForm> {
  // The lookup provider can emit again while the user types, so keep the first
  // value.
  late final _initial = widget.initial;
  late ExerciseDraft _draft = _initial;
  late final _name = TextEditingController(text: _initial.name);
  late final _steps = TextEditingController(
    text: _initial.instructions.join('\n'),
  );
  final _dirty = ValueNotifier(false);
  bool _showErrors = false;
  bool _isSaving = false;

  // `dispose` cannot use `ref`.
  late final ExerciseImageStore _images;

  /// Photos copied by this form.
  final _picked = <String>{};

  bool get _isNew => widget.exerciseId == null;
  bool get _muscleMissing =>
      _isNew && !_musclePicked && _draft.primaryMuscle == Muscle.other;
  late bool _musclePicked = _initial.primaryMuscle != Muscle.other;

  @override
  void initState() {
    super.initState();
    _images = ref.read(exerciseImageStoreProvider);
  }

  @override
  void dispose() {
    // A save in progress cleans up when it ends.
    if (!_isSaving) unawaited(_images.deleteUnused(_picked));
    _name.dispose();
    _steps.dispose();
    _dirty.dispose();
    super.dispose();
  }

  void _change(ExerciseDraft draft) {
    setState(() => _draft = draft);
    _dirty.value = draft != _initial;
  }

  Future<void> _save() async {
    if (_draft.name.trim().isEmpty || _muscleMissing) {
      Haptics.error();
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _isSaving = true);
    final repository = ref.read(exerciseRepositoryProvider);
    final draft = _draft;
    try {
      final id = widget.exerciseId;
      final saved = id ?? await repository.createCustom(draft);
      if (id != null) await repository.updateCustom(id, draft);
      final photos = {..._picked, if (_initial.imagePath case final old?) old};
      unawaited(_images.deleteUnused(photos.difference({draft.imagePath})));
      if (mounted) context.pop(saved);
    } catch (_) {
      if (!mounted) return unawaited(_images.deleteUnused(_picked));
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the exercise.')),
      );
    }
  }

  Future<void> _pickImage() async {
    try {
      final path = await _images.pick();
      if (path == null) return;
      if (!mounted) return unawaited(_images.deleteUnused([path]));
      _picked.add(path);
      _change(_draft.copyWith(imagePath: () => path));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the photo.')),
      );
    }
  }

  Future<T?> _choose<T extends Enum>(
    String title,
    List<T> options,
    T? current,
    String Function(T) labelOf, {
    String Function(T)? subtitleOf,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    return showActionSheet<T>(
      context,
      title: title,
      actions: [
        for (final option in options)
          SheetAction(
            value: option,
            label: labelOf(option),
            subtitle: subtitleOf?.call(option),
            isSelected: option == current,
          ),
      ],
    );
  }

  static String _typeHint(ExerciseType type) => switch (type) {
    ExerciseType.weightReps => 'Bench press, curl',
    ExerciseType.bodyweightReps => 'Push-up, sit-up',
    ExerciseType.weightedBodyweight => 'Pull-up with a plate',
    ExerciseType.assistedBodyweight => 'Dip on an assist machine',
    ExerciseType.duration => 'Plank, stretch',
    ExerciseType.durationWeight => 'Plank with a plate',
    ExerciseType.distanceDuration => 'Running, rowing',
    ExerciseType.weightDistance => 'Sled push, carry',
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final muted = context.textStyles.bodySmall?.copyWith(color: t.textMuted);
    return UnsavedChangesGuard(
      isDirty: _dirty,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(_isNew ? 'New exercise' : 'Edit exercise'),
          actions: [
            TextButton(
              onPressed: _isSaving ? null : _save,
              child: const Text('Save'),
            ),
            const SizedBox(width: Gap.s),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: Gap.xl),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ImageButton(
                    draft: _draft,
                    onPick: _pickImage,
                    onRemove:
                        () => _change(_draft.copyWith(imagePath: () => null)),
                  ),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: TextField(
                      controller: _name,
                      autofocus: _isNew && _initial.name.isEmpty,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 80,
                      onChanged: (v) => _change(_draft.copyWith(name: v)),
                      decoration: InputDecoration(
                        hintText: 'Exercise name',
                        counterText: '',
                        errorText:
                            _showErrors && _draft.name.trim().isEmpty
                                ? 'Enter a name'
                                : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Gap.s),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Column(
                children: [
                  _FormRow(
                    label: 'Type',
                    value: _draft.type.label,
                    icon: _isNew ? Icons.chevron_right : Icons.lock_outline,
                    onTap:
                        !_isNew
                            ? null
                            : () async {
                              final v = await _choose(
                                'Type',
                                ExerciseType.values,
                                _draft.type,
                                (e) => e.label,
                                subtitleOf: _typeHint,
                              );
                              if (v != null) _change(_draft.copyWith(type: v));
                            },
                  ),
                  _FormRow(
                    label: 'Equipment',
                    value: _draft.equipment.label,
                    onTap: () async {
                      final v = await _choose(
                        'Equipment',
                        Equipment.values,
                        _draft.equipment,
                        (e) => e.label,
                      );
                      if (v != null) _change(_draft.copyWith(equipment: v));
                    },
                  ),
                  _FormRow(
                    label: 'Primary muscle',
                    value:
                        _muscleMissing ? 'Choose' : _draft.primaryMuscle.label,
                    hasError: _showErrors && _muscleMissing,
                    onTap: () async {
                      final v = await _choose(
                        'Primary muscle',
                        Muscle.values,
                        _muscleMissing ? null : _draft.primaryMuscle,
                        (m) => m.label,
                      );
                      if (v == null) return;
                      _musclePicked = true;
                      _change(
                        _draft.copyWith(
                          primaryMuscle: v,
                          secondaryMuscles: [
                            for (final m in _draft.secondaryMuscles)
                              if (m != v) m,
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.m),
              child: Text(
                _isNew
                    ? 'You cannot change the type after you save.'
                    : 'The type is locked, because your logged sets depend on '
                        'it. Duplicate the exercise to use another type.',
                style: muted,
              ),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    'Secondary muscles',
                    padding: EdgeInsets.only(bottom: Gap.s),
                  ),
                  Wrap(
                    spacing: Gap.s,
                    runSpacing: Gap.xs,
                    children: [
                      for (final m in Muscle.values)
                        if (m != _draft.primaryMuscle && m != Muscle.other)
                          FilterChip(
                            label: Text(m.label),
                            labelStyle: context.textStyles.labelLarge?.copyWith(
                              color:
                                  _draft.secondaryMuscles.contains(m)
                                      ? t.onInk
                                      : t.text,
                            ),
                            selected: _draft.secondaryMuscles.contains(m),
                            onSelected:
                                (on) => _change(
                                  _draft.copyWith(
                                    secondaryMuscles: [
                                      for (final other in Muscle.values)
                                        if (other == m
                                            ? on
                                            : _draft.secondaryMuscles.contains(
                                              other,
                                            ))
                                          other,
                                    ],
                                  ),
                                ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: Gap.s),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    'Instructions',
                    padding: EdgeInsets.only(bottom: Gap.s),
                  ),
                  TextField(
                    controller: _steps,
                    minLines: 3,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged:
                        (text) => _change(
                          _draft.copyWith(
                            instructions: [
                              for (final line in text.split('\n'))
                                if (line.trim().isNotEmpty) line.trim(),
                            ],
                          ),
                        ),
                    decoration: const InputDecoration(
                      hintText: 'Optional. Write one step per line.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.icon = Icons.chevron_right,
    this.hasError = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool hasError;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.l),
      onTap: onTap,
      title: Text(label, style: context.textStyles.bodyLarge),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: context.textStyles.bodyMedium?.copyWith(
              color: hasError ? t.text : t.textMuted,
              fontWeight: hasError ? FontWeight.w600 : null,
            ),
          ),
          const SizedBox(width: Gap.xs),
          Icon(icon, size: 18, color: hasError ? t.text : t.textMuted),
        ],
      ),
    );
  }
}

class _ImageButton extends StatelessWidget {
  const _ImageButton({
    required this.draft,
    required this.onPick,
    required this.onRemove,
  });

  final ExerciseDraft draft;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  Future<void> _onTap(BuildContext context) async {
    if (draft.imagePath == null) return onPick();
    final replace = await showActionSheet<bool>(
      context,
      title: 'Photo',
      actions: const [
        SheetAction(
          value: true,
          label: 'Choose another photo',
          icon: Icons.photo_outlined,
        ),
        SheetAction(
          value: false,
          label: 'Remove photo',
          icon: Icons.delete_outline,
          isDestructive: true,
        ),
      ],
    );
    if (replace != null) replace ? onPick() : onRemove();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: draft.imagePath == null ? 'Add photo' : 'Change photo',
      child: InkWell(
        onTap: () => _onTap(context),
        borderRadius: BorderRadius.circular(28),
        child:
            draft.imagePath == null
                ? Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: t.raised,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_a_photo_outlined,
                    size: 22,
                    color: t.textMuted,
                  ),
                )
                : ExerciseThumbnail(
                  Exercise(
                    id: '',
                    name: draft.name,
                    equipment: draft.equipment,
                    type: draft.type,
                    primaryMuscle: draft.primaryMuscle,
                    imagePath: draft.imagePath,
                  ),
                  size: 56,
                ),
      ),
    );
  }
}
