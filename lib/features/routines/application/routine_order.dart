import '../../../domain/domain.dart';

/// One row of the routine list. The header of a folder comes before its
/// routines, and the header of loose routines has no folder.
sealed class RoutineRow {
  const RoutineRow(this.folderId);

  final String? folderId;
}

class FolderHeaderRow extends RoutineRow {
  const FolderHeaderRow(this.folder, this.count) : super(null);

  /// Null for routines outside any folder.
  final RoutineFolder? folder;
  final int count;

  @override
  String? get folderId => folder?.id;
}

class RoutineItemRow extends RoutineRow {
  const RoutineItemRow(this.summary, String? folderId) : super(folderId);

  final RoutineSummary summary;
}

/// Marks an open folder without routines.
class EmptyFolderRow extends RoutineRow {
  const EmptyFolderRow(super.folderId);
}

/// Flattens folders and routines into one list, folders first.
List<RoutineRow> buildRoutineRows(
  List<RoutineFolder> folders,
  List<RoutineSummary> routines,
) {
  final known = {for (final f in folders) f.id};
  List<RoutineSummary> inFolder(String? id) => [
    for (final r in routines)
      if (id == null
          ? !known.contains(r.routine.folderId)
          : r.routine.folderId == id)
        r,
  ];
  final loose = inFolder(null);
  return [
    for (final folder in folders) ...[
      FolderHeaderRow(folder, inFolder(folder.id).length),
      if (folder.isExpanded)
        if (inFolder(folder.id) case final items when items.isNotEmpty)
          for (final r in items) RoutineItemRow(r, folder.id)
        else
          EmptyFolderRow(folder.id),
    ],
    if (folders.isNotEmpty) FolderHeaderRow(null, loose.length),
    for (final r in loose) RoutineItemRow(r, null),
  ];
}

typedef RoutineDrop = ({String? folderId, int position});

/// Translates a drag in the flat list into a folder and a position.
///
/// [newIndex] counts without the dragged row. The header above the drop point
/// decides the folder. Returns null if nothing changes.
RoutineDrop? resolveDrop(List<RoutineRow> rows, int oldIndex, int newIndex) {
  final dragged = rows[oldIndex];
  if (dragged is! RoutineItemRow) return null;
  final rest = [...rows]..removeAt(oldIndex);
  String? folderId;
  var position = 0;
  final hasHeaders = rows.any((r) => r is FolderHeaderRow);
  // A drop above the first header counts as the top of the first folder.
  final end = hasHeaders && newIndex == 0 ? 1 : newIndex;
  for (final row in rest.take(end)) {
    switch (row) {
      case FolderHeaderRow(:final folder, :final count):
        folderId = folder?.id;
        // Routines of a closed folder are hidden, so append after them.
        position = folder != null && !folder.isExpanded ? count : 0;
      case RoutineItemRow():
        position++;
      case EmptyFolderRow():
        break;
    }
  }
  final oldPosition =
      rows
          .take(oldIndex)
          .where((r) => r is RoutineItemRow && r.folderId == dragged.folderId)
          .length;
  if (folderId == dragged.folderId && position == oldPosition) return null;
  return (folderId: folderId, position: position);
}

/// [routines] as they look after [drop]. The list shows it until the database
/// answers.
List<RoutineSummary> applyDrop(
  List<RoutineSummary> routines,
  String id,
  RoutineDrop drop,
) {
  final moved = routines.firstWhere((r) => r.routine.id == id);
  final next = [...routines]..remove(moved);
  final siblings = [
    for (final r in next)
      if (r.routine.folderId == drop.folderId) r,
  ];
  final item = RoutineSummary(
    routine: moved.routine.copyWith(folderId: () => drop.folderId),
    exerciseNames: moved.exerciseNames,
    lastPerformed: moved.lastPerformed,
  );
  final after = siblings.elementAtOrNull(drop.position);
  return after == null
      ? [...next, item]
      : (next..insert(next.indexOf(after), item));
}
