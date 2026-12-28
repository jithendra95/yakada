import 'package:yakada/data/import/hevy_parser.dart';
import 'package:yakada/domain/domain.dart';

const hevyHeader =
    'title,start_time,end_time,description,exercise_title,superset_id,'
    'exercise_notes,set_index,set_type,weight_kg,reps,distance_km,'
    'duration_seconds,rpe';

/// One row in the layout of [hevyHeader].
String hevyRow({
  String title = 'Leg day',
  String start = '28 Mar 2025, 17:29',
  String end = '28 Mar 2025, 18:44',
  String description = '',
  String exercise = 'Squat (Barbell)',
  Object superset = '',
  String notes = '',
  Object index = 0,
  String type = 'normal',
  Object kg = '',
  Object reps = '',
  Object km = '',
  Object seconds = '',
  Object rpe = '',
}) {
  String text(String s) => '"${s.replaceAll('"', '""')}"';
  return [
    text(title),
    text(start),
    text(end),
    text(description),
    text(exercise),
    superset,
    text(notes),
    index,
    text(type),
    kg,
    reps,
    km,
    seconds,
    rpe,
  ].join(',');
}

String hevyCsv(List<String> rows, {String header = hevyHeader}) =>
    [header, ...rows, ''].join('\n');

ImportFile parseRows(List<String> rows) => parseHevyCsv(hevyCsv(rows));
