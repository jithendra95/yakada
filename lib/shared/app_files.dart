import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The folder that holds user files.
final documentsFolderProvider = FutureProvider<Directory>(
  (_) => getApplicationDocumentsDirectory(),
);

/// Resolves a stored file path. The database keeps paths relative to the
/// documents folder, because iOS can move that folder on an app update.
File resolveAppFile(Directory documents, String storedPath) =>
    File(p.join(documents.path, storedPath));
