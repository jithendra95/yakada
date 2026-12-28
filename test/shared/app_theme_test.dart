import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/shared/theme/app_theme.dart';

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    test('$name component text styles have explicit sizes', () {
      expect(theme.appBarTheme.titleTextStyle?.fontSize, 18);
      expect(
        theme.navigationBarTheme.labelTextStyle?.resolve({})?.fontSize,
        12,
      );
      expect(theme.snackBarTheme.contentTextStyle?.fontSize, 14);
    });
  }
}
