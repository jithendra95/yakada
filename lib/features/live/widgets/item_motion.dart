import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../shared/shared.dart';

/// An item of the list, or the closing gap of a removed one.
typedef MotionEntry = ({String id, ItemGap? gap});

/// Finds the items that enter or leave a list between two builds.
///
/// The first list never moves, so a restored workout opens at rest. The owner
/// calls [update] in its build method and gives each item its [keyOf].
class ItemMotion {
  List<String>? _ids;
  List<MotionEntry> _entries = const [];
  final _keys = <String, GlobalKey>{};
  final _entering = <String>{};

  GlobalKey keyOf(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  /// The context of a built item.
  BuildContext? contextOf(String id) => _keys[id]?.currentContext;

  bool isEntering(String id) => _entering.contains(id);

  int? indexOfKey(Key key) {
    final index = _entries.indexWhere(
      (e) => switch (e.gap) {
        null => _keys[e.id] == key,
        final gap => key == ObjectKey(gap),
      },
    );
    return index < 0 ? null : index;
  }

  List<MotionEntry> update(List<String> ids, {required bool isEnabled}) {
    final old = _ids;
    if (listEquals(old, ids)) return _entries;
    _ids = List.of(ids);
    final next = <MotionEntry>[for (final id in ids) (id: id, gap: null)];
    // A list without a common item is another list, not an edit.
    final isEdit =
        old != null && (old.isEmpty || ids.isEmpty || old.any(ids.contains));
    if (isEnabled && isEdit) {
      _entering.addAll(ids.where((id) => !old.contains(id)));
      // An item that the list builds later must not animate.
      WidgetsBinding.instance.addPostFrameCallback((_) => _entering.clear());
      _addGaps(next, ids);
    }
    _keys.removeWhere((id, _) => !ids.contains(id));
    return _entries = next;
  }

  /// Puts each gap below the item that was above it.
  void _addGaps(List<MotionEntry> next, List<String> ids) {
    var at = 0;
    for (final entry in _entries) {
      if (ids.contains(entry.id)) {
        if (entry.gap == null) {
          at = next.indexWhere((e) => e.id == entry.id && e.gap == null) + 1;
        }
        continue;
      }
      final gap = entry.gap ?? _gapOf(entry.id);
      if (gap != null && !gap.isClosed) {
        next.insert(at++, (id: entry.id, gap: gap));
      }
    }
  }

  /// Uses the last height. It is almost zero after a swipe, which closes the
  /// row itself.
  ItemGap? _gapOf(String id) {
    final box = contextOf(id)?.findRenderObject();
    return box is RenderBox && box.hasSize ? ItemGap(box.size.height) : null;
  }
}
