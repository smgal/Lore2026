import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'sheet.dart' show run, read, save;

Json inspect(Sheet sheet, Json row) {
  final setup = sheet.input(row);
  final opening = Battle(
    setup,
  ).enemies.where((e) => e.physicalResistance >= 100).map((e) => e.key).toSet();
  final result = <String, dynamic>{'initial': opening.toList()};
  for (final mode in modes) {
    final sim = Simulator(setup, sheet.policy(mode));
    final rounds = <int>[];
    final summons = <String, List<String>>{};
    final signatures = <String>[];
    for (final seed in sheet.seeds) {
      final exposed = <String>{};
      final r = sim.run(
        seed,
        measure: true,
        onReinforcement: (e) {
          if (e.physicalResistance >= 100) exposed.add(e.key);
        },
      );
      if (exposed.isNotEmpty) summons['$seed'] = exposed.toList();
      rounds.add(r['rounds']);
      signatures.add(digest(r).substring(0, 16));
    }
    result[mode] = {
      'rounds': rounds,
      'summons': summons,
      'signatures': signatures,
    };
  }
  return result;
}

Future<void> main(List<String> args) async {
  final sheet = Sheet(read('sheets/v1.json'));
  final base = read('sheets/baseline.json.gz');
  check(sheet.hash == base['hash'], '시트 불일치');
  final report = await run(sheet, inspect: inspect);
  for (final id in sheet.rows.keys) {
    for (final mode in modes) {
      final r = report['results'][id][mode];
      check(
        digest(r.remove('signatures')) ==
            digest(base['results'][id][mode]['signatures']),
        '기준 전투 불일치 $id $mode',
      );
    }
  }
  report['baselineHash'] = digest(base['results']);
  save(args.single, report);
}
