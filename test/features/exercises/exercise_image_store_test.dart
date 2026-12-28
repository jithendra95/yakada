import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/exercises/application/exercise_image_store.dart';
import 'package:yakada/shared/app_files.dart';

import '../../helpers/test_env.dart';

void main() {
  late Directory root;
  late Directory documents;
  late File source;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('image_store');
    documents = await Directory(p.join(root.path, 'documents')).create();
    source = File(p.join(root.path, 'photo.jpg'))..writeAsBytesSync([1, 2, 3]);
  });
  tearDown(() => root.delete(recursive: true));

  Future<(TestEnv, ExerciseImageStore)> createStore() async {
    final env = await TestEnv.create(
      overrides: [documentsFolderProvider.overrideWith((_) => documents)],
    );
    addTearDown(env.dispose);
    return (env, env.container.read(exerciseImageStoreProvider));
  }

  bool exists(String stored) => resolveAppFile(documents, stored).existsSync();

  test('a saved photo survives a move of the documents folder', () async {
    final (_, store) = await createStore();
    final stored = await store.save(source);
    final after = await documents.rename(p.join(root.path, 'after'));

    expect(p.isRelative(stored), isTrue);
    expect(resolveAppFile(after, stored).readAsBytesSync(), [1, 2, 3]);
  });

  test('deletes a photo only when no exercise uses it', () async {
    final (env, store) = await createStore();
    final [shared, archived, unused] = [
      for (var i = 0; i < 3; i++) await store.save(source),
    ];
    ExerciseDraft draft(String path) => ExerciseDraft(
      name: 'Lift',
      equipment: Equipment.other,
      type: ExerciseType.weightReps,
      primaryMuscle: Muscle.chest,
      imagePath: path,
    );
    final original = await env.exercises.createCustom(draft(shared));
    final copy = await env.exercises.duplicate(original);
    final old = await env.exercises.createCustom(draft(archived));
    await env.exercises.archive(old);

    await env.exercises.updateCustom(
      original,
      draft(shared).copyWith(imagePath: () => null),
    );
    await store.deleteUnused([shared, archived, unused, 'gone.jpg']);
    expect([shared, archived, unused].map(exists), [true, true, false]);

    await env.exercises.updateCustom(
      copy,
      draft(shared).copyWith(imagePath: () => null),
    );
    await store.deleteUnused([shared]);
    expect(exists(shared), isFalse);
  });

  test('never deletes files outside the photo folder', () async {
    // A backup file can hold any path.
    final (_, store) = await createStore();
    File(p.join(documents.path, 'app.sqlite')).createSync();
    await store.save(source);
    await store.deleteUnused([
      source.path,
      'app.sqlite',
      'exercise_images/../app.sqlite',
    ]);
    expect(source.existsSync(), isTrue);
    expect(exists('app.sqlite'), isTrue);
  });

  test('deletes all photos, also when there are none', () async {
    final (_, store) = await createStore();
    await store.deleteAll();
    final stored = await store.save(source);
    await store.deleteAll();
    expect(exists(stored), isFalse);
    expect(documents.existsSync(), isTrue);
  });
}
