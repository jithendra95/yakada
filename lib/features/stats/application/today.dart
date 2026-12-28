import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/epoch_day.dart';
import '../../../data/providers.dart';

/// Today as a local epoch day. Checks again when the app resumes or when the
/// history changes, so an app that stays open overnight moves on.
final todayProvider = NotifierProvider<TodayNotifier, int>(TodayNotifier.new);

class TodayNotifier extends Notifier<int> {
  @override
  int build() {
    ref.watch(historyRevisionProvider);
    final lifecycle = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(lifecycle.dispose);
    return _now();
  }

  int _now() => epochDayOf(ref.read(clockProvider)());

  void _refresh() => state = _now();
}
