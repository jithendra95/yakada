import 'package:flutter/material.dart';

import '../shared/shared.dart';

/// Keeps every tab alive, as `StatefulShellRoute.indexedStack` does, and fades
/// the chosen one in.
class TabFade extends StatefulWidget {
  const TabFade({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<TabFade> with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(TabFade old) {
    super.didUpdateWidget(old);
    if (widget.currentIndex == old.currentIndex) return;
    final duration = context.motion(Motion.quick);
    if (duration == Duration.zero) {
      _opacity.value = 1;
      return;
    }
    _opacity
      ..value = 0
      ..animateTo(1, duration: duration, curve: Motion.curve);
  }

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: IndexedStack(
      index: widget.currentIndex,
      children: [
        for (final (i, tab) in widget.children.indexed)
          TickerMode(enabled: i == widget.currentIndex, child: tab),
      ],
    ),
  );
}
