import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Returns true only if the user confirms.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'OK',
  String cancelLabel = 'Cancel',
  bool isDestructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(title),
            content: message == null ? null : Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(cancelLabel),
              ),
              if (isDestructive)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: context.tokens.ink, width: 1.5),
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: Text(confirmLabel),
                )
              else
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(confirmLabel),
                ),
            ],
          ),
    ) ??
    false;

class SheetAction<T> {
  const SheetAction({
    required this.value,
    required this.label,
    this.icon,
    this.subtitle,
    this.isDestructive = false,
    this.isSelected = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? subtitle;
  final bool isDestructive;
  final bool isSelected;
}

/// Shows a list of actions. Returns null if the user closes the sheet.
Future<T?> showActionSheet<T>(
  BuildContext context, {
  String? title,
  String? message,
  required List<SheetAction<T>> actions,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (context) {
    final t = context.tokens;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
                child: Text(title, style: context.textStyles.titleLarge),
              ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
                child: Text(
                  message,
                  style: context.textStyles.bodyMedium?.copyWith(
                    color: t.textMuted,
                  ),
                ),
              ),
            for (final (i, action) in actions.indexed) ...[
              // A line sets destructive actions apart, because red is not free.
              if (action.isDestructive && i > 0)
                const Divider(indent: Gap.l, endIndent: Gap.l),
              ListTile(
                leading: action.icon == null ? null : Icon(action.icon),
                title: Text(action.label),
                subtitle:
                    action.subtitle == null ? null : Text(action.subtitle!),
                titleTextStyle:
                    action.isDestructive || action.isSelected
                        ? context.textStyles.bodyLarge
                            ?.copyWith(color: t.text)
                            .strong
                        : null,
                trailing:
                    action.isSelected
                        ? Icon(Icons.check, color: t.accent)
                        : null,
                onTap: () => Navigator.pop(context, action.value),
              ),
            ],
            const SizedBox(height: Gap.s),
          ],
        ),
      ),
    );
  },
);
