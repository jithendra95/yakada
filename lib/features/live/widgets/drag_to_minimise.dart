import 'package:flutter/material.dart';

/// Lets a downward drag on [child] pull the whole page down. The page follows
/// the finger, then closes or springs back.
class DragToMinimise extends StatefulWidget {
  const DragToMinimise({super.key, required this.child});

  final Widget child;

  @override
  State<DragToMinimise> createState() => _DragToMinimiseState();
}

class _DragToMinimiseState extends State<DragToMinimise> {
  /// The curve of the `/live` page transition.
  static const _curve = Curves.easeOutCubic;

  double _offset = 0;
  bool _dragging = false;
  NavigatorState? _navigator;

  // The route's own controller drives the page, as the iOS back gesture does.
  AnimationController? get _controller =>
      // ignore: invalid_use_of_protected_member
      ModalRoute.of(context)?.controller;

  /// The controller value that puts the page [fraction] of its height down.
  static double _valueFor(double fraction) {
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 20; i++) {
      final mid = (low + high) / 2;
      _curve.transform(mid) < 1 - fraction ? low = mid : high = mid;
    }
    return high;
  }

  void _start(DragStartDetails _) {
    final controller = _controller;
    final navigator = Navigator.of(context);
    if (controller == null || controller.isAnimating || !navigator.canPop()) {
      return;
    }
    _offset = 0;
    _dragging = true;
    _navigator = navigator..didStartUserGesture();
  }

  void _update(DragUpdateDetails details) {
    if (!_dragging) return;
    final height = MediaQuery.sizeOf(context).height;
    _offset = (_offset + details.delta.dy).clamp(0, height);
    _controller?.value = _valueFor(_offset / height);
  }

  void _end({double velocity = 0}) {
    if (!_dragging) return;
    _dragging = false;
    final controller = _controller;
    final close =
        velocity > 700 ||
        velocity > -300 && _offset > MediaQuery.sizeOf(context).height * 0.2;
    if (close) {
      Navigator.of(context).pop();
    } else {
      controller?.animateTo(
        1,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
    _navigator?.didStopUserGesture();
    _navigator = null;
  }

  @override
  void dispose() {
    _navigator?.didStopUserGesture();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: _start,
    onVerticalDragUpdate: _update,
    onVerticalDragEnd: (d) => _end(velocity: d.velocity.pixelsPerSecond.dy),
    onVerticalDragCancel: _end,
    child: widget.child,
  );
}
