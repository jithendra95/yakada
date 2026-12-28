import 'package:flutter/cupertino.dart'
    show CupertinoTextThemeData, CupertinoThemeData;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_tokens.dart';

abstract final class AppTheme {
  /// The system font covers characters that Inter leaves out.
  static const fontFamily = 'Inter';

  static ThemeData light() => _light;
  static ThemeData dark() => _dark;

  // An `InkBlock` uses the dark theme on every build, so build it once.
  static final _light = _build(AppTokens.light, Brightness.light);
  static final _dark = _build(AppTokens.dark, Brightness.dark);

  static ThemeData _build(AppTokens t, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: t.accent,
      brightness: brightness,
    ).copyWith(
      primary: t.accent,
      onPrimary: t.onAccent,
      primaryContainer: t.raised,
      onPrimaryContainer: t.text,
      secondary: t.ink,
      onSecondary: t.onInk,
      secondaryContainer: t.raised,
      onSecondaryContainer: t.text,
      tertiary: t.ink,
      onTertiary: t.onInk,
      tertiaryContainer: t.ink,
      onTertiaryContainer: t.onInk,
      // Red is the brand colour, so errors use the strongest neutral.
      error: t.ink,
      onError: t.onInk,
      surface: t.surface,
      onSurface: t.text,
      onSurfaceVariant: t.textMuted,
      surfaceContainerLowest: t.background,
      surfaceContainerLow: t.surface,
      surfaceContainer: t.surface,
      surfaceContainerHigh: t.surface,
      surfaceContainerHighest: t.raised,
      outline: t.textMuted,
      outlineVariant: t.outline,
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: t.background,
      extensions: [t],
    );
    final text = _text(base.textTheme);
    const rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(Radii.m)),
    );
    // Material adds invisible space around it up to [minTouchTarget].
    const buttonSize = Size(64, 40);
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.m),
          borderSide: side,
        );
    WidgetStateColor whenSelected(Color on, Color off) =>
        WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? on : off,
        );

    return base.copyWith(
      textTheme: text,
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        textTheme: CupertinoTextThemeData(
          pickerTextStyle: text.headlineSmall?.copyWith(
            color: t.text,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
      // Android follows the back gesture if the manifest turns it on. Other
      // Android changes keep the default zoom. iOS keeps its swipe.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      dividerTheme: DividerThemeData(color: t.outline, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: t.bar,
        foregroundColor: t.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: t.text),
        systemOverlayStyle: overlayStyle(brightness),
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.m),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.textMuted,
        // One line gets 48, two lines grow to about 60.
        minTileHeight: minTouchTarget,
        minVerticalPadding: 10,
        titleTextStyle: text.bodyLarge?.copyWith(color: t.text),
        subtitleTextStyle: text.bodySmall?.copyWith(color: t.textMuted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.bar,
        indicatorColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        height: 64,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color:
                states.contains(WidgetState.selected) ? t.accent : t.textMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected) ? t.text : t.textMuted,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: t.text,
        unselectedLabelColor: t.textMuted,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        indicatorColor: t.accent,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: t.outline,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.text,
          minimumSize: buttonSize,
          shape: rounded,
          side: BorderSide(color: t.outline),
          textStyle: text.labelLarge,
        ),
      ),
      // Neutral, so that a page keeps one red action.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.text,
          minimumSize: const Size(minTouchTarget, 40),
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.accent,
        foregroundColor: t.onAccent,
        elevation: 2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.l)),
        ),
        extendedTextStyle: text.labelLarge,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: whenSelected(t.ink, Colors.transparent),
          foregroundColor: whenSelected(t.onInk, t.text),
          side: WidgetStatePropertyAll(BorderSide(color: t.outline)),
          shape: const WidgetStatePropertyAll(rounded),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: whenSelected(t.ink, t.raised),
        thumbColor: whenSelected(t.onInk, t.textMuted),
        trackOutlineColor: whenSelected(t.ink, t.textMuted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.raised,
        hintStyle: TextStyle(color: t.textMuted, fontWeight: FontWeight.w400),
        labelStyle: TextStyle(color: t.textMuted),
        floatingLabelStyle: TextStyle(color: t.textMuted),
        errorStyle: text.bodySmall?.copyWith(color: t.text).strong,
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(BorderSide(color: t.accent, width: 2)),
        errorBorder: border(BorderSide(color: t.ink, width: 2)),
        focusedErrorBorder: border(BorderSide(color: t.ink, width: 2)),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: t.raised,
        selectedColor: t.ink,
        checkmarkColor: t.onInk,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: Gap.xs, vertical: 6),
        labelStyle: text.labelLarge?.copyWith(color: t.text),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        dragHandleColor: t.outline,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.l)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        titleTextStyle: text.titleLarge?.copyWith(color: t.text),
        contentTextStyle: text.bodyMedium?.copyWith(color: t.textMuted),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.l),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: t.onInk),
        actionTextColor:
            brightness == Brightness.dark
                ? AppTokens.light.accentText
                : AppTokens.dark.accentText,
        shape: rounded,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: t.surface,
        headerBackgroundColor: t.hero,
        headerForegroundColor: AppTokens.dark.text,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: t.surface,
        dialBackgroundColor: t.raised,
        hourMinuteColor: whenSelected(t.ink, t.raised),
        hourMinuteTextColor: whenSelected(t.onInk, t.text),
        dayPeriodColor: whenSelected(t.ink, Colors.transparent),
        dayPeriodTextColor: whenSelected(t.onInk, t.text),
      ),
    );
  }

  static SystemUiOverlayStyle overlayStyle(Brightness brightness) =>
      (brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          );

  /// A calm scale: regular text, medium labels, and semibold titles. Equal
  /// digit widths stop timers and columns from jumping.
  static TextTheme _text(TextTheme theme) {
    TextStyle? style(
      TextStyle? base,
      double size,
      double lineHeight,
      FontWeight weight, [
      double spacing = 0,
    ]) => base?.copyWith(
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      letterSpacing: spacing,
      // Centres the capitals next to icons.
      leadingDistribution: TextLeadingDistribution.even,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    const regular = FontWeight.w400;
    const medium = FontWeight.w500;
    const semi = FontWeight.w600;
    return theme.copyWith(
      displayLarge: style(theme.displayLarge, 40, 48, semi, -0.8),
      displayMedium: style(theme.displayMedium, 36, 44, semi, -0.7),
      displaySmall: style(theme.displaySmall, 32, 40, semi, -0.6),
      headlineLarge: style(theme.headlineLarge, 28, 36, semi, -0.5),
      headlineMedium: style(theme.headlineMedium, 24, 32, semi, -0.4),
      headlineSmall: style(theme.headlineSmall, 20, 28, semi, -0.3),
      titleLarge: style(theme.titleLarge, 18, 24, semi, -0.2),
      titleMedium: style(theme.titleMedium, 16, 24, semi, -0.1),
      titleSmall: style(theme.titleSmall, 14, 20, semi),
      bodyLarge: style(theme.bodyLarge, 15, 22, regular),
      bodyMedium: style(theme.bodyMedium, 14, 20, regular),
      bodySmall: style(theme.bodySmall, 13, 18, regular),
      labelLarge: style(theme.labelLarge, 14, 20, medium),
      labelMedium: style(theme.labelMedium, 12, 16, medium),
      labelSmall: style(theme.labelSmall, 11, 16, medium, 0.2),
    );
  }
}
