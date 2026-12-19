import 'dart:math';
import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';

import 'sheet.dart';
import 'simulator.dart';

// One field sample and four repeated battles. Resource variants use the same
// enemies, retreat rolls and battle draws, never a fresh favourable sample.
const draws = 512;
const repeats = 4;
const firstBattle = 100001;
const firstRetreat = 200001;
final fieldPolicy = Policy({
  'opening': 'current',
  'mode': 'safety',
  'force': true,
  'maxRounds': 50,
});

Json freezeField(Json scenes, Sheet v1) {
  final random = Random(20261219);
  final used = (v1.data['parties'] as Json).values
      .map((p) => digest(p['party']))
      .toSet();
  final rows = <Json>[];
  void add(String id, List<String> keys, {bool control = false}) {
    final offset = rows.length * repeats;
    rows.add({
      'id': 'F${(rows.length + 1).toString().padLeft(5, '0')}',
      'scene': id,
      'keys': keys,
      'seed': firstBattle + offset,
      'retreatSeed': firstRetreat + offset,
      if (control) 'control': true,
    });
  }

  for (final entry in scenes.entries) {
    final id = entry.key;
    final scene = entry.value as Json;
    final setup = scene['setup'] as Json;
    check(
      !{'3-10', '3-12'}.contains(id) && !used.contains(digest(setup['party'])),
      'v1 일행 중복 $id',
    );
    final pool = [
      for (final n in scene['pool']) enemyByLegacyId(setup['episode'], n)!.key,
    ];
    for (var i = 0; i < draws; i++) {
      final count = random.nextInt(scene['maxEnemies']) + 1;
      add(id, [
        for (var j = 0; j < count; j++) pool[random.nextInt(pool.length)],
      ]);
    }
  }
  // The six selected EP3 field tables do not contain this summoner.
  // Isolate the positive control from every field estimate.
  add('3-16', List.filled(3, 'troll_necromancer'), control: true);
  check(
    rows.length * repeats <= firstRetreat - firstBattle &&
        v1.seeds.every((seed) => seed < firstBattle),
    '시드 중복',
  );
  return {
    'version': 2,
    'v1': v1.hash,
    'catalogue': digest(catalogue()),
    'policy': fieldPolicy.toJson(),
    'repeats': repeats,
    'scenes': scenes,
    'rows': rows,
  };
}

enum Profile { base, hp60, mp0, hp60mp0, arrows1, arrows30 }

Iterable<Profile> profiles(Json scene, Json row) sync* {
  yield Profile.base;
  if (row['control'] == true) return;
  yield Profile.hp60;
  yield Profile.mp0;
  yield Profile.hp60mp0;
  if ((scene['setup']['party'] as List).any(
    (c) => c['slot'] != assistantSeat && c['weaponKind'] == 'shoot',
  )) {
    yield Profile.arrows1;
    yield Profile.arrows30;
  }
}

BattleSetup fieldSetup(Json scene, Json row, Profile profile) {
  final setup = scene['setup'] as Json;
  final lowHp = profile == Profile.hp60 || profile == Profile.hp60mp0;
  final noMp = profile == Profile.mp0 || profile == Profile.hp60mp0;
  return BattleSetup.fromJson({
    ...setup,
    'enemyKeys': row['keys'],
    'party': [
      for (final c in (setup['party'] as List).cast<Json>())
        if (c['slot'] == assistantSeat)
          c
        else
          {
            ...c,
            if (lowHp)
              'hp': min(c['hp'] as int, ((c['maxHp'] as int) * 6 + 9) ~/ 10),
            if (noMp) 'mp': 0,
          },
    ],
    if (profile == Profile.arrows1) 'arrows': 1,
    if (profile == Profile.arrows30) 'arrows': 30,
  });
}

class FieldTrial {
  FieldTrial(this.row, BattleSetup setup)
    : sim = Simulator(setup, fieldPolicy),
      power = AutoPower(setup);

  final Json row;
  final Simulator sim;
  final AutoPower power;
  late final initial = [
    for (final e in power.enemies)
      if (e.physicalResistance >= 100) e.key,
  ];
  bool get current => sim.start['menuAuto'] as bool;
  // Never consult a summon or a result when deciding before battle.
  bool get candidate =>
      sim.healthy && initial.isEmpty && (power.ratio ?? 0) >= 3;

