import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:lore_battle/lore_battle.dart';
import 'simulator.dart';

String digest(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

/// Include the entire roster, including possible reinforcements.
List<Json> catalogue() => [
  for (final episode in [1, 2, 3])
    for (final e in enemyTableFor(episode))
      {
        'episode': episode,
        'key': e.key,
        'legacyId': e.legacyId,
        'level': e.level,
        'hp': e.hp,
        'strength': e.strength,
        'mentality': e.mentality,
        'endurance': e.endurance,
        'physicalResistance': e.physicalResistance,
        'magicResistance': e.magicResistance,
        'agility': e.agility,
        'accuracyPhysical': e.accuracyPhysical,
        'accuracyMagic': e.accuracyMagic,
        'ac': e.ac,
        'special': e.special.name,
        'castLevel': e.castLevel,
        'abilities': e.abilities.map((a) => a.name).toList(),
        'superLevel': e.superLevel,
        'persuadable': e.persuadable,
        'persuadeLevel': e.persuadeLevel,
        'givesGold': e.givesGold,
        'endsTurnAfterHealAll': e.endsTurnAfterHealAll,
        'agedByCrystals': e.agedByCrystals,
        'spRecovery': e.spRecovery,
      },
];

class Sheet {
  Sheet(this.data) {
    check(
      digest(data['catalogue']) == digest(catalogue()),
      '적 원본 데이터가 기준과 다릅니다',
    );
    check(
      seeds.isNotEmpty && seeds.toSet().length == seeds.length,
      '시드 누락 또는 중복',
    );
    for (final row in (data['rows'] as List).cast<Json>()) {
      final id = row['id'] as String;
      check(!rows.containsKey(id), '중복 $id');
      rows[id] = row;
      final setup = input(row);
      validate(setup);
      check(
        row['allyPower'] == setup.party.fold<int>(0, (s, c) => s + c.level) &&
            row['enemyPower'] ==
                Battle(setup).enemies.fold<int>(0, (s, c) => s + c.level),
        '레벨 합 불일치 $id',
      );
    }
    check(rows.isNotEmpty, '빈 시트');
  }
  final Json data;
  final rows = <String, Json>{};
  late final seeds = (data['seeds'] as List).cast<int>();
  late final hash = digest(data);
  BattleSetup input(Json row) => BattleSetup.fromJson({
    ...data['parties'][row['party']] as Json,
    ...data['enemies'][row['enemy']] as Json,
  });
  Policy policy(String mode) => Policy(data['policies'][mode]);
}

const modes = ['safety', 'finish'];
const issues = {'exception', 'unsupported', 'stepLimit', 'roundLimit'};
const metrics = [
  'rounds',
  'firstDamage',
  'down',
  'dead',
  'mp',
  'arrows',
  'gold',
  'surrenders',
];

Json summarize(Simulator sim, List<int> seeds) {
  final counts = <String, int>{};
  final totals = <String, num>{for (final key in metrics) key: 0};
  final xp = <String, int>{};
  final statuses = <String>[];
  final fingerprints = <String>[];
  for (final seed in seeds) {
    final r = sim.run(seed, measure: true);
    final status = r['status'] as String;
    counts[status] = (counts[status] ?? 0) + 1;
    statuses.add(status);
    for (final key in metrics) {
      totals[key] = totals[key]! + (r[key] as num? ?? 0);
    }
    (r['xp'] as Json?)?.forEach(
      (slot, value) => xp[slot] = (xp[slot] ?? 0) + (value as int),
    );
    fingerprints.add(digest(r).substring(0, 16));
  }
  check(counts.values.reduce((a, b) => a + b) == seeds.length, '표본 누락');
  return {
    'counts': counts,
    'totals': totals,
    'xp': xp,
    'statuses': statuses,
    'signatures': fingerprints,
  };
}

Json evaluate(Sheet sheet, Json row) {
  final setup = sheet.input(row);
  final safety = Simulator(setup, sheet.policy('safety'));
  return {
    'start': safety.start,
    'safety': summarize(safety, sheet.seeds),
    'finish': summarize(Simulator(setup, sheet.policy('finish')), sheet.seeds),
  };
}

Json compareReports(Json before, Json after) {
  check(before['hash'] == after['hash'] && before['hash'] != null, '시트가 다릅니다');
  check(digest(before['seeds']) == digest(after['seeds']), '시드 목록 불일치');
  final a = before['results'] as Json, b = after['results'] as Json;
  check(a.length == b.length && a.keys.every(b.containsKey), '행 불일치');
  final changes = <String, Json>{};
  for (final id in a.keys) {
    final delta = <String, dynamic>{};
    if (digest(a[id]['start']) != digest(b[id]['start']))
      delta['startChanged'] = true;
    for (final mode in modes) {
      final x = a[id][mode], y = b[id][mode];
      if (digest(x) == digest(y)) continue;
      final seeds = before['seeds'] as List;
      delta[mode] = {
        'winDelta': (y['counts']['win'] ?? 0) - (x['counts']['win'] ?? 0),
        'changedSeeds': [
          for (var i = 0; i < seeds.length; i++)
            if (x['signatures'][i] != y['signatures'][i]) seeds[i],
        ],
        'statusChanges': [
          for (var i = 0; i < seeds.length; i++)
            if (x['statuses'][i] != y['statuses'][i])
              {
                'seed': seeds[i],
                'from': x['statuses'][i],
                'to': y['statuses'][i],
              },
        ],
        'totalDelta': {
          for (final k in metrics) k: y['totals'][k] - x['totals'][k],
        },
      };
    }
    if (delta.isNotEmpty) changes[id] = delta;
  }
  return {
    'hash': before['hash'],
    'from': before['revision'],
    'to': after['revision'],
    'rows': a.length,
    'changed': changes,
  };
}
