import 'package:collection/collection.dart';

import '../logic/warmup.dart';
import 'enums.dart';

const _json = DeepCollectionEquality();

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhereOrNull((v) => v.name == name) ?? fallback;

bool _bool(Object? v, bool fallback) => v is bool ? v : fallback;

double _double(Object? v, double fallback) =>
    v is num && v.isFinite && v >= 0 ? v.toDouble() : fallback;

List<double> _doubles(Object? v, List<double> fallback) =>
    v is List && v.every((e) => e is num && e.isFinite && e > 0)
        ? [for (final e in v) (e as num).toDouble()]
        : fallback;

/// Bars, plates, and rounding steps for one weight unit, in that unit.
class PlateSet {
  const PlateSet({
    required this.bars,
    required this.selectedBar,
    required this.plates,
    required this.barbellStep,
    required this.dumbbellStep,
  });

  static const kgDefaults = PlateSet(
    bars: [20, 15, 10],
    selectedBar: 20,
    plates: [25, 20, 15, 10, 5, 2.5, 1.25],
    barbellStep: 2.5,
    dumbbellStep: 2,
  );

  static const lbDefaults = PlateSet(
    bars: [45, 35, 15],
    selectedBar: 45,
    plates: [45, 35, 25, 10, 5, 2.5],
    barbellStep: 5,
    dumbbellStep: 5,
  );

  final List<double> bars;
  final double selectedBar;
  final List<double> plates;
  final double barbellStep;
  final double dumbbellStep;

  PlateSet copyWith({
    List<double>? bars,
    double? selectedBar,
    List<double>? plates,
    double? barbellStep,
    double? dumbbellStep,
  }) => PlateSet(
    bars: bars ?? this.bars,
    selectedBar: selectedBar ?? this.selectedBar,
    plates: plates ?? this.plates,
    barbellStep: barbellStep ?? this.barbellStep,
    dumbbellStep: dumbbellStep ?? this.dumbbellStep,
  );

  Map<String, Object?> toJson() => {
    'bars': bars,
    'selectedBar': selectedBar,
    'plates': plates,
    'barbellStep': barbellStep,
    'dumbbellStep': dumbbellStep,
  };

