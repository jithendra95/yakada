import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/routes.dart';
import '../../../core/epoch_day.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../history/widgets/workout_card.dart';
import '../../stats/widgets/held_async.dart';

/// Workouts of the month that starts at the given date, newest first.
final _monthWorkoutsProvider = FutureProvider.autoDispose
    .family<List<WorkoutSummary>, DateTime>((ref, month) async {
      ref.watch(historyRevisionProvider);
      const limit = 100;
      final repository = ref.watch(workoutRepositoryProvider);
      final result = <WorkoutSummary>[];
      // An empty ID sorts before all IDs, so this cursor excludes the first
      // instant of the next month.
      var before = (startedAt: DateTime(month.year, month.month + 1), id: '');
      while (true) {
        final page = await repository.page(before: before, limit: limit);
        for (final summary in page) {
          if (summary.workout.startedAt.isBefore(month)) return result;
          result.add(summary);
        }
        if (page.length < limit) return result;
        final last = page.last.workout;
        before = (startedAt: last.startedAt, id: last.id);
      }
    });

/// Letters of the weekdays, starting at [firstWeekday] (1 is Monday).
List<String> weekdayLetters(int firstWeekday) => [
  for (var i = 0; i < 7; i++)
    // 5 January 1970 was a Monday, epoch day 4.
    DateFormat('EEEEE').format(dateFromEpochDay(4 + firstWeekday - 1 + i)),
];

/// Swipeable months. The workouts of the shown month follow below the grid.
class MonthView extends ConsumerStatefulWidget {
  const MonthView({
    super.key,
    required this.trained,
    required this.first,
    required this.today,
    required this.month,
    required this.firstWeekday,
    required this.onMonth,
    required this.onTitleTap,
  });

  final Set<int> trained;

  /// Date of the oldest workout.
  final DateTime first;
  final DateTime today;
  final DateTime month;
  final int firstWeekday;
  final ValueChanged<DateTime> onMonth;
  final VoidCallback onTitleTap;

  @override
  ConsumerState<MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends ConsumerState<MonthView> {
  static const _rowHeight = 44.0;

  /// Page 0 is the current month and pages count backwards, so the page of a
  /// month stays valid when older workouts appear.
  late final _controller = PageController(initialPage: _pageOf(widget.month));

  int _pageOf(DateTime month) =>
      ((widget.today.year - month.year) * 12 + widget.today.month - month.month)
          .clamp(0, 1 << 20);

  DateTime _monthOf(int page) =>
      DateTime(widget.today.year, widget.today.month - page);

  @override
  void didUpdateWidget(MonthView old) {
    super.didUpdateWidget(old);
    final page = _pageOf(widget.month);
    if (_controller.hasClients && _controller.page?.round() != page) {
      // "Today" and the arrows change the month from outside the page view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) _controller.jumpToPage(page);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _step(int by) => _controller.animateToPage(
    _pageOf(widget.month) + by,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  Future<void> _openDay(int day) async {
    final workouts = await ref.read(workoutRepositoryProvider).onDay(day);
    if (!mounted || workouts.isEmpty) return;
    var id = workouts.first.workout.id;
    if (workouts.length > 1) {
      final format = ref.read(formattersProvider);
      final chosen = await showActionSheet<String>(
        context,
        title: format.dateShort(dateFromEpochDay(day)),
        actions: [
          for (final WorkoutSummary(:workout) in workouts)
            SheetAction(
              value: workout.id,
              label: workout.title,
              subtitle:
                  '${format.time(workout.startedAt)} · '
                  '${format.durationLong(workout.durationS)}',
              icon: Icons.fitness_center,
            ),
        ],
      );
      if (chosen == null || !mounted) return;
      id = chosen;
    }
    unawaited(context.push(Routes.workoutDetail(id)));
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.textStyles.labelSmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final pages = _pageOf(widget.first) + 1;
    final page = _pageOf(widget.month);
    final provider = _monthWorkoutsProvider(widget.month);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Panel(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.s,
              vertical: Gap.xs,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: page + 1 < pages ? () => _step(1) : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: widget.onTitleTap,
                        style: TextButton.styleFrom(
                          foregroundColor: context.tokens.text,
                        ),
                        child: Text(
                          DateFormat('MMMM y').format(widget.month),
                          style: context.textStyles.titleMedium,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: page > 0 ? () => _step(-1) : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final letter in weekdayLetters(widget.firstWeekday))
                        Expanded(
                          child: Text(
                            letter,
                            textAlign: TextAlign.center,
                            style: muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.xs),
                SizedBox(
                  height: _rowHeight * 6,
                  child: PageView.builder(
                    controller: _controller,
                    // Older months lie to the left.
                    reverse: true,
                    itemCount: pages > page ? pages : page + 1,
                    onPageChanged: (p) {
                      Haptics.selection();
                      widget.onMonth(_monthOf(p));
                    },
                    itemBuilder:
                        (context, p) => _MonthGrid(
                          month: _monthOf(p),
                          trained: widget.trained,
                          today: epochDayOf(widget.today),
                          firstWeekday: widget.firstWeekday,
                          rowHeight: _rowHeight,
                          onDay: _openDay,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: Gap.xl),
          sliver: SliverToBoxAdapter(
            child: HeldAsync(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              builder:
                  (workouts) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListLabel(switch (workouts.length) {
                        0 => 'No workouts this month',
                        1 => '1 workout',
                        final n => '$n workouts',
                      }),
                      for (final summary in workouts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Gap.s),
                          child: WorkoutCard(summary),
                        ),
                    ],
                  ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.trained,
    required this.today,
    required this.firstWeekday,
    required this.rowHeight,
    required this.onDay,
  });

  final DateTime month;
  final Set<int> trained;
  final int today;
  final int firstWeekday;
  final double rowHeight;
  final ValueChanged<int> onDay;

  @override
  Widget build(BuildContext context) {
    final first = epochDayOf(month);
    final last = epochDayOf(DateTime(month.year, month.month + 1)) - 1;
    final start = weekStart(first, firstWeekday: firstWeekday);
    return Column(
      children: [
        for (var week = start; week <= last; week += 7)
          SizedBox(
            height: rowHeight,
            child: Row(
              children: [
                for (var day = week; day < week + 7; day++)
                  Expanded(
                    child:
                        day < first || day > last
                            ? const SizedBox.shrink()
                            : _DayCell(
                              day: day,
                              isTrained: trained.contains(day),
                              isToday: day == today,
                              isFuture: day > today,
                              onTap: () => onDay(day),
                            ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isTrained,
    required this.isToday,
    required this.isFuture,
    required this.onTap,
  });

  final int day;
  final bool isTrained;
  final bool isToday;
  final bool isFuture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final date = dateFromEpochDay(day);
    return Semantics(
      button: isTrained,
      label:
          '${DateFormat('d MMMM').format(date)}'
          '${isTrained ? ', trained' : ''}${isToday ? ', today' : ''}',
      excludeSemantics: true,
      onTap: isTrained ? onTap : null,
      child: InkResponse(
        key: ValueKey('day_$day'),
        onTap: isTrained ? onTap : null,
        radius: 24,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isTrained ? tokens.accent : null,
              border: isToday ? Border.all(color: tokens.text, width: 2) : null,
            ),
            child: Text(
              '${date.day}',
              style: context.textStyles.bodyMedium?.copyWith(
                color:
                    isTrained
                        ? tokens.onAccent
                        : isFuture
                        ? tokens.textMuted.withValues(alpha: 0.6)
                        : tokens.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
