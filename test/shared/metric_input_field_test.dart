import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/theme/app_theme.dart';
import 'package:yakada/shared/widgets/metric_input_field.dart';

void main() {
  testWidgets('a swipe that starts on the input dismisses the row', (
    tester,
  ) async {
    var dismissed = false;
    await tester.pumpWidget(_host(() => dismissed = true));

    await tester.drag(
      find.byType(MetricInputField),
      const Offset(-600, 0),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(dismissed, isTrue);
  });

  testWidgets('a tap focuses the input and opens the keyboard', (tester) async {
    await tester.pumpWidget(_host(() {}));

    await tester.tapAt(tester.getCenter(find.byType(MetricInputField)));
    await tester.pump();

    expect(tester.testTextInput.isVisible, isTrue);
  });
}

Widget _host(VoidCallback onDismissed) => ProviderScope(
  overrides: [
    settingsProvider.overrideWith(() => SettingsNotifier(const AppSettings())),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Dismissible(
        key: const ValueKey('row'),
        onDismissed: (_) => onDismissed(),
        child: MetricInputField(
          field: SetField.reps,
          canonicalValue: 8,
          placeholder: null,
          onChanged: (_) {},
        ),
      ),
    ),
  ),
);
