import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/backup/backup_format.dart';
import '../../../data/backup/csv_export.dart';
import '../../../data/providers.dart';
import '../../../shared/shared.dart';
import '../../exercises/application/exercise_image_store.dart';
import '../data/file_gateway.dart';
import '../widgets/settings_tiles.dart';

enum _Target { save, share }

class DataSettingsScreen extends ConsumerStatefulWidget {
  const DataSettingsScreen({super.key});

  @override
  ConsumerState<DataSettingsScreen> createState() => _DataSettingsScreenState();
}

class _DataSettingsScreenState extends ConsumerState<DataSettingsScreen> {
  /// What the app does now. Blocks all rows and the back gesture.
  String? _task;

  @override
  Widget build(BuildContext context) {
    final hasActiveWorkout =
        ref.watch(activeWorkoutIdProvider).valueOrNull != null;
    final backup = ref.watch(backupServiceProvider);
    final isBusy = _task != null;

    return PopScope(
      canPop: !isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Data'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child:
                isBusy
                    ? LinearProgressIndicator(semanticsLabel: _task)
                    : const SizedBox(height: 4),
          ),
        ),
        body: AbsorbPointer(
          absorbing: isBusy,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Gap.s),
            children: [
              SettingsGroup(
                title: 'Backup',
                footer:
                    'A backup holds your workouts, routines, exercises, '
                    'measurements, and settings. It does not include photos or '
                    'a workout in progress. Keep a copy outside this device.',
                children: [
                  SettingsRow(
                    icon: Icons.save_alt,
                    title: 'Create a backup',
                    subtitle: 'One JSON file with all data',
                    onTap: () => _export('backup', 'json', backup.exportJson),
                  ),
                  SettingsRow(
                    icon: Icons.settings_backup_restore,
                    title: 'Restore a backup',
                    subtitle:
                        hasActiveWorkout
                            ? 'Finish or discard your workout first'
                            : 'Replaces all data in the app',
                    onTap: hasActiveWorkout ? null : _restore,
                  ),
                ],
              ),
              SettingsGroup(
                title: 'Import',
                footer: 'Adds your past workouts and keeps your data.',
                children: [
                  SettingsRow(
                    icon: Icons.file_download_outlined,
                    title: 'Import from Hevy',
                    subtitle:
                        hasActiveWorkout
                            ? 'Finish or discard your workout first'
                            : 'Workouts from a CSV export',
                    onTap:
                        hasActiveWorkout
                            ? null
                            : () => context.push(Routes.importHevy),
                  ),
                ],
              ),
              SettingsGroup(
                title: 'Spreadsheet export',
                footer: 'CSV files use your units. They cannot be restored.',
                children: [
                  SettingsRow(
                    icon: Icons.fitness_center,
                    title: 'Export workouts',
                    subtitle: 'One row per set',
                    onTap: () => _export('workouts', 'csv', backup.workoutsCsv),
                  ),
                  SettingsRow(
                    icon: Icons.straighten,
                    title: 'Export measurements',
                    subtitle: 'One row per day',
                    onTap:
                        () => _export(
                          'measurements',
                          'csv',
                          backup.measurementsCsv,
                        ),
                  ),
                ],
              ),
              SettingsGroup(
                children: [
                  SettingsRow(
                    icon: Icons.delete_forever_outlined,
                    title: 'Delete all data',
                    subtitle:
                        hasActiveWorkout
                            ? 'Finish or discard your workout first'
                            : 'Also resets the settings',
                    isDestructive: true,
                    onTap: hasActiveWorkout ? null : _deleteAll,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _export(
    String name,
    String extension,
    Future<String> Function() create,
  ) async {
    final target = await showActionSheet(
      context,
      actions: const [
        SheetAction(
          value: _Target.save,
          label: 'Save to this device',
          icon: Icons.folder_outlined,
        ),
        SheetAction(
          value: _Target.share,
          label: 'Share',
          icon: Icons.ios_share,
        ),
      ],
    );
    if (target == null || !mounted) return;
    final files = ref.read(fileGatewayProvider);
    final today = csvDate(ref.read(clockProvider)());
    final fileName = 'yakada-$name-$today.$extension';
    final box = context.findRenderObject()! as RenderBox;
    final origin = Rect.fromCenter(
      center: box.size.center(Offset.zero),
      width: 1,
      height: 1,
    );
    await _run('Creating the file', () async {
      final content = await create();
      if (target == _Target.share) {
        await files.share(fileName, content, origin: origin);
        return null;
      }
      return await files.save(fileName, content) ? 'File saved.' : null;
    });
  }

  Future<void> _restore() async {
    String? source;
    BackupSummary? summary;
    await _run('Reading the backup', () async {
      try {
        source = await ref.read(fileGatewayProvider).pickText();
      } on FormatException {
        throw const BackupException('This file is not a Yakada backup.');
      }
      if (source == null) return null;
      final file = await decodeBackup(
        source!,
        schemaVersion: ref.read(databaseProvider).schemaVersion,
      );
      summary = file.summary;
      return null;
    });
    final content = summary;
    if (content == null || !mounted) return;

    final format = ref.read(formattersProvider);
    final date = content.exportedAt;
    final isConfirmed = await confirmDialog(
      context,
      title: 'Restore this backup?',
      message:
          'The backup${date == null ? '' : ' from ${format.dateTime(date)}'} '
          'has ${_count(content.workouts, 'workout')}, '
          '${_count(content.routines, 'routine')}, and '
          '${_count(content.measurements, 'measurement day')}.\n\n'
          'It replaces everything in the app now. You cannot undo this.',
      confirmLabel: 'Replace my data',
      isDestructive: true,
    );
    if (!isConfirmed) return;
    await _run('Restoring', () async {
      await ref.read(backupServiceProvider).restoreJson(source!);
      return 'Backup restored.';
    });
  }

  Future<void> _deleteAll() async {
    final workouts = await ref.read(workoutRepositoryProvider).count();
    final routines = (await ref.read(routinesProvider.future)).length;
    if (!mounted) return;
    final isConfirmed = await confirmDialog(
      context,
      title: 'Delete all data?',
      message:
          'This deletes ${_count(workouts, 'workout')}, '
          '${_count(routines, 'routine')}, your own exercises, and all '
          'measurements. You cannot undo this. Create a backup first if you '
          'may need the data.',
      confirmLabel: 'Delete everything',
      isDestructive: true,
    );
    if (!isConfirmed) return;
    final images = ref.read(exerciseImageStoreProvider);
    await _run('Deleting', () async {
      await ref.read(backupServiceProvider).deleteAllData();
      await images.deleteAll();
      return 'All data deleted.';
    });
  }

  static String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

  /// Runs [action] with a progress bar, then shows its result or the error.
  Future<void> _run(String task, Future<String?> Function() action) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _task = task);
    String? message;
    try {
      message = await action();
    } on BackupException catch (error) {
      message = error.message;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack, library: 'data'),
      );
      message = 'That did not work. Try again.';
    } finally {
      if (mounted) setState(() => _task = null);
    }
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }
}
