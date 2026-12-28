import 'dart:async';

import 'package:flutter/services.dart';

/// No caller waits for a vibration, so the methods return nothing.
abstract final class Haptics {
  /// A value or tab changed.
  static void selection() => unawaited(HapticFeedback.selectionClick());

  /// A set was checked.
  static void success() => unawaited(HapticFeedback.mediumImpact());

  /// A record was beaten or the rest timer ended.
  static void celebrate() => unawaited(HapticFeedback.heavyImpact());

  /// An action was blocked.
  static void error() => unawaited(HapticFeedback.vibrate());
}
