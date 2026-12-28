import 'package:flutter/widgets.dart';

import '../../../domain/domain.dart';

typedef InputKey = ({String setId, SetField field});

/// Knows the focus node of every visible input, and which one has the focus.
class LiveInputs extends ChangeNotifier {
  final _nodes = <InputKey, FocusNode>{};
  InputKey? _focused;
  InputKey? _pending;

  InputKey? get focused => _focused;
  FocusNode? get focusedNode => _nodes[_focused];

  void register(InputKey key, FocusNode node) {
    _nodes[key] = node;
    if (_pending == key) {
      _pending = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_nodes[key] == node) node.requestFocus();
      });
    }
  }

  void unregister(InputKey key, FocusNode node) {
    if (_nodes[key] == node) _nodes.remove(key);
    if (_focused == key) {
      _focused = null;
      // Widgets unregister while the tree is locked.
      WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
    }
  }

  void onFocusChange(InputKey key, bool hasFocus) {
    if (hasFocus) {
      _focused = key;
    } else if (_focused == key) {
      _focused = null;
    } else {
      return;
    }
    _notify();
  }

  /// Focuses the input, or waits until the list builds it.
  void focus(InputKey key) {
    final node = _nodes[key];
    if (node == null) {
      _pending = key;
    } else {
      _pending = null;
      node.requestFocus();
    }
  }

  bool isBuilt(InputKey key) => _nodes.containsKey(key);

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Gives the cards access to the focus registry and the scroll position.
class LiveScope extends InheritedWidget {
  const LiveScope({
    super.key,
    required this.inputs,
    required this.focusNext,
    required this.scrollToExercise,
    required super.child,
  });

  final LiveInputs inputs;

  /// Moves from an input to the next one, or closes the keyboard at the end.
  final void Function(InputKey from) focusNext;
  final Future<void> Function(String exerciseId) scrollToExercise;

  static LiveScope of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LiveScope>()!;

  @override
  bool updateShouldNotify(LiveScope oldWidget) => false;
}
