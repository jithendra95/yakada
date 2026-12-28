import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

String _time(int seconds) => seconds == 0 ? 'Off' : formatDuration(seconds);

/// "1:30", "Off", or "Default (1:30)" for null.
String restLabel(int? seconds, {required int fallback}) =>
    seconds == null ? 'Default (${_time(fallback)})' : _time(seconds);

enum _Rest { standard, custom, off }

/// Returns the chosen rest, where null seconds means the default. Returns null
/// if the user cancels.
Future<({int? seconds})?> showRestChoice(
  BuildContext context, {
  required int? current,
  required int fallback,
}) async {
  final choice = await showActionSheet<_Rest>(
    context,
    title: 'Rest timer',
    actions: [
      SheetAction(
        value: _Rest.standard,
        label: restLabel(null, fallback: fallback),
        isSelected: current == null,
      ),
      SheetAction(
        value: _Rest.custom,
        label:
            current == null || current == 0
                ? 'Set a time'
                : 'Set a time (${_time(current)})',
        isSelected: current != null && current > 0,
      ),
      SheetAction(value: _Rest.off, label: 'Off', isSelected: current == 0),
    ],
  );
  switch (choice) {
    case null:
      return null;
    case _Rest.standard:
      return (seconds: null);
    case _Rest.off:
      return (seconds: 0);
    case _Rest.custom:
      if (!context.mounted) return null;
      final start = current == null || current == 0 ? fallback : current;
      final seconds = await showDurationPicker(
        context,
        title: 'Rest timer',
        initialSeconds: start == 0 ? 90 : start,
        secondInterval: 5,
      );
      return seconds == null ? null : (seconds: seconds);
  }
}
