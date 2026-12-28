import 'package:flutter/cupertino.dart'
    show CupertinoTimerPicker, CupertinoTimerPickerMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../format/formatters.dart';
import '../format/labels.dart';
import '../theme/app_tokens.dart';
import 'dialogs.dart';
import 'general.dart';

/// Lays out one set. All rows and the header of an exercise share the same
/// column widths. Pass null for a column to leave it out.
class SetGrid extends StatelessWidget {
  const SetGrid({
    super.key,
    required this.type,
    required this.badge,
    required this.fields,
    this.previous,
    this.rpe,
    this.check,
    this.minHeight = 48,
  });

  final ExerciseType type;
  final Widget badge;

  /// One widget per entry of `type.fields`, in the same order.
  final List<Widget> fields;
  final Widget? previous;
  final Widget? rpe;
  final Widget? check;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    assert(fields.length == type.fields.length);
    final inputTheme = _plainInputs(Theme.of(context));
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
        child: Row(
          children: [
            SizedBox(width: minTouchTarget, child: Center(child: badge)),
            if (previous != null)
              Expanded(flex: 5, child: Center(child: previous)),
            for (final field in fields)
              Expanded(
                flex: fields.length == 1 ? 6 : 4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Theme(data: inputTheme, child: field),
                ),
              ),
            if (rpe != null)
              SizedBox(width: minTouchTarget, child: Center(child: rpe)),
            if (check != null)
              SizedBox(width: minTouchTarget, child: Center(child: check)),
          ],
        ),
      ),
    );
  }
}

/// Numbers without a box.
ThemeData _plainInputs(ThemeData theme) => theme.copyWith(
  inputDecorationTheme: theme.inputDecorationTheme.copyWith(
    fillColor: Colors.transparent,
  ),
);

/// Column titles for a list of [SetGrid] rows.
class SetGridHeader extends ConsumerWidget {
  const SetGridHeader({
    super.key,
    required this.type,
    this.showPrevious = false,
    this.showRpe = false,
    this.showCheck = false,
  });

  final ExerciseType type;
  final bool showPrevious;
  final bool showRpe;
  final bool showCheck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final style = context.textStyles.labelSmall?.copyWith(
      color: context.tokens.textMuted,
    );
    Widget title(String text) => Text(
      text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );
    final weight = format.weightUnit.label.toUpperCase();
    return SetGrid(
      type: type,
      minHeight: 28,
      badge: title('SET'),
      previous: showPrevious ? title('PREVIOUS') : null,
      rpe: showRpe ? title('RPE') : null,
      check:
          showCheck
              ? Icon(Icons.check, size: 16, color: context.tokens.textMuted)
              : null,
      fields: [
        for (final field in type.fields)
          title(switch (field) {
            SetField.weight => switch (type) {
              ExerciseType.weightedBodyweight => '+$weight',
              ExerciseType.assistedBodyweight => '−$weight',
              _ => weight,
            },
            SetField.reps => 'REPS',
            SetField.duration => 'TIME',
            SetField.distance =>
              format
                  .distanceLabel(short: type == ExerciseType.weightDistance)
                  .toUpperCase(),
          }),
      ],
    );
  }
}

/// Shows below a set while the user swipes it away.
class DeleteBackground extends StatelessWidget {
  const DeleteBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ColoredBox(
      color: tokens.ink,
      child: Padding(
        padding: const EdgeInsets.only(right: Gap.l),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ExcludeSemantics(
              child: Text(
                'Delete',
                style: context.textStyles.titleSmall?.copyWith(
                  color: tokens.onInk,
                ),
              ),
            ),
            const SizedBox(width: Gap.s),
            Icon(
              Icons.delete_outline,
              color: tokens.onInk,
              semanticLabel: 'Delete set',
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the side line of a superset over the left edge of [child].
class SupersetFrame extends StatelessWidget {
  const SupersetFrame({super.key, required this.group, required this.child});

  /// Null draws no line.
  final int? group;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      if (group case final group?)
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 3,
          child: ColoredBox(color: context.tokens.supersetColor(group)),
        ),
    ],
  );
}

/// The set number, or the letter of a special type.
class SetTypeBadge extends StatelessWidget {
  const SetTypeBadge({super.key, required this.type, this.number, this.onTap});

  final SetType type;

