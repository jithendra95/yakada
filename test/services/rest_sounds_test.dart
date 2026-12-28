import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/services/notifications/local_notification_service.dart';
import 'package:yakada/services/notifications/notification_service.dart';

/// RMS of the loudest 0.4 s in dB below full scale.
double _loudness(Uint8List wav) {
  const header = 44;
  const window = 22050 * 2 ~/ 5;
  final data = ByteData.sublistView(wav, header);
  final energy = [0.0];
  for (var i = 0; i < data.lengthInBytes; i += 2) {
    final sample = data.getInt16(i, Endian.little) / 32767;
    energy.add(energy.last + sample * sample);
  }
  var loudest = 0.0;
  for (var i = window; i < energy.length; i++) {
    loudest = max(loudest, energy[i] - energy[i - window]);
  }
  return 10 * log(loudest / window) / ln10;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  File asset(String name) => File('assets/sounds/$name.wav');

  test('levels differ clearly, and sounds of one level match', () {
    const expected = {
      SoundLevel.low: -32,
      SoundLevel.normal: -23,
      SoundLevel.high: -14,
    };
    for (final sound in RestSound.values) {
      for (final MapEntry(key: level, value: decibels) in expected.entries) {
        final name = restSoundName(sound, level)!;
        final bytes = asset(name).readAsBytesSync();
        expect(_loudness(bytes), closeTo(decibels, 0.5), reason: name);
        expect(
          File('android/app/src/main/res/raw/$name.wav').readAsBytesSync(),
          bytes,
          reason: 'Android plays another $name',
        );
      }
    }
  });

  test('iOS replaces an old sound of the same length', () async {
    final library = Directory.systemTemp.createTempSync('sounds');
    addTearDown(() => library.deleteSync(recursive: true));
    final name = restSoundName(RestSound.chime, SoundLevel.low)!;
    final bytes = asset(name).readAsBytesSync();
    final installed =
        File('${library.path}/Sounds/$name.wav')
          ..createSync(recursive: true)
          ..writeAsBytesSync(Uint8List(bytes.length));
    await installRestSounds(library);
    expect(installed.readAsBytesSync(), bytes);
  });
}
