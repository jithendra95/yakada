import 'package:flutter/material.dart';

import '../../domain/domain.dart';
import '../format/labels.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// A block from edge to edge. Panels in a list have a gap of [Gap.s], which
/// shows the background as a band.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.l),
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.surface,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A rounded card for one object that the user picks from a list or grid.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.l),
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A black block for the state that matters now: the week, the live workout,
/// the rest timer. Its content uses the dark theme in both modes.
class InkBlock extends StatelessWidget {
  const InkBlock({super.key, required this.builder, this.shape});

  /// Read the tokens from this context, not from the one around the block.
  final WidgetBuilder builder;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final color = context.tokens.hero;
    return Theme(
      data: AppTheme.dark(),
      child: Material(
        color: color,
        shape: shape,
        textStyle: AppTheme.dark().textTheme.bodyMedium,
        child: Builder(builder: builder),
      ),
    );
  }
}

/// The bar of a tab root, with a large title.
class TabAppBar extends AppBar {
  TabAppBar(BuildContext context, String title, {super.key, super.actions})
    : super(
        title: Text(title, style: context.textStyles.headlineMedium),
        actionsPadding: const EdgeInsets.only(right: Gap.xs),
      );
}

/// Filters directly below an app bar. They share its colour.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.tokens.bar,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.only(bottom: Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

/// The title at the top of a sheet.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.only(bottom: Gap.m),
    child: Semantics(
      header: true,
      child: Text(text, style: context.textStyles.titleLarge),
    ),
  );
}

/// The title of a sheet with its button on the right.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key, required this.onDone});

  final String title;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.s, Gap.xs),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: context.textStyles.titleLarge),
          ),
        ),
        TextButton(onPressed: onDone, child: const Text('Done')),
      ],
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.action,
    this.isQuiet = false,
    this.padding = const EdgeInsets.fromLTRB(Gap.l, Gap.l, Gap.l, Gap.s),
  });

  final String title;

  /// Usually a [TextButton] or [IconButton].
  final Widget? action;

  /// Names a group of rows that carry the page, such as settings.
  final bool isQuiet;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style:
                  isQuiet
                      ? context.textStyles.labelLarge?.copyWith(
                        color: context.tokens.textMuted,
                      )
                      : context.textStyles.titleMedium,
            ),
          ),
        ),
        if (action case final action?) action,
      ],
    ),
  );
}

/// A quiet title above a list, such as a month or a letter.
class ListLabel extends StatelessWidget {
  const ListLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.l, Gap.l, Gap.s),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: context.textStyles.labelLarge?.copyWith(
          color: context.tokens.textMuted,
        ),
      ),
    ),
  );
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.caption,
    this.isLarge = false,
  });

  final String label;
  final String value;
  final bool isLarge;
  final IconData? icon;

  /// A second line, such as a change against the previous period.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final valueStyle =
        isLarge
            ? context.textStyles.headlineSmall
            : context.textStyles.titleMedium;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(right: Gap.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: context.tokens.textMuted),
                  const SizedBox(width: Gap.xs),
                ],
                Flexible(child: _fit(context, label, muted!)),
              ],
            ),
            _fit(context, value, valueStyle!),
            if (caption != null) Text(caption!, style: muted),
          ],
        ),
      ),
    );
  }

  /// Shrinks long text but keeps the line height, so tiles in a row align.
  Widget _fit(BuildContext context, String text, TextStyle style) => SizedBox(
    height: MediaQuery.textScalerOf(
      context,
    ).scale(style.fontSize! * (style.height ?? 1.2)),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, style: style),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: context.tokens.raised,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: context.tokens.textMuted),
          ),
          const SizedBox(height: Gap.l),
          Text(
            title,
            style: context.textStyles.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (message != null) ...[
            const SizedBox(height: Gap.xs),
            Text(
              message!,
              style: context.textStyles.bodyMedium?.copyWith(
                color: context.tokens.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[const SizedBox(height: Gap.l), action!],
        ],
      ),
    ),
  );
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({
    super.key,
    this.message = 'Something went wrong.',
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.error_outline,
    title: message,
    action: OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
  );
}

enum ButtonTone {
  /// The one main action of a page.
  red,

  /// A strong action that repeats or that sits next to a red one.
  ink,

  /// Everything else.
  quiet,
}

/// Full-width action. A quiet button is lower than a strong one.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isBusy = false,
    this.tone = ButtonTone.red,
  });

  static const _strongSize = Size(64, 48);

  final ButtonTone tone;

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      style: switch (tone) {
        ButtonTone.red => FilledButton.styleFrom(minimumSize: _strongSize),
        ButtonTone.ink => FilledButton.styleFrom(
          minimumSize: _strongSize,
          backgroundColor: context.tokens.ink,
          foregroundColor: context.tokens.onInk,
        ),
        ButtonTone.quiet => FilledButton.styleFrom(
          backgroundColor: context.tokens.raised,
          foregroundColor: context.tokens.text,
        ),
      },
      onPressed: isBusy ? null : onPressed,
      child:
          isBusy
              ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18),
                    const SizedBox(width: Gap.s),
                  ],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
    ),
  );
}

class MuscleChip extends StatelessWidget {
  const MuscleChip(this.muscle, {super.key, this.isPrimary = false});

  final Muscle muscle;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: Gap.xs),
    decoration: BoxDecoration(
      color: context.tokens.raised,
      border: Border.all(
        color: isPrimary ? context.tokens.textMuted : context.tokens.raised,
      ),
      borderRadius: BorderRadius.circular(Radii.s),
    ),
    child: Text(
      muscle.label,
      style: context.textStyles.labelMedium?.copyWith(
        color: isPrimary ? context.tokens.text : context.tokens.textMuted,
      ),
    ),
  );
}

/// One scrollable row of single-choice chips.
class FilterChipRow<T> extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
  });

  final List<T> options;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(
      children: [
        for (final (i, option) in options.indexed) ...[
          if (i > 0) const SizedBox(width: Gap.s),
          ChoiceChip(
            label: Text(labelOf(option)),
            labelStyle: context.textStyles.labelLarge?.copyWith(
              color:
                  option == selected
                      ? context.tokens.onInk
                      : context.tokens.text,
            ),
            selected: option == selected,
            onSelected: (_) => onSelected(option),
          ),
        ],
      ],
    ),
  );
}

/// Medal for non-baseline records. Renders nothing without [kinds].
class RecordMedal extends StatelessWidget {
  const RecordMedal({super.key, required this.kinds, this.size = 18});

  final Iterable<RecordKind> kinds;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (kinds.isEmpty) return const SizedBox.shrink();
    final text = 'Record: ${kinds.map((k) => k.label).join(', ')}';
    return Tooltip(
      message: text,
      triggerMode: TooltipTriggerMode.tap,
      child: Icon(
        Icons.military_tech,
        size: size,
        color: context.tokens.accentText,
      ),
    );
  }
}
