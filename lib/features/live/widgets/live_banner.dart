import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/shared.dart';
import '../application/live_events.dart';

/// Slides in for a new record or a finished rest, then leaves by itself.
class LiveBanner extends ConsumerStatefulWidget {
  const LiveBanner({super.key});

  @override
  ConsumerState<LiveBanner> createState() => _LiveBannerState();
}

class _LiveBannerState extends ConsumerState<LiveBanner> {
  static const _shown = Duration(milliseconds: 3200);

  LiveEvent? _event;
  bool _visible = false;
  Timer? _timer;

  void _show(LiveEvent event) {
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
      if (next != null) _show(next);
    });
    final event = _event;
    if (event == null) return const SizedBox.shrink();
    final tokens = context.tokens;
    final format = ref.watch(formattersProvider);
    final (icon, fill, title, subtitle) = switch (event) {
      RecordEvent(:final exerciseName, :final hits) => (
        Icons.military_tech,
        tokens.accent,
        hits.length == 1 ? 'New record' : '${hits.length} new records',
        '$exerciseName: '
            '${hits.map((h) => '${h.kind.label} ${format.record(h.kind, h.value)}').join(', ')}',
      ),
      RestOverEvent(:final exerciseName) => (
        Icons.timer_outlined,
        tokens.hero,
        'Rest is over',
        'Next: $exerciseName',
      ),
    };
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
                color: fill,
                elevation: 3,
                borderRadius: BorderRadius.circular(Radii.m),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.m),
                  onTap: _hide,
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.m),
                    child: Row(
                      children: [
                        Icon(icon, color: tokens.onAccent, size: 24),
                        const SizedBox(width: Gap.m),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: context.textStyles.titleSmall?.copyWith(
                                  color: tokens.onAccent,
                                ),
                              ),
                              Text(
                                subtitle,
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
