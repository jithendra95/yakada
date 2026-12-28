import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/shared.dart';

/// Shows async data and keeps the last data on screen, dimmed, while a new
/// filter loads. The first data fades in after a wait. The layout does not jump
/// between two results.
class HeldAsync<T> extends StatefulWidget {
  const HeldAsync({
    super.key,
    required this.value,
    required this.builder,
    required this.onRetry,
    this.loadingHeight = 120,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final double loadingHeight;

  @override
  State<HeldAsync<T>> createState() => _HeldAsyncState<T>();
}

class _HeldAsyncState<T> extends State<HeldAsync<T>> {
  ({T data})? _last;

  @override
  void initState() {
    super.initState();
    _hold();
  }

  @override
  void didUpdateWidget(HeldAsync<T> old) {
    super.didUpdateWidget(old);
    _hold();
  }

  void _hold() {
    if (widget.value.hasValue) _last = (data: widget.value.value as T);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.value.hasError && !widget.value.isLoading) {
      return ErrorRetry(onRetry: widget.onRetry);
    }
    final last = _last;
    // Stays in the tree while loading, so the first data fades in.
    return AnimatedOpacity(
      opacity:
          last == null
              ? 0
              : widget.value.hasValue
              ? 1
              : 0.5,
      duration: context.motion(Motion.quick),
      child:
          last == null
              ? SizedBox(height: widget.loadingHeight)
              : widget.builder(last.data),
    );
  }
}
