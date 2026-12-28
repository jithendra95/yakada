import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../history/application/history_pager.dart';
import '../../history/widgets/workout_card.dart';
import '../widgets/first_run.dart';
import '../widgets/week_summary.dart';

/// This week at the top, then every completed workout, newest first.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyPagerProvider);
    final page = history.valueOrNull;
    return Scaffold(
      appBar: TabAppBar(
        context,
        'Home',
        actions: [
          IconButton(
            tooltip: 'Statistics',
            onPressed: () => context.push(Routes.stats),
            icon: const Icon(Icons.insights),
          ),
          IconButton(
            tooltip: 'Calendar',
            onPressed: () => context.push(Routes.calendar),
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
      body: switch (page) {
        null when history.hasError => SafeArea(
          child: ErrorRetry(
            onRetry: () => ref.invalidate(historyPagerProvider),
          ),
        ),
        null => const SizedBox.shrink(),
        HistoryPage(items: []) => const FirstRun(),
        _ => _History(page),
      },
    );
  }
}

class _History extends ConsumerWidget {
  const _History(this.page);

  /// Starts the next request this many items before the end.
  static const _lookAhead = 12;

  final HistoryPage page;

  static bool _startsMonth(List<WorkoutSummary> items, int i) {
    if (i == 0) return true;
    final a = items[i - 1].workout.startedAt;
    final b = items[i].workout.startedAt;
    return a.month != b.month || a.year != b.year;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = page.items;
    final format = ref.watch(formattersProvider);
    void loadMore() => ref.read(historyPagerProvider.notifier).loadMore();

    return CustomScrollView(
      key: const PageStorageKey('history'),
      slivers: [
        const SliverToBoxAdapter(child: WeekSummary()),
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, i) {
            if (page.hasMore &&
                !page.failed &&
                i >= items.length - _lookAhead) {
              // A provider must not change during a build.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) loadMore();
              });
            }
            final summary = items[i];
            return Column(
              key: ValueKey(summary.workout.id),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_startsMonth(items, i))
                  ListLabel(format.month(summary.workout.startedAt)),
                WorkoutCard(summary),
                const SizedBox(height: Gap.s),
              ],
            );
          },
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              Gap.l,
              Gap.l,
              Gap.l,
              Gap.l + MediaQuery.paddingOf(context).bottom,
            ),
            // Local pages load within a frame or two, so there is no spinner.
            child:
                page.failed
                    ? OutlinedButton(
                      onPressed: loadMore,
                      child: const Text('Could not load more. Try again'),
                    )
                    : null,
          ),
        ),
      ],
    );
  }
}
