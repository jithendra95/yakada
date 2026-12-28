import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../data/file_gateway.dart';
import '../widgets/settings_tiles.dart';

/// Choose a file, check what it adds, import it, and see the result.
class HevyImportScreen extends ConsumerStatefulWidget {
  const HevyImportScreen({super.key});

  @override
  ConsumerState<HevyImportScreen> createState() => _HevyImportScreenState();
}

class _HevyImportScreenState extends ConsumerState<HevyImportScreen> {
  /// What the app does now. Blocks all buttons and the back gesture.
  String? _task;
  String? _error;
  ImportPreview? _preview;
  ImportPreview? _result;

  @override
  Widget build(BuildContext context) {
    final hasActiveWorkout =
        ref.watch(activeWorkoutIdProvider).valueOrNull != null;
    final isBusy = _task != null;
    final preview = _preview;
    final result = _result;
    return PopScope(
      canPop: !isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Import from Hevy'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(Gap.xs),
            child:
                isBusy
                    ? LinearProgressIndicator(semanticsLabel: _task)
                    : const SizedBox(height: Gap.xs),
          ),
        ),
        body: AbsorbPointer(
          absorbing: isBusy,
          child:
              result != null
                  ? _Result(result)
                  : ListView(
                    padding: const EdgeInsets.symmetric(vertical: Gap.s),
                    children: [
                      if (_error case final error?) _Message(error),
                      if (hasActiveWorkout)
                        const _Message(
                          'Finish or discard your workout first. Then you can '
                          'import.',
                        ),
                      if (preview == null)
                        const _Help()
                      else
                        ..._previewGroups(preview),
                    ],
                  ),
        ),
        bottomNavigationBar:
            result != null
                ? null
                : SafeArea(
                  minimum: const EdgeInsets.all(Gap.l),
                  child: _actions(
                    isEnabled: !isBusy && !hasActiveWorkout,
                    preview: preview,
                  ),
                ),
      ),
    );
  }

  Widget _actions({required bool isEnabled, required ImportPreview? preview}) {
    final choose = isEnabled ? _choose : null;
    if (preview == null) {
      return PrimaryButton(
        label: 'Choose a file',
        icon: Icons.folder_outlined,
        onPressed: choose,
        isBusy: _task != null,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (preview.workouts > 0)
          PrimaryButton(
            label: 'Import ${_count(preview.workouts, 'workout')}',
            onPressed: isEnabled ? () => _import(preview) : null,
            isBusy: _task != null,
          ),
        TextButton(onPressed: choose, child: const Text('Choose another file')),
      ],
    );
  }

  List<Widget> _previewGroups(ImportPreview preview) {
    final format = ref.watch(formattersProvider);
    final from = preview.from;
    final to = preview.to;
    final file = preview.file;
    return [
      SettingsGroup(
        title: preview.workouts == 0 ? 'Nothing to import' : 'Ready to import',
        footer:
            preview.duplicates > 0
                ? 'Workouts from an earlier import stay as they are.'
                : 'Your workouts in this app stay as they are.',
        children: [
          _InfoRow('New workouts', _number(preview.workouts)),
          _InfoRow('Sets', _number(preview.sets)),
          if (from != null && to != null)
            _InfoRow('Dates', '${format.date(from)} – ${format.date(to)}'),
          if (preview.duplicates > 0)
            _InfoRow('Already imported', _number(preview.duplicates)),
        ],
      ),
      if (file.skipped.isNotEmpty)
        SettingsGroup(
          title: 'Rows left out',
          children: [for (final issue in file.skipped) _IssueRow(issue)],
        ),
      if (file.warnings.isNotEmpty || preview.setsWithNotes > 0)
        SettingsGroup(
          title: 'Changes',
          children: [
            for (final issue in file.warnings) _IssueRow(issue),
            if (preview.setsWithNotes > 0)
              SettingsRow(
                title: 'Extra values go to the exercise notes',
                subtitle:
                    '${_count(preview.setsWithNotes, 'set')} with a value that '
                    'the exercise type does not show',
                trailing: const SizedBox.shrink(),
              ),
          ],
        ),
      if (preview.newExercises.isNotEmpty)
        SettingsGroup(
          title: 'New exercises (${preview.newExercises.length})',
          footer:
              'No exercise in this app matches these names. You can change '
              'their muscles later.',
          children: [
            for (final e in preview.newExercises)
              SettingsRow(
                title: e.name,
                subtitle: '${e.type.label} · ${e.primaryMuscle.label}',
                trailing: const SizedBox.shrink(),
              ),
          ],
        ),
    ];
  }

  Future<void> _choose() => _run('Reading the file', () async {
    final String? text;
    try {
      text = await ref.read(fileGatewayProvider).pickText();
    } on FormatException {
      throw const ImportException(
        'This file is not a text file. Choose the CSV file from Hevy.',
      );
    }
    if (text == null) return;
    // An error must not leave the preview of an earlier file on the screen.
    if (mounted) setState(() => _preview = null);
    final preview = await ref.read(importServiceProvider).previewHevy(text);
    if (mounted) setState(() => _preview = preview);
  });

  Future<void> _import(ImportPreview preview) => _run('Importing', () async {
    final result = await ref
        .read(importServiceProvider)
        .importFile(preview.file);
    if (mounted) setState(() => _result = result);
  });

  Future<void> _run(String task, Future<void> Function() action) async {
    setState(() {
      _task = task;
      _error = null;
    });
    String? error;
    try {
      await action();
    } on ImportException catch (problem) {
      error = problem.message;
    } catch (problem, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: problem,
          stack: stack,
          library: 'import',
        ),
      );
      error = 'That did not work. Your data is unchanged.';
    } finally {
      if (mounted) {
        setState(() {
          _task = null;
          _error = error;
        });
      }
    }
  }
}

