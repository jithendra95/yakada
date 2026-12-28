import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/motion.dart';

/// Opens and closes [child] from its top edge.
///
/// The widget tree above [child] never changes shape, so typed text and focus
/// survive. An animation that changes direction continues from where it is.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    this.isShown = true,
    this.appear = false,
    this.isInstant = false,
    required this.child,
  });

  /// False closes [child], then unmounts it.
  final bool isShown;

  /// Grows in on the first build. Only the first build reads it.
  final bool appear;

  /// Applies a change of [isShown] without motion.
  final bool isInstant;
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _size = AnimationController(
    vsync: this,
    value: widget.isShown && !widget.appear ? 1 : 0,
  );
  bool _isStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isStarted) return;
    _isStarted = true;
    if (widget.isShown && widget.appear) _run();
  }

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    if (widget.isShown != old.isShown) _run();
  }

  void _run() {
    final target = widget.isShown ? 1.0 : 0.0;
    final duration =
        widget.isInstant ? Duration.zero : context.motion(Motion.resize);
    if (duration == Duration.zero) {
      _size.value = target;
    } else {
      _size.animateTo(target, duration: duration, curve: Motion.curve);
    }
  }

  @override
  void dispose() {
    _size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _size,
    child: SizedBox(width: double.infinity, child: widget.child),
    builder: (_, child) {
      if (!widget.isShown && _size.value == 0) {
        return const SizedBox(width: double.infinity);
      }
      return ClipRect(
        clipBehavior: _size.value < 1 ? Clip.hardEdge : Clip.none,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: _size.value,
          child: child,
        ),
      );
    },
  );
}

/// The space that a removed item leaves behind.
class ItemGap {
  ItemGap(this.height);

  final double height;
  bool isClosed = false;
}

/// Closes an [ItemGap] once. A gap that scrolls away counts as closed.
class ClosingGap extends StatefulWidget {
  ClosingGap(this.gap) : super(key: ObjectKey(gap));

  final ItemGap gap;

  @override
  State<ClosingGap> createState() => _ClosingGapState();
}

class _ClosingGapState extends State<ClosingGap> {
  @override
  void dispose() {
    widget.gap.isClosed = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.gap.isClosed) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: widget.gap.height, end: 0),
      duration: context.motion(Motion.resize),
      curve: Motion.curve,
      onEnd: () => widget.gap.isClosed = true,
      builder: (_, height, _) => SizedBox(height: height),
    );
  }
}
