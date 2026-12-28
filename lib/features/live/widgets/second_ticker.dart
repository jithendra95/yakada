import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';

/// Rebuilds [builder] whenever a whole second has passed since [anchor] or
/// remains until it. Stops while [anchor] is null or a route covers it.
class SecondTicker extends ConsumerStatefulWidget {
  const SecondTicker({super.key, required this.anchor, required this.builder});

  final DateTime? anchor;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  ConsumerState<SecondTicker> createState() => _SecondTickerState();
}

class _SecondTickerState extends ConsumerState<SecondTicker> {
  Timer? _timer;
  bool _enabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled = TickerMode.of(context);
    _schedule();
  }

  @override
  void didUpdateWidget(SecondTicker old) {
    super.didUpdateWidget(old);
    if (old.anchor != widget.anchor) _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    final anchor = widget.anchor;
    if (anchor == null || !_enabled) return;
    final ms =
        ref.read(clockProvider)().difference(anchor).inMilliseconds % 1000;
    // A few extra milliseconds land safely behind the boundary.
    _timer = Timer(Duration(milliseconds: 1005 - ms), () {
      setState(() {});
      _schedule();
    });
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: widget.builder(context, ref.read(clockProvider)()),
  );
}

/// Elapsed time of a session.
class ElapsedText extends StatelessWidget {
  const ElapsedText(this.clock, {super.key, this.style});

  final SessionClock clock;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SecondTicker(
    anchor: clock.runningSince,
    builder:
        (_, now) => Text(
          formatDuration(elapsedSeconds(clock, now)),
          style: style,
          maxLines: 1,
        ),
  );
}

/// Whole seconds until [endsAt], rounded up, so a timer starts at its full
/// duration.
int remainingSeconds(DateTime endsAt, DateTime now) {
  final ms = endsAt.difference(now).inMilliseconds;
  return ms <= 0 ? 0 : (ms / 1000).ceil();
}

class RemainingText extends StatelessWidget {
  const RemainingText(this.endsAt, {super.key, this.style});

  final DateTime endsAt;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SecondTicker(
    anchor: endsAt,
    builder:
        (_, now) => Text(
          formatDuration(remainingSeconds(endsAt, now)),
          style: style,
          maxLines: 1,
        ),
  );
}
