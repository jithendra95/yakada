import 'package:flutter/material.dart';

/// Asks for one text. Returns the trimmed text, or null if the user cancels.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  String confirmLabel = 'Save',
  bool allowEmpty = false,
  int maxLines = 1,
}) => showDialog<String>(
  context: context,
  builder:
      (_) => _PromptDialog(
        title: title,
        initial: initial,
        hint: hint,
        confirmLabel: confirmLabel,
        allowEmpty: allowEmpty,
        maxLines: maxLines,
      ),
);

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.initial,
    required this.hint,
    required this.confirmLabel,
    required this.allowEmpty,
    required this.maxLines,
  });

  final String title;
  final String initial;
  final String? hint;
  final String confirmLabel;
  final bool allowEmpty;
  final int maxLines;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty || widget.allowEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      minLines: 1,
      maxLines: widget.maxLines,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: widget.hint),
      onSubmitted: widget.maxLines == 1 ? (_) => _submit() : null,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ValueListenableBuilder(
        valueListenable: _controller,
        builder:
            (_, value, _) => TextButton(
              onPressed:
                  widget.allowEmpty || value.text.trim().isNotEmpty
                      ? _submit
                      : null,
              child: Text(widget.confirmLabel),
            ),
      ),
    ],
  );
}
