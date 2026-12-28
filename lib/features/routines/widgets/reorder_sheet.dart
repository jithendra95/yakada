import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../shared/shared.dart';

/// Lets the user drag [items] into a new order. Returns null if the sheet
/// closes without "Done".
Future<List<T>?> showReorderSheet<T>(
  BuildContext context, {
  required String title,
  required List<T> items,
  required String Function(T) labelOf,
  Widget Function(T)? leadingOf,
}) => showModalBottomSheet<List<T>>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder:
      (_) => _ReorderSheet<T>(
        title: title,
        items: items,
        labelOf: labelOf,
        leadingOf: leadingOf,
      ),
);

class _ReorderSheet<T> extends StatefulWidget {
  const _ReorderSheet({
    required this.title,
    required this.items,
    required this.labelOf,
    required this.leadingOf,
  });

  final String title;
  final List<T> items;
  final String Function(T) labelOf;
  final Widget Function(T)? leadingOf;

  @override
  State<_ReorderSheet<T>> createState() => _ReorderSheetState<T>();
}

class _ReorderSheetState<T> extends State<_ReorderSheet<T>> {
  // Pairs each item with its first index, which gives a stable key.
  late final _items = widget.items.indexed.toList();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            widget.title,
            onDone:
                () => Navigator.pop(context, [for (final (_, e) in _items) e]),
          ),
          Flexible(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              itemCount: _items.length,
              onReorderStart: (_) => Haptics.selection(),
              onReorder:
                  (from, to) => setState(() {
                    final item = _items.removeAt(from);
                    _items.insert(to > from ? to - 1 : to, item);
                  }),
              itemBuilder: (context, i) {
                final (key, item) = _items[i];
                return ReorderableDragStartListener(
                  key: ValueKey(key),
                  index: i,
                  child: ListTile(
                    leading: widget.leadingOf?.call(item),
                    title: Text(
                      widget.labelOf(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      Icons.drag_handle,
                      color: context.tokens.textMuted,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: Gap.s),
        ],
      ),
    ),
  );
}
