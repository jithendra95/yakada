import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/ids.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/app_files.dart';

final exerciseImageStoreProvider = Provider(
  (ref) => ExerciseImageStore(
    () => ref.read(documentsFolderProvider.future),
    ref.watch(exerciseRepositoryProvider),
  ),
);

/// Lets the user pick a photo and keeps a copy in the app's documents.
class ExerciseImageStore {
  ExerciseImageStore(this._documents, this._exercises);

  static const _folder = 'exercise_images';

  final Future<Directory> Function() _documents;
  final ExerciseRepository _exercises;

  /// Returns the path of the copy, or null if the user cancels. The path is
  /// relative to the documents folder.
  Future<String?> pick() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (picked == null) return null;
    final source = File(picked.path);
    final stored = await save(source);
    // The picker leaves a private copy in the cache.
    final cache = await getTemporaryDirectory();
    if (p.isWithin(cache.path, source.path)) await source.delete();
    return stored;
  }

  /// Copies [source] and returns the relative path of the copy.
  Future<String> save(File source) async {
    final stored = p.join(_folder, '${newId()}${p.extension(source.path)}');
    final target = resolveAppFile(await _documents(), stored);
    await target.parent.create(recursive: true);
    await source.copy(target.path);
    return stored;
  }

  /// Deletes the photos in [paths] that no exercise uses. Copies of an exercise
  /// share its photo. A failure only leaves a file behind, so it stays silent.
  Future<void> deleteUnused(Iterable<String> paths) async {
    if (paths.isEmpty) return;
    try {
      final all = await _exercises.watchAll(includeArchived: true).first;
      final documents = await _documents();
      final folder = p.join(documents.path, _folder);
      final used = {for (final e in all) e.imagePath};
      for (final path in {...paths}.difference(used)) {
        final file = resolveAppFile(documents, path);
        // A restored backup can hold any path.
        if (!p.isWithin(folder, file.path)) continue;
        if (await file.exists()) await file.delete();
      }
    } catch (_) {}
  }

  Future<void> deleteAll() async {
    final folder = Directory(p.join((await _documents()).path, _folder));
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}
