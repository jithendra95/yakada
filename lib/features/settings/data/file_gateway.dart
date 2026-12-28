import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

final fileGatewayProvider = Provider<FileGateway>((ref) => FileGateway());

/// Moves files between the app and the device. Tests replace it.
class FileGateway {
  /// Lets the user choose a folder. Returns false if the user cancels.
  Future<bool> save(String name, String content) async =>
      await FilePicker.saveFile(
        fileName: name,
        bytes: await _encode(name, content),
      ) !=
      null;

  /// Opens the share sheet. iPads anchor it to [origin].
  Future<void> share(String name, String content, {Rect? origin}) async {
    final folder = await getTemporaryDirectory();
    final file = File(p.join(folder.path, name));
    await file.writeAsBytes(await _encode(name, content), flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], sharePositionOrigin: origin),
    );
  }

  /// Returns the text of a file, or null if the user cancels. Throws
  /// [FormatException] for binary files.
  Future<String?> pickText() async {
    // Android file providers often hide JSON files behind an unknown type, so
    // the picker shows all files.
    final result = await FilePicker.pickFiles();
    final path = result?.files.single.path;
    if (path == null) return null;
    final bytes = await File(path).readAsBytes();
    return compute(utf8.decode, bytes);
  }

  static Future<Uint8List> _encode(String name, String content) => compute(
    utf8.encode,
    // Excel reads UTF-8 only with a byte order mark.
    name.endsWith('.csv') ? '\u{FEFF}$content' : content,
  );
}
