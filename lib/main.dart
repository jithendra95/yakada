import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';
import 'shared/theme/app_theme.dart';
import 'shared/widgets/general.dart';

// A release build keeps only libraries that this file reaches.
export 'app/workout_actions.dart' show workoutActionsMain;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(fontLicense);
  await _start();
}

/// Adds Inter to the page of open-source licences.
Stream<LicenseEntry> fontLicense() async* {
  final text = await rootBundle.loadString('assets/fonts/OFL.txt');
  yield LicenseEntryWithLineBreaks(const ['Inter'], text);
}

Future<void> _start() async {
  try {
    final container = await bootstrap();
    runApp(
      UncontrolledProviderScope(container: container, child: const YakadaApp()),
    );
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack, library: 'startup'),
    );
    runApp(const _StartupError());
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: const Scaffold(
      body: ErrorRetry(
        message: 'Yakada could not open its data.',
        onRetry: _start,
      ),
    ),
  );
}
