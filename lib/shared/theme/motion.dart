import 'package:flutter/animation.dart';

/// Lengths in milliseconds for `context.motion`, and the shared curve.
abstract final class Motion {
  /// Fades and tab changes.
  static const quick = 150;

  /// Rows, cards, and docks that open or close.
  static const resize = 200;

  /// Charts and totals that move to new values.
  static const values = 280;

  /// Starts fast, so a tap gets an answer at once.
  static const curve = Curves.easeOutCubic;
}
