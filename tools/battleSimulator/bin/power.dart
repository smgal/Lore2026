import 'dart:convert';
import 'dart:io';
import 'package:lore_battle_simulator/power.dart';
import 'package:lore_battle_simulator/evaluation.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'sheet.dart' show read, save;

void main(List<String> args) {
  final sheet = Sheet(read('sheets/v1.json'));
  final base = read('sheets/baseline.json.gz');
  final audit = read('sheets/audit-v1.json.gz');
  check(
    sheet.hash == audit['hash'] &&
        base['hash'] == sheet.hash &&
        audit['baselineHash'] == digest(base['results']),
    '기준 불일치',
  );
  final rows = <Json>[];
  for (final row in sheet.rows.values) {
    final id = row['id'];
    final observation = base['results'][id];
    final a = audit['results'][id];
    final setup = sheet.input(row);
    final candidates = powers(setup);
    check(
      (candidates['grade']['share'] >= .5) == observation['start']['menuAuto'],
      '현행 등급 불일치 $id',
    );
    rows.add({
      'id': id,
      'split': partition(setup),
      'powers': candidates,
      for (final mode in modes)
        mode: classify(observation[mode], {
          ...a[mode] as Json,
          'initial': a['initial'],
        }, sheet.seeds),
    });
  }
  final result = study(rows);
  for (final mode in modes) {
    final summary = result[mode];
    final excluded = (summary['excluded'] as Map<String, int>).values.fold(
      0,
      (s, n) => s + n,
    );
    check(
      summary['n'] + excluded == sheet.seeds.length * sheet.rows.length,
      '표본 불일치',
    );
    print(
      '$mode ${summary["n"]} ${summary["excluded"]} ${summary["over"]["50"]}',
    );
  }
  final report = {
    'version': 'hypotheses-v1',
    'sheet': sheet.hash,
    'baseline': audit['baselineHash'],
    'trialLimit': trialLimit,
    'summary': result,
    'rows': rows,
  };
  save(args.single, report);
  for (final key in (result['test'] as Json).keys) {
    final t = result['test'][key];
    print(
      '$key AUC ${t["safetyAuc"]} / ${t["finishAuc"]} threshold ${t["threshold"]} allowed ${t["allowed"]}/${t["eligible"]} unsafe ${t["falseSafe"]}/${t["dangerous"]} safeWin ${t["allowedSample"]["rate"]}',
    );
  }
  if (args.single.startsWith('out/')) {
    File(
      '${args.single}.summary.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(result));
  }
}
