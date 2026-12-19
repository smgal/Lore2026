import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/risk_v3.dart';
import 'package:lore_battle_simulator/settlement_v4.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'sheet.dart' show read, save;

String planHash([RiskStudy study = RiskStudy.v3]) {
  final path = switch (study) {
    RiskStudy.v3 => 'RISK_V3_PLAN.md',
    RiskStudy.v4 => 'SETTLEMENT_V4_PLAN.md',
    RiskStudy.v5 => 'OPENING_V5_PLAN.md',
  };
  final text = File(path).readAsStringSync().replaceAll('\r\n', '\n');
  return sha256.convert(utf8.encode(text)).toString();
}

Future<void> main(List<String> args) async {
  var study = RiskStudy.v3;
  if (args.isNotEmpty && RiskStudy.values.asNameMap().containsKey(args.first)) {
    study = RiskStudy.values.byName(args.first);
    args = args.skip(1).toList();
  }
  if (args case ['freeze', final path]) {
    final v3 = study == RiskStudy.v3 ? null : read('sheets/risk-v3.json.gz');
    if (v3 != null) checkRisk(v3, planHash());
    final data = freezeRisk(
      read('sheets/field-v2.json.gz'),
      v3 == null
          ? read('out/risk-scenes.json')
          : {for (final id in v3['extra']) id as String: v3['scenes'][id]},
      planHash(study),
      study: study,
    );
    if (v3 != null) {
      check(digest(data['scenes']) == digest(v3['scenes']), 'v3 장면 불일치');
    }
    save(path, data);
    print('시트 ${digest(data)}');
    return;
  }
  final data = read('sheets/risk-${study.name}.json.gz');
  checkRisk(data, planHash(study), study: study);
  final rows = (data['rows'] as List).cast<Json>();
  switch (args) {
    case ['audit', final path] when study == RiskStudy.v3:
      final audit = auditQuickWins(
        data,
        read('sheets/risk-results-v3.json.gz'),
      );
      save(path, audit);
      print(audit['counts']);
    case ['run', final path]:
      check(!File(path).existsSync(), '새 출력 경로를 지정하세요');
      final watch = Stopwatch()..start();
      final parts = await Future.wait([
        for (var j = 0; j < 4; j++)
          Isolate.run(() {
            return {
              for (var i = j; i < rows.length; i += 4)
                rows[i]['id'] as String: evaluateRisk(data, rows[i]),
            };
          }),
      ]);
      final results = {
        for (var i = 0; i < rows.length; i++)
          rows[i]['id'] as String: parts[i % 4][rows[i]['id']]!,
      };
      check(results.length == rows.length, '중복 행');
      save(path, {'sheet': digest(data), 'results': results});
      print(
        '${results.length}행 · ${digest(results)} · ${watch.elapsed.inSeconds}초',
      );
    case ['summary', final source, final path]:
      save(path, riskSummary(data, read(source)));
    case ['replay', final id, final profile, final seed, final path]:
      final row = rows.singleWhere((row) => row['id'] == id);
      final setup = riskSetup(
        data['scenes'][row['scene']],
        row,
        Health.values.byName(profile),
      );
      final trial = FieldTrial(row, setup);
      final index = int.parse(seed) - (row['seed'] as int);
      save(path, {
        'row': row,
        'profile': profile,
        'retreatSeed': row['retreatSeed'] + index,
        'current': trial.current,
        'candidate': trial.candidate,
        'initial': trial.initial,
        'ratio': trial.power.ratio,
        ...decisions(trial, study: study),
        ...trial.run(index, trace: true),
      });
    default:
      throw ArgumentError(
        'audit OUTPUT | [v3|v4|v5] (freeze OUTPUT | run OUTPUT | summary INPUT OUTPUT | replay ROW HEALTH SEED OUTPUT)',
      );
  }
}
