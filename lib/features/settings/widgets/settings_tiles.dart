import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../shared/shared.dart';

/// A titled panel of rows.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    this.title,
    this.action,
    this.footer,
    required this.children,
  });

  final String? title;
  final Widget? action;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?)
          SectionHeader(
            title,
            isQuiet: true,
            action: action,
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.s, Gap.s),
          ),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: Gap.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
        if (footer case final footer?)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, 0),
            child: Text(
              footer,
              style: context.textStyles.bodySmall?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
          ),
      ],
    ),
  );
}

/// One row. Shows [value] and a chevron if it opens something.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.value,
    this.trailing,
    this.onTap,
    this.isDestructive = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? value;

  /// Replaces [value] and the chevron.
  final Widget? trailing;

  /// Null dims the row, unless it has a [trailing] control.
  final VoidCallback? onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isEnabled = onTap != null || trailing != null;
    return Opacity(
      opacity: isEnabled ? 1 : 0.5,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minTouchTarget),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: Gap.l,
              vertical: subtitle == null ? Gap.xs : Gap.s,
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 22, color: t.textMuted),
                  const SizedBox(width: Gap.l),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.textStyles.bodyLarge),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: context.textStyles.bodySmall?.copyWith(
                            color: t.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: Gap.m),
                if (trailing != null)
                  trailing!
                else ...[
                  if (value != null)
                    Text(
                      value!,
                      style: context.textStyles.bodyMedium?.copyWith(
                        color: t.textMuted,
                      ),
                    ),
                  if (onTap != null && !isDestructive)
                    Icon(Icons.chevron_right, size: 20, color: t.textMuted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsSwitch extends StatelessWidget {
  const SettingsSwitch({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    void change(bool next) {
      Haptics.selection();
      onChanged(next);
    }

    return MergeSemantics(
      child: SettingsRow(
        title: title,
        subtitle: subtitle,
        onTap: () => change(!value),
        trailing: Switch(
          value: value,
          onChanged: change,
          // The whole row reacts to taps.
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

/// A row with two to four short options side by side.
class SettingsSegments<T> extends StatelessWidget {
  const SettingsSegments({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String title;
  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SettingsRow(
    title: title,
    trailing: Segments(
      options: options,
      selected: selected,
      labelOf: labelOf,
      onSelected: onSelected,
    ),
  );
}

/// A compact single-choice control.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // The track and the pill are smaller than the touch target.
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.raised,
                borderRadius: BorderRadius.circular(Radii.m),
              ),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in options)
              Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                selected: option == selected,
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.m),
                  onTap: () {
                    if (option == selected) return;
                    Haptics.selection();
                    onSelected(option);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 52,
                      minHeight: minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Gap.xs,
                        vertical: Gap.s,
                      ),
                      child: AnimatedContainer(
                        duration: context.motion(150),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: Gap.m),
                        decoration: BoxDecoration(
                          color:
                              option == selected ? t.ink : Colors.transparent,
                          borderRadius: BorderRadius.circular(Radii.s),
                        ),
                        child: Text(
                          labelOf(option),
                          style: context.textStyles.labelLarge?.copyWith(
                            color: option == selected ? t.onInk : t.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
