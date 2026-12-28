import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/shared.dart';
import '../application/live_events.dart';

/// Slides in for a finished rest, then leaves by itself.
class LiveBanner extends ConsumerStatefulWidget {
  const LiveBanner({super.key});

  @override
  ConsumerState<LiveBanner> createState() => _LiveBannerState();
}

class _LiveBannerState extends ConsumerState<LiveBanner> {
  static const _shown = Duration(milliseconds: 3200);

  RestOverEvent? _event;
  bool _visible = false;
  Timer? _timer;

  void _show(RestOverEvent event) {
    _timer?.cancel();
    _timer = Timer(_shown, _hide);
    setState(() {
      _event = event;
      _visible = true;
    });
  }

  void _hide() {
    _timer?.cancel();
    if (mounted) setState(() => _visible = false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveEventProvider, (_, next) {
      if (next is RestOverEvent) _show(next);
    });
    final event = _event;
    if (event == null) return const SizedBox.shrink();
    final tokens = context.tokens;
    return IgnorePointer(
      ignoring: !_visible,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, -1.4),
        duration: context.motion(280),
        curve: _visible ? Curves.easeOutBack : Curves.easeIn,
        child: AnimatedOpacity(
          opacity: _visible ? 1 : 0,
          duration: context.motion(200),
          child: Semantics(
            liveRegion: _visible,
            child: Padding(
              padding: const EdgeInsets.all(Gap.s),
              child: Material(
                color: tokens.hero,
                elevation: 3,
                borderRadius: BorderRadius.circular(Radii.m),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.m),
                  onTap: _hide,
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.m),
                    child: Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          color: tokens.onAccent,
                          size: 24,
                        ),
                        const SizedBox(width: Gap.m),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Rest is over',
                                style: context.textStyles.titleSmall?.copyWith(
                                  color: tokens.onAccent,
                                ),
                              ),
                              Text(
                                'Next: ${event.exerciseName}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.textStyles.bodySmall?.copyWith(
                                  color: tokens.onAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