  Json run(int index, {bool trace = false, bool recordWinningInjury = false}) {
    check(index >= 0 && index < repeats, '시드 인덱스 범위 오류');
    final summons = <String>{};
    final result = sim.run(
      row['seed'] + index,
      retreatSeed: row['retreatSeed'] + index,
      trace: trace,
      onReinforcement: (e) {
        if (e.physicalResistance >= 100) summons.add(e.key);
      },
    );
    final status = result['status'];
    check(
      const {
        'win',
        'lose',
        'surrender',
        'injury',
        'roundLimit',
        'retreated',
        'unavailable',
        'evade',
      }.contains(status),
      '${row['id']} $index $status ${result['error']}',
    );
    return {
      if (trace) ...result,
      'status': status == 'roundLimit' ? 'manual50' : status,
      'rounds': result['rounds'],
      if (recordWinningInjury && status == 'win' && result['injury'] != null)
        'winningInjury': result['injury'],
      if (summons.isNotEmpty) 'summoned': summons.toList(),
    };
  }

  Json evaluate({bool recordWinningInjury = false}) => {
    'current': current,
    'candidate': candidate,
    'opening': sim.opening.name,
    'grade': sim.grade.name,
    'ally': power.allyScore,
    'enemy': power.enemyScore,
    if (initial.isNotEmpty) 'initial': initial,
    'runs': [
      for (var i = 0; i < repeats; i++)
        run(i, recordWinningInjury: recordWinningInjury),
    ],
  };
}

void checkField(Json data) {
  check(
    data['version'] == 2 &&
        data['catalogue'] == digest(catalogue()) &&
        data['repeats'] == repeats &&
        digest(data['policy']) == digest(fieldPolicy.toJson()),
    '시트 또는 전투 조건 불일치',
  );
}

Json evaluateField(Json data, Json row) {
  final scene = data['scenes'][row['scene']] as Json;
  return {
    for (final profile in profiles(scene, row))
      profile.name: FieldTrial(row, fieldSetup(scene, row, profile)).evaluate(),
  };
}

/// Keep all actual menu exposures, then filter physical immunity only for
/// comparison with v1. Each policy reads the same outcome on shared draws.
Json fieldSummary(Json data, Json report) {
  checkField(data);
  check(report['sheet'] == digest(data), '입력 시트 불일치');
  final results = report['results'] as Json;
  final rows = (data['rows'] as List).cast<Json>();
  check(results.length == rows.length, '결과 행 수 불일치');
  final groups = <String, Map<String, int>>{};
  void count(String key, String status) {
    final counts = groups.putIfAbsent(key, () => {});
    counts['n'] = (counts['n'] ?? 0) + 1;
    counts[status] = (counts[status] ?? 0) + 1;
  }

  for (final row in rows) {
    final id = row['id'];
    final scene = data['scenes'][row['scene']] as Json;
    final variants = profiles(scene, row).toList();
    final base = results[id]['base'] as Json;
    for (final profile in variants) {
      final trial = results[id][profile.name] as Json;
      final runs = (trial['runs'] as List).cast<Json>();
      check(runs.length == repeats, '시드 누락 $id');
      final current = trial['current'] as bool;
      final candidate = trial['candidate'] as bool;
      final initial = trial.containsKey('initial');
      final prefix = row['control'] == true ? 'control' : profile.name;
      for (final (index, run) in runs.indexed) {
        final status = run['status'] as String;
        count('$prefix/all', status);
        if (status == 'retreated') continue;
        final summoned = run.containsKey('summoned');
        if (initial) count('$prefix/initial', status);
        if (summoned) count('$prefix/summoned', status);
        if (trial['enemy'] == 0) count('$prefix/zero', status);
        final policies = [
          'all',
          if (current) 'current',
          if (candidate) 'candidate',
        ];
        for (final policy in policies) {
          count('$prefix/menu/$policy', status);
        }
        if (initial || summoned) continue;
        if (candidate && status == 'injury' && run['rounds'] == 1) {
          count('$prefix/firstRoundInjury/candidate', status);
        }
        // Re-evaluate both HP settings on exactly the same accepted seeds.
        if (profile == Profile.hp60 && candidate && base['candidate'] == true) {
          final reference = base['runs'][index] as Json;
          if (reference['status'] != 'retreated' &&
              !reference.containsKey('summoned')) {
            count('matchedHp/base', reference['status']);
            count('matchedHp/hp60', status);
          }
        }
        final pair = current
            ? (candidate ? 'both' : 'currentOnly')
            : (candidate ? 'candidateOnly' : 'neither');
        count('$prefix/pair/$pair', status);
        for (final group in [
          'valid',
          'episode/${scene['setup']['episode']}',
          'scene/${row['scene']}',
          'opening/${trial['opening']}',
          'size/${row['keys'].length}',
          if (variants.contains(Profile.arrows1)) 'shooters',
        ]) {
          for (final policy in policies) {
            count('$prefix/$group/$policy', status);
          }
        }
      }
    }
  }
  return {
    for (final key in groups.keys.toList()..sort())
      key: {
        ...groups[key]!,
        'winRate': (groups[key]!['win'] ?? 0) / groups[key]!['n']!,
      },
  };
}