String _number(int n) =>
    formatDecimal(n.toDouble(), maxDecimals: 0, grouping: true);

String _count(int n, String noun) => '${_number(n)} $noun${n == 1 ? '' : 's'}';

class _Help extends StatelessWidget {
  const _Help();

  @override
  Widget build(BuildContext context) => const SettingsGroup(
    title: 'Get your file from Hevy',
    footer:
        'You see what the file adds before anything changes. The file stays '
        'on this phone.',
    children: [
      SettingsRow(
        icon: Icons.looks_one_outlined,
        title: 'Open the settings in Hevy',
        subtitle: 'Profile > Settings > Export & Import Data',
        trailing: SizedBox.shrink(),
      ),
      SettingsRow(
        icon: Icons.looks_two_outlined,
        title: 'Export your workouts',
        subtitle: 'Save the CSV file on this phone',
        trailing: SizedBox.shrink(),
      ),
      SettingsRow(
        icon: Icons.looks_3_outlined,
        title: 'Choose the file here',
        subtitle: 'Its name is workout_data.csv or workouts.csv',
        trailing: SizedBox.shrink(),
      ),
    ],
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.title, this.value);

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
      child: Row(
        children: [
          Text(title, style: context.textStyles.bodyLarge),
          const SizedBox(width: Gap.m),
          // Long values wrap at a large font size.
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: context.textStyles.bodyMedium?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _IssueRow extends StatelessWidget {
  const _IssueRow(this.issue);

  final ImportIssue issue;

  @override
  Widget build(BuildContext context) => SettingsRow(
    title: issue.reason,
    subtitle:
        issue.rows == 1
            ? 'Line ${issue.firstLine}'
            : '${_number(issue.rows)} rows, first in line ${issue.firstLine}',
    trailing: const SizedBox.shrink(),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.l),
    child: Semantics(
      liveRegion: true,
      child: Panel(
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: context.tokens.text),
            const SizedBox(width: Gap.l),
            Expanded(child: Text(text, style: context.textStyles.bodyMedium)),
          ],
        ),
      ),
    ),
  );
}

class _Result extends StatelessWidget {
  const _Result(this.result);

  final ImportPreview result;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.check,
    title: 'Import finished',
    message:
        'Added ${_count(result.workouts, 'workout')} with '
        '${_count(result.sets, 'set')}'
        '${result.newExercises.isEmpty ? '' : ' and ${_count(result.newExercises.length, 'new exercise')}'}.',
    action: PrimaryButton(
      label: 'See your history',
      onPressed: () => context.go(Routes.home),
    ),
  );
}
