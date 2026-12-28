import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/domain.dart';
import '../app_files.dart';
import '../demo/demo_catalog.dart';
import '../demo/figure.dart';
import '../demo/figure_painter.dart';
import '../theme/app_tokens.dart';

/// True if the app draws a demo for this built-in exercise.
bool hasDemo(String exerciseId) => demoCatalog.containsKey(exerciseId);

/// A looping demo of [exercise]. A custom exercise shows the user's photo. An
/// exercise with neither shows [fallback].
///
/// Tap to pause. With reduced motion, each tap shows the next position instead.
class ExerciseDemo extends StatelessWidget {
  const ExerciseDemo(
    this.exercise, {
    super.key,
    this.aspectRatio = 4 / 3,
    this.background,
    this.fallback,
  });

  final Exercise exercise;
  final double aspectRatio;

  /// Null uses the raised surface colour.
  final Color? background;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final color = background ?? context.tokens.raised;
    final demo = demoCatalog[exercise.id];
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ColoredBox(
        color: color,
        child:
            demo == null
                ? _Photo(exercise, fallback: fallback)
                : _DemoPlayer(
                  key: ValueKey(exercise.id),
                  demo: demo,
                  exercise: exercise,
                  background: color,
                ),
      ),
    );
  }
}

/// One still of the demo, for lists. Falls back like [ExerciseDemo].
class ExerciseDemoImage extends StatelessWidget {
  const ExerciseDemoImage(
    this.exercise, {
    super.key,
    this.size = 44,
    this.background,
    this.fallback,
  });

  final Exercise exercise;
  final double size;
  final Color? background;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final color = background ?? context.tokens.raised;
    final demo = demoCatalog[exercise.id];
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: color,
          child:
              demo == null
                  ? _Photo(exercise, fallback: fallback, size: size)
                  : RepaintBoundary(
                    child: CustomPaint(
                      painter: FigurePainter(
                        demo: demo,
                        bounds: _boundsOf(demo),
                        muscle: exercise.primaryMuscle,
                        colors: FigureColors.of(context.tokens, color),
                        skeleton: () => demo.at(demo.still),
                      ),
                    ),
                  ),
        ),
      ),
    );
  }
}

final _bounds = Expando<Rect>();
Rect _boundsOf(Demo demo) => _bounds[demo] ??= demoBounds(demo);

class _Photo extends ConsumerWidget {
  const _Photo(this.exercise, {this.fallback, this.size});

  final Exercise exercise;
  final Widget? fallback;
  final double? size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empty =
        fallback ??
        Center(
          child: Icon(
            Icons.fitness_center,
            size: size == null ? 48 : size! * 0.5,
            color: context.tokens.textMuted,
          ),
        );
    final path = exercise.imagePath;
    if (path == null) return empty;
    final folder = ref.watch(documentsFolderProvider).valueOrNull;
    if (folder == null) return empty;
    return LayoutBuilder(
      builder:
          (context, box) => Image.file(
            resolveAppFile(folder, path),
            fit: BoxFit.cover,
            width: box.maxWidth,
            height: box.maxHeight,
            cacheWidth: math.max(
              1,
              (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round(),
            ),
            semanticLabel:
                size == null ? 'Your photo of ${exercise.name}' : null,
            errorBuilder: (_, _, _) => empty,
          ),
    );
  }
}

class _DemoPlayer extends StatefulWidget {
  const _DemoPlayer({
    super.key,
    required this.demo,
    required this.exercise,
    required this.background,
  });

  final Demo demo;
  final Exercise exercise;
  final Color background;

  @override
  State<_DemoPlayer> createState() => _DemoPlayerState();
}

class _DemoPlayerState extends State<_DemoPlayer>
    with SingleTickerProviderStateMixin {
  late final _steps = widget.demo.steps;
  late final _clock = AnimationController(
    vsync: this,
    duration:
        Duration(milliseconds: widget.demo.stepMs) * math.max(1, _steps.length),
  );
  ScrollPosition? _scroll;
  bool _isPaused = false;
  bool _isOnScreen = true;
  bool _isReduced = false;

  /// The position that shows with reduced motion.
  int _pose = 0;

  int get _poseCount => widget.demo.poses.length;
  bool get _moves => _poseCount > 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isReduced = MediaQuery.disableAnimationsOf(context);
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_checkVisible);
      _scroll = scroll?..addListener(_checkVisible);
    }
    _update();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_checkVisible);
    _clock.dispose();
    super.dispose();
  }

  /// A scroll view can keep children alive outside of its visible part.
  void _checkVisible() {
    final box = context.findRenderObject();
    final view = _scroll?.context.notificationContext?.findRenderObject();
    if (box is! RenderBox || view is! RenderBox) return;
    if (!box.attached || !box.hasSize || !view.hasSize) return;
    final place = box.localToGlobal(Offset.zero, ancestor: view) & box.size;
    final isOnScreen = place.overlaps(Offset.zero & view.size);
    if (isOnScreen == _isOnScreen) return;
    _isOnScreen = isOnScreen;
    _update();
  }

  /// Another route on top stops the clock through [TickerMode].
  void _update() {
    final runs = _moves && !_isPaused && !_isReduced && _isOnScreen;
    if (runs == _clock.isAnimating) return;
    runs ? _clock.repeat() : _clock.stop();
  }

  void _onTap() {
    setState(() {
      if (_isReduced) {
        _pose = (_pose + 1) % _poseCount;
      } else {
        _isPaused = !_isPaused;
      }
    });
    _update();
  }

  Skeleton _now() {
    if (!_moves || _isReduced) return widget.demo.at(_moves ? _pose : 0);
    final at = _clock.value * _steps.length;
    final step = at.floor().clamp(0, _steps.length - 1);
    final (from, to) = _steps[step];
    final t = at - step;
    return widget.demo.between(
      from,
      to,
      widget.demo.isCycle
          ? t
          // Hold each position for a moment.
          : const Interval(0.12, 0.88, curve: Curves.easeInOut).transform(t),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final picture = SizedBox.expand(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: FigurePainter(
            demo: widget.demo,
            bounds: _boundsOf(widget.demo),
            muscle: widget.exercise.primaryMuscle,
            colors: FigureColors.of(t, widget.background),
            skeleton: _now,
            repaint: _clock,
            pose: _isReduced ? _pose : -1,
          ),
        ),
      ),
    );
    final label = 'Demo of ${widget.exercise.name}';
    if (!_moves) {
      return Semantics(
        image: true,
        label: label,
        excludeSemantics: true,
        child: picture,
      );
    }
    return Semantics(
      button: true,
      label: label,
      value:
          _isReduced
              ? 'Position ${_pose + 1} of $_poseCount'
              : _isPaused
              ? 'Paused'
              : 'Playing',
      onTapHint:
          _isReduced
              ? 'show the next position'
              : _isPaused
              ? 'play'
              : 'pause',
      onTap: _onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            picture,
            if (_isReduced)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(Gap.s),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _poseCount; i++)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _pose ? t.accent : t.outline,
                          ),
                        ),
                    ],
                  ),
                ),
              )
            else if (_isPaused)
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.background.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.m),
                    child: Icon(Icons.play_arrow, size: 32, color: t.text),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
