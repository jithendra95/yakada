import 'package:flutter/material.dart';

import '../../domain/models/enums.dart';

/// Spacing steps.
abstract final class Gap {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
}

/// Corner radii: small marks, then buttons, inputs, and cards, then sheets.
abstract final class Radii {
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
}

const double minTouchTarget = 48;

/// The palette holds red, black, white, and neutral greys, plus gold for
/// records only.
///
/// Red marks the main action, live state, selection, and progress. It never
/// marks an error. Errors and destructive actions use an icon, words, and a
/// strong outline instead.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.background,
    required this.bar,
    required this.surface,
    required this.raised,
    required this.outline,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentText,
    required this.ink,
    required this.onInk,
    required this.hero,
    required this.setComplete,
    required this.record,
    required this.onRecord,
    required this.recordTint,
  });

  /// Shows between full-width panels.
  final Color background;

  /// Top bars and the tab bar.
  final Color bar;
  final Color surface;

  /// Quiet buttons, inputs, and chart tracks.
  final Color raised;
  final Color outline;
  final Color text;
  final Color textMuted;

  /// Red for fills, lines, and icons of at least 18 px.
  final Color accent;
  final Color onAccent;

  /// Red for text and small icons. It reaches a contrast of 4.5.
  final Color accentText;

  /// The strongest neutral: selected controls and secondary buttons.
  final Color ink;
  final Color onInk;

  /// Fill of an `InkBlock`. Dark in both modes.
  final Color hero;

  /// Row tint of a checked set.
  final Color setComplete;

  /// Gold for record medals and fills. It reaches a contrast of 3, so do not
  /// use it for text.
  final Color record;
  final Color onRecord;

  /// Row tint at the peak of a record pulse.
  final Color recordTint;

  /// Chart marks that are not selected.
  Color get chartIdle => Color.lerp(textMuted, surface, 0.45)!;

  /// Grey for easy, red for maximal.
  Color rpeColor(double rpe) =>
      Color.lerp(textMuted, accentText, ((rpe - 6) / 4).clamp(0, 1))!;

  /// Neighbouring groups differ. Always show the group label too.
  Color supersetColor(int group) =>
      [text, accentText, textMuted][group.abs() % 3];

  /// The letter of a type carries the meaning. The colour only supports it.
  Color setTypeColor(SetType type) => switch (type) {
    SetType.normal || SetType.drop => text,
    SetType.warmup => textMuted,
    SetType.failure => accentText,
  };

  static const dark = AppTokens(
    background: Color(0xFF0C0C0C),
    bar: Color(0xFF0C0C0C),
    surface: Color(0xFF171717),
    raised: Color(0xFF262626),
    outline: Color(0xFF333333),
    text: Color(0xFFF5F5F5),
    textMuted: Color(0xFFA6A6A6),
    accent: Color(0xFFE4000B),
    onAccent: Color(0xFFFFFFFF),
    accentText: Color(0xFFFF5A5F),
    ink: Color(0xFFF5F5F5),
    onInk: Color(0xFF141414),
    hero: Color(0xFF1F1F1F),
    setComplete: Color(0xFF2A1517),
    record: Color(0xFFF5C043),
    onRecord: Color(0xFF171717),
    recordTint: Color(0xFF453508),
  );

  static const light = AppTokens(
    background: Color(0xFFF3F3F3),
    bar: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFEFEFEF),
    outline: Color(0xFFE0E0E0),
    text: Color(0xFF171717),
    textMuted: Color(0xFF5E5E5E),
    accent: Color(0xFFE4000B),
    onAccent: Color(0xFFFFFFFF),
    accentText: Color(0xFFC8000A),
    ink: Color(0xFF1C1C1C),
    onInk: Color(0xFFFFFFFF),
    hero: Color(0xFF1C1C1C),
    setComplete: Color(0xFFFDF0F0),
    record: Color(0xFFAD7A00),
    onRecord: Color(0xFFFFFFFF),
    recordTint: Color(0xFFFFE9B0),
  );

  @override
  AppTokens copyWith() => this;

  @override
  AppTokens lerp(AppTokens? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      background: mix(background, other.background),
      bar: mix(bar, other.bar),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      outline: mix(outline, other.outline),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentText: mix(accentText, other.accentText),
      ink: mix(ink, other.ink),
      onInk: mix(onInk, other.onInk),
      hero: mix(hero, other.hero),
      setComplete: mix(setComplete, other.setComplete),
      record: mix(record, other.record),
      onRecord: mix(onRecord, other.onRecord),
      recordTint: mix(recordTint, other.recordTint),
    );
  }
}

extension TextEmphasis on TextStyle {
  /// Marks state or a key word inside plain text.
  TextStyle get strong => copyWith(fontWeight: FontWeight.w600);
}

extension AppThemeContext on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
  TextTheme get textStyles => Theme.of(this).textTheme;

  /// The length of an animation, or zero if the user reduces motion.
  Duration motion(int milliseconds) =>
      MediaQuery.disableAnimationsOf(this)
          ? Duration.zero
          : Duration(milliseconds: milliseconds);
}