  /// Position among numbered sets. Shown for normal sets only.
  final int? number;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: number == null ? type.label : '${type.label} $number',
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: minTouchTarget / 2,
      child: SizedBox.square(
        dimension: minTouchTarget,
        child: Center(
          child: Text(
            type.mark ?? '${number ?? '•'}',
            style: context.textStyles.titleSmall?.copyWith(
              color: context.tokens.setTypeColor(type),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The user's choice: a new type, or `delete`. Null if the sheet closes.
typedef SetTypeChoice = ({SetType? type, bool delete});

Future<SetTypeChoice?> showSetTypeSheet(
  BuildContext context, {
  required SetType current,
  bool canDelete = true,
}) => showActionSheet<SetTypeChoice>(
  context,
  title: 'Set type',
  actions: [
    for (final type in SetType.values)
      SheetAction(
        value: (type: type, delete: false),
        label: type.label,
        subtitle: switch (type) {
          SetType.normal => null,
          SetType.warmup => 'Prepares you for the working sets',
          SetType.drop => 'Less weight, right after the set before',
          SetType.failure => 'You could not finish another rep',
        },
        isSelected: type == current,
      ),
    if (canDelete)
      const SheetAction(
        value: (type: null, delete: true),
        label: 'Delete set',
        icon: Icons.delete_outline,
        isDestructive: true,
      ),
  ],
);

String rpeDescription(double rpe) => switch (rpe) {
  >= 10 => 'No reps left',
  >= 9.5 => 'Maybe a little more weight',
  >= 9 => '1 rep left',
  >= 8.5 => '1 to 2 reps left',
  >= 8 => '2 reps left',
  >= 7.5 => '2 to 3 reps left',
  >= 7 => '3 reps left',
  >= 6.5 => '3 to 4 reps left',
  _ => '4 or more reps left',
};

/// Returns the chosen RPE, or a record with null to clear it. Returns null if
/// the sheet closes without a choice.
Future<({double? rpe})?> showRpeSheet(
  BuildContext context, {
  double? current,
}) => showModalBottomSheet<({double? rpe})>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _RpeSheet(current: current),
);

class _RpeSheet extends StatefulWidget {
  const _RpeSheet({this.current});

  final double? current;

  @override
  State<_RpeSheet> createState() => _RpeSheetState();
}

class _RpeSheetState extends State<_RpeSheet> {
  late double _value = widget.current ?? 8;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetTitle('Rate the effort (RPE)'),
            Text(
              formatDecimal(_value),
              style: context.textStyles.displayLarge?.copyWith(
                color: tokens.rpeColor(_value),
              ),
            ),
            Text(
              rpeDescription(_value),
              style: context.textStyles.bodyMedium?.copyWith(
                color: tokens.textMuted,
              ),
            ),
            const SizedBox(height: Gap.l),
            Wrap(
              spacing: Gap.s,
              runSpacing: Gap.s,
              alignment: WrapAlignment.center,
              children: [
                for (var rpe = 6.0; rpe <= 10; rpe += 0.5)
                  ChoiceChip(
                    label: Text(formatDecimal(rpe)),
                    selected: rpe == _value,
                    labelStyle: context.textStyles.labelLarge?.copyWith(
                      color: rpe == _value ? tokens.onInk : tokens.text,
                    ),
                    onSelected: (_) => setState(() => _value = rpe),
                  ),
              ],
            ),
            const SizedBox(height: Gap.l),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, (rpe: null)),
                    child: const Text('Clear'),
                  ),
                ),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, (rpe: _value)),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Picks a duration in seconds. With [allowOff], an "Off" button returns 0.
/// Returns null if the sheet closes without a choice.
Future<int?> showDurationPicker(
  BuildContext context, {
  required int initialSeconds,
  String title = 'Duration',
  bool showHours = false,
  bool allowOff = false,
  int secondInterval = 1,
}) => showModalBottomSheet<int>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (context) {
    final limit = showHours ? 24 * 3600 - 1 : 3599;
    // The picker requires a start value that matches its interval.
    var value =
        initialSeconds.clamp(0, limit) ~/ secondInterval * secondInterval;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetTitle(title),
            CupertinoTimerPicker(
              mode:
                  showHours
                      ? CupertinoTimerPickerMode.hms
                      : CupertinoTimerPickerMode.ms,
              secondInterval: secondInterval,
              initialTimerDuration: Duration(seconds: value),
              onTimerDurationChanged: (d) => value = d.inSeconds,
            ),
            const SizedBox(height: Gap.m),
            Row(
              children: [
                if (allowOff) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, 0),
                      child: const Text('Off'),
                    ),
                  ),
                  const SizedBox(width: Gap.m),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, value),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  },
);
