import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/features/settings/data/file_gateway.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/hevy_export.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

class _Files implements FileGateway {
  /// Text, null for a cancel, or an exception to throw.
  Object? picked;

  @override
  Future<String?> pickText() async {
    if (picked case final Exception error) throw error;
    return picked as String?;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Files files;

  Future<TestEnv> pump(
    WidgetTester tester, {
    String location = Routes.importHevy,
    Future<void> Function(TestEnv)? prepare,
  }) {
    files = _Files();
    return pumpApp(
      tester,
      initialLocation: location,
      overrides: [fileGatewayProvider.overrideWithValue(files)],
      prepare: prepare,
    );
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  final csv = hevyCsv([
    hevyRow(exercise: 'Bench Press (Barbell)', kg: 100, reps: 5),
    hevyRow(exercise: 'Zercher Squat', kg: 60, reps: 5),
    hevyRow(start: 'soon', reps: 5),
  ]);

  testWidgets('the empty home screen leads to a checked import', (
    tester,
  ) async {
    final env = await pump(tester, location: Routes.home);
    await tap(tester, 'Import from Hevy');
    expect(
      find.text('Profile > Settings > Export & Import Data'),
      findsOneWidget,
    );

    await tap(tester, 'Choose a file');
    expect(find.text('Choose a file'), findsOneWidget, reason: 'cancelled');

    files.picked = csv;
    await tap(tester, 'Choose a file');
    expect(find.text('28 Mar 2025 – 28 Mar 2025'), findsOneWidget);
    expect(find.text('Line 4'), findsOneWidget);
    expect(find.text('Zercher Squat'), findsOneWidget);
    expect(await env.workouts.count(), 0);

    await tap(tester, 'Import 1 workout');
    expect(
      find.text('Added 1 workout with 2 sets and 1 new exercise.'),
      findsOneWidget,
    );
    await tap(tester, 'See your history');
    expect(find.text('Leg day'), findsOneWidget);
  });

  testWidgets('a known file offers no import', (tester) async {
    await pump(
      tester,
      prepare: (env) async {
        final service = env.container.read(importServiceProvider);
        await service.importFile((await service.previewHevy(csv)).file);
      },
    );
    files.picked = csv;
    await tap(tester, 'Choose a file');
    expect(find.text('Nothing to import'), findsOneWidget);
    expect(find.text('Already imported'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsNothing);
  });

  testWidgets('a wrong file shows why and clears the last preview', (
    tester,
  ) async {
    await pump(tester);
    files.picked = csv;
    await tap(tester, 'Choose a file');
    files.picked = 'a,b\n1,2';
    await tap(tester, 'Choose another file');
    expect(find.textContaining('not a Hevy workout export'), findsOneWidget);
    expect(find.text('Import 1 workout'), findsNothing);
    files.picked = const FormatException();
    await tap(tester, 'Choose a file');
    expect(find.textContaining('not a text file'), findsOneWidget);
  });

  testWidgets('a workout in progress blocks the import', (tester) async {
    await pump(tester, prepare: (env) => env.active.startEmpty());
    files.picked = csv;
    await tap(tester, 'Choose a file');
    expect(find.text('Ready to import'), findsNothing);
    expect(find.textContaining('Finish or discard'), findsOneWidget);
  });
}
