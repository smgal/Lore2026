import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/outcome_v6.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'sheet.dart' show read, save;

const edges = [0.0, .25, .5, .65, .8, .9, 1.0, 1.1, 1.25, 1.5, 2.0, 3.0];
const samples = 8;

Json freeze(Json source) {
  final rng = Random(20261223);
  final rows = <Json>[];
  final counts = <String, int>{};
  final seen = <String>{};
  for (final entry in (source['scenes'] as Json).entries) {
    final scene = entry.value as Json;
    final base = scene['setup'] as Json;
    final party = (base['party'] as List).cast<Json>();
    final regular = party.where((c) => c['slot'] != assistantSeat).length;
    final pool = [
      for (final id in scene['pool']) enemyByLegacyId(base['episode'], id)!.key,
    ];
    for (var draw = 0; draw < 1000; draw++) {
      final keys = List.generate(
        rng.nextInt(scene['maxEnemies']) + 1,
        (_) => pool[rng.nextInt(pool.length)],
      );
      for (final size in [regular, if (regular == 5) 3]) {
        final members = party
            .where(
              (c) =>
                  size == regular ||
                  [0, 2, 3, assistantSeat].contains(c['slot']),
            )
            .toList();
        final slots = members.where((c) => c['slot'] != assistantSeat).toList();
        for (final profile in [
          'base',
          'all60',
          'all30',
          if (size > 1) 'one60',
        ]) {
          final injured = slots[draw % slots.length]['slot'];
          final setup = BattleSetup.fromJson({
            ...base,
            'enemyKeys': keys,
            'party': [
              for (final c in members)
                if (c['slot'] != assistantSeat &&
                    profile != 'base' &&
                    (profile != 'one60' || c['slot'] == injured))
                  {
                    ...c,
                    'hp':
                        (c['maxHp'] * (profile == 'all30' ? 30 : 60) + 99) ~/
                        100,
                  }
                else
                  c,
            ],
          });
          final trial = FieldTrial({}, setup);
          final ratio = trial.power.ratio;
          final band = ratio == null
              ? 'undefined'
              : edges.lastWhere((edge) => ratio >= edge).toString();
          final group =
              '${entry.key}/$size/$profile/$band/${trial.initial.isNotEmpty}';
          if ((counts[group] ?? 0) >= 5) continue;
          if (!seen.add(digest([entry.key, setup.toJson()]))) continue;
          counts[group] = (counts[group] ?? 0) + 1;
          rows.add({
            'id': rows.length + 1,
            'scene': entry.key,
            'extra': source['extra'].contains(entry.key),
            'size': size,
            'reduced': size != regular,
            'profile': profile,
            'ratio': ratio,
            'band': band,
            'initial': trial.initial,
            'opening': trial.sim.opening.name,
            'setup': setup.toJson(),
            'seed': 700000001 + rows.length * samples,
            'retreatSeed': 800000001 + rows.length * samples,
          });
        }
      }
    }
  }
  return {
    'source': digest(source),
    'samples': samples,
    'edges': edges,
    'rows': rows,
  };
}

Json evaluate(Json row) {
  final setup = BattleSetup.fromJson(row['setup']);
  final results = <String, dynamic>{};
  for (final opening in ['current', 'enemy', 'normal', 'party']) {
    final simulator = Simulator(
      setup,
      Policy({...outcomePolicy.toJson(), 'opening': opening}),
    );
    results[opening] = [
      for (var i = 0; i < samples; i++) run(simulator, row, i),
    ];
  }
  return results;
}

Json run(Simulator simulator, Json row, int index) {
  var summoned = false;
  final result = simulator.run(
    row['seed'] + index,
    retreatSeed: row['retreatSeed'] + index,
    measure: true,
    trackHalfHp: true,
    onReinforcement: (enemy) {
      if (enemy.physicalResistance >= 100) summoned = true;
    },
  );
  check(
    const {
      'win',
      'lose',
      'retreated',
      'evade',
      'roundLimit',
      'stepLimit',
    }.contains(result['status']),
    '전투 오류 ${row['id']} ${result['error']}',
  );
  return {
    'status': result['status'],
    'rounds': result['rounds'],
    if (result['halfHp'] == true) 'halfHp': true,
    if (result['down'] == 1) 'down': true,
    if (result['dead'] == 1) 'death': true,
    if (summoned) 'summoned': true,
  };
}

Future<void> main(List<String> args) async {
  if (args case ['freeze', final path]) {
    final data = freeze(read('sheets/risk-v5.json.gz'));
    save(path, data);
    print('${data['rows'].length}행 ${digest(data)}');
  } else if (args case ['run', final path]) {
    check(!File(path).existsSync(), '기존 출력 보호');
    final data = read('sheets/boundary-v7.json.gz');
    final rows = (data['rows'] as List).cast<Json>();
    final parts = await Future.wait([
      for (var j = 0; j < 4; j++)
        Isolate.run(
          () => {
            for (var i = j; i < rows.length; i += 4)
              '${rows[i]['id']}': evaluate(rows[i]),
          },
        ),
    ]);
    final results = {
      for (var i = 0; i < rows.length; i++)
        '${rows[i]['id']}': parts[i % 4]['${rows[i]['id']}']!,
    };
    save(path, {'sheet': digest(data), 'results': results});
    print('${results.length}행 ${digest(results)}');
  } else {
    throw ArgumentError('freeze OUTPUT | run OUTPUT');
  }
}
