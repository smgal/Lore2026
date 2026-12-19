import 'dart:io';
import 'dart:isolate';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'sheet.dart' show read, save;

const input = 'sheets/field-v2.json.gz';

Future<void> main(List<String> args) async {
  if (args case ['freeze', final path]) {
    final data = freezeField(
      read('out/field-scenes.json'),
      Sheet(read('sheets/v1.json')),
    );
    save(path, data);
    print('시트 ${digest(data)}');
    return;
  }
  final data = read(input);
  checkField(data);
  final rows = (data['rows'] as List).cast<Json>();
  switch (args) {
    case ['summary', final source, final path]:
      final groups = fieldSummary(data, read(source));
      save(path, groups);
      for (final e in groups.entries.where((e) => e.key.contains('/valid/'))) {
        print('${e.key} ${e.value}');
      }
    case ['run', final path]:
      check(!File(path).existsSync(), '새 경로를 지정하세요');
      final pieces = await Future.wait([
        for (var worker = 0; worker < 4; worker++)
          Isolate.run(() {
            return {
              for (var i = worker; i < rows.length; i += 4)
                rows[i]['id'] as String: evaluateField(data, rows[i]),
            };
          }),
      ]);
      final results = {
        for (var i = 0; i < rows.length; i++)
          rows[i]['id'] as String: pieces[i % 4][rows[i]['id']]!,
      };
      check(results.length == rows.length, '행 중복');
      save(path, {'sheet': digest(data), 'results': results});
      print('${results.length}행 · ${digest(results)}');
    case ['replay', final id, final variant, final seed, final path]:
      final row = rows.singleWhere((r) => r['id'] == id);
      final scene = data['scenes'][row['scene']] as Json;
      final profile = Profile.values.byName(variant);
      check(profiles(scene, row).contains(profile), '해당 장면에 없는 조건');
      final trial = FieldTrial(row, fieldSetup(scene, row, profile));
      final index = int.parse(seed) - (row['seed'] as int);
      save(path, {
        'row': row,
        'profile': variant,
        'current': trial.current,
        'candidate': trial.candidate,
        'initial': trial.initial,
        'ratio': trial.power.ratio,
        'retreatSeed': row['retreatSeed'] + index,
        ...trial.run(index, trace: true),
      });
    default:
      throw ArgumentError(
        'freeze OUTPUT | run OUTPUT | summary REPORT OUTPUT | replay ROW PROFILE SEED OUTPUT',
      );
  }
}