  static PlateSet fromJson(Object? json, PlateSet fallback) {
    if (json is! Map) return fallback;
    return PlateSet(
      bars: _doubles(json['bars'], fallback.bars),
      selectedBar: _double(json['selectedBar'], fallback.selectedBar),
      plates: _doubles(json['plates'], fallback.plates),
      barbellStep: _double(json['barbellStep'], fallback.barbellStep),
      dumbbellStep: _double(json['dumbbellStep'], fallback.dumbbellStep),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlateSet && _json.equals(toJson(), other.toJson());

  @override
  int get hashCode => _json.hash(toJson());
}

class CalculatorSettings {
  const CalculatorSettings({
    this.kg = PlateSet.kgDefaults,
    this.lb = PlateSet.lbDefaults,
    this.warmupScheme = defaultWarmupScheme,
  });

  final PlateSet kg;
  final PlateSet lb;
  final List<WarmupStep> warmupScheme;

  PlateSet forUnit(WeightUnit unit) => unit == WeightUnit.kg ? kg : lb;

  CalculatorSettings withUnit(WeightUnit unit, PlateSet value) =>
      unit == WeightUnit.kg ? copyWith(kg: value) : copyWith(lb: value);

  CalculatorSettings copyWith({
    PlateSet? kg,
    PlateSet? lb,
    List<WarmupStep>? warmupScheme,
  }) => CalculatorSettings(
    kg: kg ?? this.kg,
    lb: lb ?? this.lb,
    warmupScheme: warmupScheme ?? this.warmupScheme,
  );

  Map<String, Object?> toJson() => {
    'kg': kg.toJson(),
    'lb': lb.toJson(),
    'warmupScheme': [
      for (final s in warmupScheme) {'percent': s.percent, 'reps': s.reps},
    ],
  };

  static CalculatorSettings fromJson(Object? json) {
    if (json is! Map) return const CalculatorSettings();
    final scheme = json['warmupScheme'];
    return CalculatorSettings(
      kg: PlateSet.fromJson(json['kg'], PlateSet.kgDefaults),
      lb: PlateSet.fromJson(json['lb'], PlateSet.lbDefaults),
      warmupScheme:
          scheme is List
              ? [
                for (final s in scheme)
                  if (s is Map && s['percent'] is num && s['reps'] is num)
                    WarmupStep(
                      percent: (s['percent'] as num).toDouble(),
                      reps: (s['reps'] as num).toInt(),
                    ),
              ]
              : defaultWarmupScheme,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CalculatorSettings && _json.equals(toJson(), other.toJson());

  @override
  int get hashCode => _json.hash(toJson());
}

class AppSettings {
  const AppSettings({
    this.weightUnit = WeightUnit.kg,
    this.distanceUnit = DistanceUnit.km,
    this.lengthUnit = LengthUnit.cm,
    this.defaultRestSeconds = 90,
    this.restSound = RestSound.chime,
    this.soundLevel = SoundLevel.normal,
    this.vibrate = true,
    this.previousMode = PreviousMode.anyWorkout,
    this.keepAwake = true,
    this.rpeEnabled = false,
    this.smartSupersetScroll = true,
    this.inlineStopwatch = true,
    this.liveRecordBanner = true,
    this.workoutNotification = true,
    this.includeWarmups = false,
    this.theme = ThemePreference.system,
    this.firstWeekday = DateTime.monday,
    this.calculators = const CalculatorSettings(),
  });

  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final LengthUnit lengthUnit;

  /// Zero turns the timer off for exercises without their own duration.
  final int defaultRestSeconds;
  final RestSound restSound;
  final SoundLevel soundLevel;
  final bool vibrate;
  final PreviousMode previousMode;
  final bool keepAwake;
  final bool rpeEnabled;
  final bool smartSupersetScroll;
  final bool inlineStopwatch;
  final bool liveRecordBanner;

  /// Android only. Shows the active workout and the rest in a notification.
  final bool workoutNotification;

  /// Counts warm-up sets in volume, sets, and records.
  final bool includeWarmups;
  final ThemePreference theme;

  /// [DateTime.monday] (1) to [DateTime.sunday] (7).
  final int firstWeekday;
  final CalculatorSettings calculators;

  AppSettings copyWith({
    WeightUnit? weightUnit,
    DistanceUnit? distanceUnit,
    LengthUnit? lengthUnit,
    int? defaultRestSeconds,
    RestSound? restSound,
    SoundLevel? soundLevel,
    bool? vibrate,
    PreviousMode? previousMode,
    bool? keepAwake,
    bool? rpeEnabled,
    bool? smartSupersetScroll,
    bool? inlineStopwatch,
    bool? liveRecordBanner,
    bool? workoutNotification,
    bool? includeWarmups,
    ThemePreference? theme,
    int? firstWeekday,
    CalculatorSettings? calculators,
  }) => AppSettings(
    weightUnit: weightUnit ?? this.weightUnit,
    distanceUnit: distanceUnit ?? this.distanceUnit,
    lengthUnit: lengthUnit ?? this.lengthUnit,
    defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
    restSound: restSound ?? this.restSound,
    soundLevel: soundLevel ?? this.soundLevel,
    vibrate: vibrate ?? this.vibrate,
    previousMode: previousMode ?? this.previousMode,
    keepAwake: keepAwake ?? this.keepAwake,
    rpeEnabled: rpeEnabled ?? this.rpeEnabled,
    smartSupersetScroll: smartSupersetScroll ?? this.smartSupersetScroll,
    inlineStopwatch: inlineStopwatch ?? this.inlineStopwatch,
    liveRecordBanner: liveRecordBanner ?? this.liveRecordBanner,
    workoutNotification: workoutNotification ?? this.workoutNotification,
    includeWarmups: includeWarmups ?? this.includeWarmups,
    theme: theme ?? this.theme,
    firstWeekday: firstWeekday ?? this.firstWeekday,
    calculators: calculators ?? this.calculators,
  );

  Map<String, Object?> toJson() => {
    'weightUnit': weightUnit.name,
    'distanceUnit': distanceUnit.name,
    'lengthUnit': lengthUnit.name,
    'defaultRestSeconds': defaultRestSeconds,
    'restSound': restSound.name,
    'soundLevel': soundLevel.name,
    'vibrate': vibrate,
    'previousMode': previousMode.name,
    'keepAwake': keepAwake,
    'rpeEnabled': rpeEnabled,
    'smartSupersetScroll': smartSupersetScroll,
    'inlineStopwatch': inlineStopwatch,
    'liveRecordBanner': liveRecordBanner,
    'workoutNotification': workoutNotification,
    'includeWarmups': includeWarmups,
    'theme': theme.name,
    'firstWeekday': firstWeekday,
    'calculators': calculators.toJson(),
  };

  /// Unknown keys are ignored. Missing or invalid values use the defaults.
  factory AppSettings.fromJson(Map<String, Object?> json) {
    const d = AppSettings();
    final rest = json['defaultRestSeconds'];
    final weekday = json['firstWeekday'];
    return AppSettings(
      weightUnit: _enum(WeightUnit.values, json['weightUnit'], d.weightUnit),
      distanceUnit: _enum(
        DistanceUnit.values,
        json['distanceUnit'],
        d.distanceUnit,
      ),
      lengthUnit: _enum(LengthUnit.values, json['lengthUnit'], d.lengthUnit),
      defaultRestSeconds:
          rest is int && rest >= 0 ? rest : d.defaultRestSeconds,
      restSound: _enum(RestSound.values, json['restSound'], d.restSound),
      soundLevel: _enum(SoundLevel.values, json['soundLevel'], d.soundLevel),
      vibrate: _bool(json['vibrate'], d.vibrate),
      previousMode: _enum(
        PreviousMode.values,
        json['previousMode'],
        d.previousMode,
      ),
      keepAwake: _bool(json['keepAwake'], d.keepAwake),
      rpeEnabled: _bool(json['rpeEnabled'], d.rpeEnabled),
      smartSupersetScroll: _bool(
        json['smartSupersetScroll'],
        d.smartSupersetScroll,
      ),
      inlineStopwatch: _bool(json['inlineStopwatch'], d.inlineStopwatch),
      liveRecordBanner: _bool(json['liveRecordBanner'], d.liveRecordBanner),
      workoutNotification: _bool(
        json['workoutNotification'],
        d.workoutNotification,
      ),
      includeWarmups: _bool(json['includeWarmups'], d.includeWarmups),
      theme: _enum(ThemePreference.values, json['theme'], d.theme),
      firstWeekday:
          weekday is int && weekday >= 1 && weekday <= 7
              ? weekday
              : d.firstWeekday,
      calculators: CalculatorSettings.fromJson(json['calculators']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings && _json.equals(toJson(), other.toJson());

  @override
  int get hashCode => _json.hash(toJson());
}
