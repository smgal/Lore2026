import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:lore_battle_simulator/outcome_v6.dart';
import 'package:lore_battle_simulator/risk_v3.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'risk.dart' show planHash;
import 'sheet.dart' show read, save;

String outcomePlanHash() => sha256
    .convert(
      utf8.encode(
        File('OUTCOME_V6_PLAN.md').readAsStringSync().replaceAll('\r\n', '\n'),
      ),
    )
    .toString();

Future<void> main(List<String> args) async {
  final data = read('sheets/risk-v5.json.gz');
  checkRisk(data, planHash(RiskStudy.v5), study: RiskStudy.v5);
  final rows = (data['rows'] as List).cast<Json>();
  switch (args) {
    case ['run', final path]:
      check(!File(path).existsSync(), '새 출력 경로를 지정하세요');
      final parts = await Future.wait([
        for (var j = 0; j < 4; j++)
          Isolate.run(
            () => {
              for (var i = j; i < rows.length; i += 4)
                rows[i]['id'] as String: evaluateOutcome(data, rows[i]),
            },
          ),
      ]);
      final results = {
        for (var i = 0; i < rows.length; i++)
          rows[i]['id'] as String: parts[i % 4][rows[i]['id']]!,
      };
      check(results.length == rows.length, '중복 행');
      save(path, {
        'version': 6,
        'plan': outcomePlanHash(),
        'sheet': digest(data),
        'policy': outcomePolicy.toJson(),
        'results': results,
      });
      print('${results.length}행 · ${digest(results)}');
    case ['summary', final source, final path]:
      save(
        path,
        outcomeSummary(
          data,
          read('sheets/risk-results-v5.json.gz'),
          read(source),
          outcomePlanHash(),
        ),
      );
    case ['replay', final id, final profile, final seed, final path]:
      final row = rows.singleWhere((r) => r['id'] == id);
      final setup = riskSetup(
        data['scenes'][row['scene']],
        row,
        Health.values.byName(profile),
      );
      final index = int.parse(seed) - (row['seed'] as int);
      save(path, {
        'row': row,
        'profile': profile,
        'retreatSeed': row['retreatSeed'] + index,
        ...OutcomeTrial(row, setup).run(index, trace: true),
      });
    default:
      throw ArgumentError(
        'run OUTPUT | summary INPUT OUTPUT | replay ROW HEALTH SEED OUTPUT',
      );
  }
}
