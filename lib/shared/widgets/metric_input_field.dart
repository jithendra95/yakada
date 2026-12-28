import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../format/formatters.dart';
import '../theme/app_tokens.dart';

/// Numeric input for one set value. Takes and returns canonical units
/// (kilograms, repetitions, seconds, metres) and displays the user's units.
///
/// The field owns its text. An external [canonicalValue] replaces the text only
/// when it differs from what the text means, so typing never jumps.
///
/// A text field claims horizontal drags, which blocks the swipe of its row.
/// Until the field has focus, a cover takes the tap and lets the row drag.
class MetricInputField extends ConsumerStatefulWidget {
  const MetricInputField({
    super.key,
    required this.field,
    required this.canonicalValue,
    required this.placeholder,
    required this.onChanged,
    this.focusNode,
    this.shortDistance = false,
    this.placeholderText,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.hasError = false,
    this.enabled = true,
  });

  final SetField field;
  final num? canonicalValue;
  final num? placeholder;

  /// Receives null when the text is empty or not a number.
  final ValueChanged<num?> onChanged;
  final FocusNode? focusNode;

  /// Shows distances in metres or yards. Use it for weight & distance types.
  final bool shortDistance;

  /// Replaces the formatted [placeholder], for example with "8–12".
  final String? placeholderText;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  /// Marks the field with an outline and a sign, because red means the brand.
  final bool hasError;

  final bool enabled;

  @override
  ConsumerState<MetricInputField> createState() => _MetricInputFieldState();
}

class _MetricInputFieldState extends ConsumerState<MetricInputField> {
  late Formatters _format = ref.read(formattersProvider);
  late final _controller = TextEditingController(
    text: _toText(widget.canonicalValue),
  );
  FocusNode? _ownFocusNode;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(MetricInputField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownFocusNode)?.removeListener(_onFocusChange);
      _focusNode.addListener(_onFocusChange);
    }
    if (old.canonicalValue != widget.canonicalValue ||
        old.field != widget.field ||
        old.shortDistance != widget.shortDistance) {
      if (!_matches(_parse(_controller.text), widget.canonicalValue)) {
        _setText(_toText(widget.canonicalValue));
      }
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _ownFocusNode?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else if (widget.field == SetField.duration) {
      // Turns a literal "0:90" into "1:30".
      final seconds = _parse(_controller.text);
      if (seconds != null) _setText(_toText(seconds));
    }
  }

  void _setText(String text) {
    if (text == _controller.text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  static bool _matches(num? a, num? b) =>
      a == null || b == null ? a == b : (a - b).abs() < 1e-6;

  String _toText(num? value) {
    if (value == null) return '';
    return switch (widget.field) {
      SetField.weight => _format.weight(value.toDouble(), withUnit: false),
      SetField.reps => '${value.round()}',
      SetField.duration => formatDuration(value.round()),
      SetField.distance => _format.distance(
        value.toDouble(),
        withUnit: false,
        short: widget.shortDistance,
      ),
    };
  }

  num? _parse(String text) {
    switch (widget.field) {
      case SetField.reps:
        return int.tryParse(text);
      case SetField.duration:
        return parseDurationDigits(text);
      case SetField.weight:
        final value = parseDecimal(text);
        return value == null
            ? null
            : weightFromDisplay(value, _format.weightUnit);
      case SetField.distance:
        final value = parseDecimal(text);
        if (value == null) return null;
        return widget.shortDistance
            ? shortDistanceFromDisplay(value, _format.distanceUnit)
            : distanceFromDisplay(value, _format.distanceUnit);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(formattersProvider, (_, next) {
      setState(() => _format = next);
      _setText(_toText(widget.canonicalValue));
    });
    final tokens = context.tokens;
    final isDecimal =
        widget.field == SetField.weight || widget.field == SetField.distance;
    final hint = widget.placeholderText ?? _toText(widget.placeholder);
    return Semantics(
      label: switch (widget.field) {
        SetField.weight => 'Weight',
        SetField.reps => 'Reps',
        SetField.duration => 'Time',
        SetField.distance => 'Distance',
      },
      child: _FocusCover(
        hasError: widget.hasError,
        focusNode: _focusNode,
        enabled: widget.enabled,
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          enabled: widget.enabled,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          style: context.textStyles.titleMedium,
          keyboardType: TextInputType.numberWithOptions(decimal: isDecimal),
          textInputAction: widget.textInputAction,
          inputFormatters: [
            switch (widget.field) {
              SetField.reps => FilteringTextInputFormatter.digitsOnly,
              SetField.duration => const DurationInputFormatter(),
              _ => const DecimalInputFormatter(),
            },
            if (widget.field == SetField.reps)
              LengthLimitingTextInputFormatter(5),
          ],
          onChanged: (text) => widget.onChanged(_parse(text)),
          onSubmitted:
              widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint.isEmpty ? '–' : hint,
            // Lighter than a typed value, so the difference is not colour only.
            hintStyle: TextStyle(
              color: tokens.textMuted,
              fontWeight: FontWeight.w400,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: Gap.xs,
              vertical: 10,
            ),
            enabledBorder:
                widget.hasError
                    ? OutlineInputBorder(
                      borderRadius: BorderRadius.circular(Radii.m),
                      borderSide: BorderSide(color: tokens.ink, width: 2),
                    )
                    : null,
          ),
        ),
      ),
    );
  }
}

class _FocusCover extends StatelessWidget {
  const _FocusCover({
    required this.focusNode,
    required this.enabled,
    required this.hasError,
    required this.child,
  });

  final FocusNode focusNode;
  final bool enabled;
  final bool hasError;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      if (hasError)
        Positioned(
          top: 3,
          right: 3,
          child: Icon(Icons.error, size: 14, color: context.tokens.ink),
        ),
      if (enabled)
        Positioned.fill(
          child: ListenableBuilder(
            listenable: focusNode,
            builder:
                (_, _) =>
                    focusNode.hasFocus
                        ? const SizedBox.shrink()
                        : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          excludeFromSemantics: true,
                          onTap: focusNode.requestFocus,
                        ),
          ),
        ),
    ],
  );
}

/// Allows digits and one separator. Rejects any other edit.
class DecimalInputFormatter extends TextInputFormatter {
  const DecimalInputFormatter();

  static final _pattern = RegExp(r'^\d{0,6}([.,]\d{0,3})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => _pattern.hasMatch(newValue.text) ? newValue : oldValue;
}

/// Fills `h:mm:ss` from the right while the user types digits.
class DurationInputFormatter extends TextInputFormatter {
  const DurationInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp('^0+'), '');
    if (digits.length > 6) return oldValue;
    if (digits.isEmpty) return TextEditingValue.empty;
    final padded = digits.padLeft(3, '0');
    final split = padded.length - 2;
    final seconds = padded.substring(split);
    final head = padded.substring(0, split);
    final text =
        head.length > 2
            ? '${head.substring(0, head.length - 2)}:'
                '${head.substring(head.length - 2)}:$seconds'
            : '$head:$seconds';
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
