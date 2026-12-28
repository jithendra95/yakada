import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../shared/widgets/dialogs.dart';

/// Asks before the user leaves with unsaved changes. Leave with
/// `Navigator.maybePop` to trigger the question, and with `pop` to skip it.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({
    super.key,
    required this.isDirty,
    required this.child,
  });

  final ValueListenable<bool> isDirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: isDirty,
    child: child,
    builder:
        (context, dirty, child) => PopScope<Object?>(
          canPop: !dirty,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final discard = await confirmDialog(
              context,
              title: 'Discard changes?',
              message: 'Your changes are not saved yet.',
              confirmLabel: 'Discard',
              cancelLabel: 'Keep editing',
              isDestructive: true,
            );
            if (discard && context.mounted) Navigator.pop(context);
          },
          child: child!,
        ),
  );
}
