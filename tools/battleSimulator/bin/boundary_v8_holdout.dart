import 'dart:math';

import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'sheet.dart' show read, save;

const edges = [
  0.0,
  .5,
  .65,
  .75,
  .85,
  .95,
  1.0,
  1.1,
  1.2,
  1.3,
  1.5,
  1.75,
  2.0,
  3.0,
];
const samples = 16;

Json freeze(Json source, Json v7, Json v8) {
  final prior = [...(v7['rows'] as List), ...(v8['rows'] as List)].cast<Json>();
  final seen = {
    for (final r in prior) digest([r['scene'], r['setup']]),
  };
  final priorEnemies = {
    for (final r in prior) digest([r['scene'], r['setup']['enemyKeys']]),
  };
  final random = Random(20261224);
  final rows = <Json>[];
  final counts = <String, int>{};
  for (final entry in (source['scenes'] as Json).entries) {
    final scene = entry.value as Json;
    final base = scene['setup'] as Json;
    final party = (base['party'] as List).cast<Json>();
    final regular = party.where((c) => c['slot'] != assistantSeat).toList();
    final pool = [
      for (final id in scene['pool']) enemyByLegacyId(base['episode'], id)!.key,
    ];
    final rosters = <String, List<int>>{
      'original': party.map((c) => c['slot'] as int).toList(),
      if (regular.length == 5) 'balanced3': [0, 2, 3, assistantSeat],
      if (regular.length == 5) 'front3': [0, 1, 2, assistantSeat],
    };
    for (var draw = 0; draw < 500; draw++) {
      final keys = List.generate(
        random.nextInt(scene['maxEnemies']) + 1,
        (_) => pool[random.nextInt(pool.length)],
      );
      for (final roster in rosters.entries) {
        final members = party
            .where((c) => roster.value.contains(c['slot']))
            .toList();
        final last = members.lastWhere(
          (c) => c['slot'] != assistantSeat,
        )['slot'];
        for (final profile in [
          'base',
          'all75',
          'all60',
          'all45',
          'all30',
          if (regular.length > 1) 'last60',
        ]) {
          final hp = profile == 'base'
              ? 100
              : int.parse(profile.substring(profile.length - 2));
          final setup = BattleSetup.fromJson({
            ...base,
            'enemyKeys': keys,
            'party': [
              for (final c in members)
                {
                  ...c,
                  if (c['slot'] != assistantSeat &&
                      profile != 'base' &&
                      (profile != 'last60' || c['slot'] == last))
                    'hp': min(c['hp'] as int, (c['maxHp'] * hp + 99) ~/ 100),
                },
            ],
          });
          if (!seen.add(digest([entry.key, setup.toJson()]))) continue;
          final trial = FieldTrial({}, setup);
          final ratio = trial.power.ratio;
          final band = ratio == null
              ? 'undefined'
              : edges.lastWhere((edge) => ratio >= edge).toString();
          final group =
              '${entry.key}/${roster.key}/$profile/$band/${trial.initial.isNotEmpty}';
          if ((counts[group] ?? 0) >= 3) continue;
          counts[group] = (counts[group] ?? 0) + 1;
          rows.add({
            'id': rows.length + 1,
            'family': rows.length + 1,
            'scene': entry.key,
            'cohort': 'holdout',
            'extra': source['extra'].contains(entry.key),
            'roster': roster.key,
            'profile': profile,
            'count': keys.length,
            'ratio': ratio,
            'initial': trial.initial,
            'opening': trial.sim.opening.name,
            'setup': setup.toJson(),
            'samples': samples,
            'seed': 920000001 + rows.length * samples,
            'retreatSeed': 930000001 + rows.length * samples,
            'newEnemies': !priorEnemies.contains(digest([entry.key, keys])),
          });
        }
      }
    }
  }
  return {
    'version': 8,
    'source': digest(source),
    'previous': digest(v7),
    'controlled': digest(v8),
    'edges': edges,
    'rows': rows,
  };
}

void main(List<String> args) {
  if (args case [final output]) {
    final data = freeze(
      read('sheets/risk-v5.json.gz'),
      read('sheets/boundary-v7.json.gz'),
      read('sheets/boundary-v8.json.gz'),
    );
    save(output, data);
    print('${data['rows'].length} rows, ${digest(data)}');
  } else {
    throw ArgumentError('OUTPUT');
  }
}
