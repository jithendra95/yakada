import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Checks which layers import each other. `docs/PLAN.md` describes the layers.
void main() {
  final imports = _readImports();

  /// Fails for each import in [folder] that [isAllowed] rejects.
  void expectImports(String folder, bool Function(String target) isAllowed) {
    final files = imports.keys.where((f) => f.startsWith('$folder/'));
    expect(files, isNotEmpty, reason: 'No Dart files in $folder');
    expect([
      for (final file in files)
        for (final target in imports[file]!)
          if (!isAllowed(target)) '$file imports $target',
    ], isEmpty);
  }

  test('domain is pure Dart', () {
    const allowed = [
      'dart:async',
      'dart:collection',
      'dart:convert',
      'dart:math',
      'package:collection/',
      'package:intl/',
      'package:meta/',
      'lib/domain/',
    ];
    expectImports('lib/domain', (t) => allowed.any(t.startsWith));
  });

  test('core imports no other layer', () {
    expectImports(
      'lib/core',
      (t) => !t.startsWith('lib/') || t.startsWith('lib/core/'),
    );
  });

  test('data, services, and shared do not import features', () {
    for (final folder in ['lib/data', 'lib/services', 'lib/shared']) {
      expectImports(folder, (t) => !t.startsWith('lib/features/'));
    }
  });

  test('data and services do not import the app shell', () {
    for (final folder in ['lib/data', 'lib/services']) {
      expectImports(folder, (t) => !t.startsWith('lib/app/'));
    }
  });

  test('only data and app touch the database', () {
    const database = [
      'package:drift',
      'package:sqlite3',
      'lib/data/db/',
      'lib/data/repositories/',
    ];
    for (final folder in [
      'lib/core',
      'lib/domain',
      'lib/services',
      'lib/shared',
      'lib/features',
    ]) {
      expectImports(folder, (t) => !database.any(t.startsWith));
    }
  });

  test('a feature does not import the screens of another feature', () {
    final screen = RegExp('^lib/features/([^/]+)/presentation/');
    final folders = Directory('lib/features').listSync().whereType<Directory>();
    for (final folder in folders) {
      final name = folder.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      expectImports('lib/features/$name', (t) {
        final owner = screen.firstMatch(t)?.group(1);
        return owner == null || owner == name;
      });
    }
  });
}

/// The imports and exports of each file in `lib`. Files of this package appear
/// as paths such as `lib/core/ids.dart`.
Map<String, List<String>> _readImports() {
  final directive = RegExp(
    r'''^(?:import|export)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  return {
    for (final file in files)
      file.uri.path: [
        for (final match in directive.allMatches(file.readAsStringSync()))
          _resolve(file.uri, match.group(1)!),
      ],
  };
}

String _resolve(Uri file, String target) {
  const self = 'package:yakada/';
  if (target.startsWith(self)) return 'lib/${target.substring(self.length)}';
  return file.resolve(target).toString();
}
