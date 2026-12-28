import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';

/// Null for an unknown ID. Reloads when any routine changes.
final routineDetailProvider = FutureProvider.autoDispose
    .family<RoutineDetail?, String>((ref, id) {
      ref.watch(routinesProvider);
      return ref.watch(routineRepositoryProvider).getDetail(id);
    });

final routineVolumeProvider = FutureProvider.autoDispose
    .family<List<ChartPoint>, String>((ref, id) {
      ref.watch(historyRevisionProvider);
      return ref.watch(exerciseInsightsRepositoryProvider).routineVolume(id);
    });

/// New IDs on every load, so the list reloads after a template is saved.
final starterTemplatesProvider =
    FutureProvider.autoDispose<List<RoutineDetail>>(
      (ref) => ref.watch(routineRepositoryProvider).starterTemplates(),
    );
