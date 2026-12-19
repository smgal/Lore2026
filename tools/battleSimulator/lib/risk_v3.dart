import 'dart:math';

import 'package:lore_battle/lore_battle.dart';

import 'field_v2.dart';
import 'sheet.dart';
import 'simulator.dart';

const riskDraws = 250;
const previewCount = 32;
const riskLimit = 1;
const _firstPreview = 1000000;
const _extraIds = ['2-45', '3-20', '3-26'];

enum RiskStudy {
  v3(3, 'R', riskDraws, 20261220, 300001, 400001),
  v4(4, 'S', 500, 20261221, 500001, 600001),
  v5(5, 'O', 500, 20261222, 700001, 800001);

  const RiskStudy(
    this.version,
    this.prefix,
    this.draws,
    this.sampleSeed,
    this.firstBattle,
    this.firstRetreat,
  );
  final int version, draws, sampleSeed, firstBattle, firstRetreat;
  final String prefix;

  bool get settlement => this != v3;
  static RiskStudy fromSheet(Json data) =>
      values.singleWhere((study) => study.version == data['version']);
}

enum Health { base, one60, all60, one51 }

Json freezeRisk(
  Json field,
  Json extras,
  String planHash, {
  RiskStudy study = RiskStudy.v3,
}) {
  checkField(field);
  final base = field['scenes'] as Json;
  check(base.length == 24 && extras.length == _extraIds.length, '장면 수 오류');
  final scenes = {...base, for (final id in _extraIds) id: extras[id] as Json};
  final known = base.values.map((e) => digest(e['setup']['party'])).toSet();
  final rng = Random(study.sampleSeed);
  final rows = <Json>[];
  for (final entry in scenes.entries) {
    final scene = entry.value as Json;
    final setup = scene['setup'] as Json;
    final members = (setup['party'] as List)
        .cast<Json>()
        .where((c) => c['slot'] != assistantSeat)
        .toList();
    check(members.length == 1 || members.length == 5, '예상하지 않은 인원');
    check(members.every((c) => c['hp'] == c['maxHp']), '기본 HP가 가득 차지 않음');
    if (_extraIds.contains(entry.key)) {
      check(
        !base.containsKey(entry.key) && known.add(digest(setup['party'])),
        '추가 장면 일행 중복',
      );
    }
    final pool = [
      for (final n in scene['pool']) enemyByLegacyId(setup['episode'], n)!.key,
    ];
    for (var i = 0; i < study.draws; i++) {
      final count = rng.nextInt(scene['maxEnemies']) + 1;
      final offset = rows.length * repeats;
      rows.add({
        'id': '${study.prefix}${(rows.length + 1).toString().padLeft(5, '0')}',
        'scene': entry.key,
        'keys': [
          for (var j = 0; j < count; j++) pool[rng.nextInt(pool.length)],
        ],
        if (members.length > 1) 'slot': members[i % members.length]['slot'],
        'seed': study.firstBattle + offset,
        'retreatSeed': study.firstRetreat + offset,
      });
    }
  }
  check(
    rows.length * repeats <= study.firstRetreat - study.firstBattle &&
        study.firstRetreat + rows.length * repeats <= _firstPreview,
    '시드 중복',
  );
  return {
    'version': study.version,
    'plan': planHash,
    'field': digest(field),
    'catalogue': field['catalogue'],
    'policy': fieldPolicy.toJson(),
    'repeats': repeats,
    'previewCount': previewCount,
    'riskLimit': riskLimit,
    'scenes': scenes,
    'extra': _extraIds,
    'rows': rows,
  };
}

Iterable<Health> conditions(Json row) => Health.values.where(
  (h) => row.containsKey('slot') || h == Health.base || h == Health.all60,
);

BattleSetup riskSetup(Json scene, Json row, Health health) {
  check(conditions(row).contains(health), '1인 장면은 개인 부상 조건에서 제외');
  final setup = scene['setup'] as Json;
  final percent = health == Health.one51 ? 51 : 60;
  return BattleSetup.fromJson({
    ...setup,
    'enemyKeys': row['keys'],
    'party': [
      for (final c in (setup['party'] as List).cast<Json>())
        if (health != Health.base &&
            c['slot'] != assistantSeat &&
            (health == Health.all60 || row['slot'] == c['slot']))
          {...c, 'hp': ((c['maxHp'] as int) * percent + 99) ~/ 100}
        else
          c,
    ],
  });
}

// Pair the same 32 preview seeds across HP variants. Neither the evaluation
// seed nor the future outcome is available to the prediction function.
int previewStart(BattleSetup setup) {
  final key = digest([setup.episode, setup.enemyKeys]);
  return _firstPreview +
      int.parse(key.substring(0, 6), radix: 16) * previewCount;
}

Json openingRisk(
  BattleSetup setup,
  Opening opening, {
  bool settlement = false,
}) {
  check(opening != Opening.current, '선공 확정 후 계산');
  final rounds = opening == Opening.normal ? 1 : 2;
  final preview = Simulator(
    setup,
    Policy({
      'force': true,
      'opening': opening.name,
      'mode': 'safety',
      'maxRounds': rounds,
    }),
  );
  check(preview.healthy, '자동 불가 일행');
  final first = previewStart(setup);
  final hits = <String, int>{};
  var winningInjuries = 0;
  for (var i = 0; i < previewCount; i++) {
    final result = preview.run(first + i);
    check(
      const {
        'win',
        'lose',
        'injury',
        'roundLimit',
        'evade',
        'surrender',
      }.contains(result['status']),
      '예측 중 오류 ${result['status']} ${result['error']}',
    );
    // The simulator records the first member who lost their margin even
    // when a terminal event later in the same round overrides the stop.
    if (result['injury'] case final Json injury) {
      final key = injury['slot'].toString();
      hits[key] = (hits[key] ?? 0) + 1;
      if (result['status'] == 'win' && injury['round'] == result['rounds']) {
        winningInjuries++;
      }
    }
  }
  return {
    'rounds': rounds,
    'firstSeed': first,
    'margins': {
      for (final c in setup.party)
        if (!c.isAssistant) '${c.slot}': c.hp - c.maxHp ~/ 2,
    },
    'firstHits': hits,
    'riskCount': hits.values.fold(0, (a, b) => a + b),
    if (settlement) 'winningInjuries': winningInjuries,
  };
}

Json decisions(FieldTrial trial, {RiskStudy study = RiskStudy.v3}) {
  final risk = trial.candidate
      ? openingRisk(
          trial.sim.setup,
          trial.sim.opening,
          settlement: study.settlement,
        )
      : null;
  final guarded = risk != null && risk['riskCount'] <= riskLimit;
  final settled =
      study.settlement &&
      risk != null &&
      risk['riskCount'] - risk['winningInjuries'] <= riskLimit;
  return {
    'guarded': guarded,
    if (study.settlement) 'settled': settled,
    if (study == RiskStudy.v5)
      'byOpening': trial.sim.opening == Opening.enemy ? guarded : settled,
    if (risk != null) 'preview': risk,
  };
}

Json evaluateRisk(Json data, Json row) {
  final scene = data['scenes'][row['scene']] as Json;
  final study = RiskStudy.fromSheet(data);
  final result = <String, dynamic>{};
  for (final health in conditions(row)) {
    final trial = FieldTrial(row, riskSetup(scene, row, health));
    final prediction = decisions(trial, study: study);
    result[health.name] = {
      ...prediction,
      ...trial.evaluate(recordWinningInjury: study.settlement),
    };
  }
  return result;
}

void checkRisk(Json data, String planHash, {RiskStudy study = RiskStudy.v3}) {
  check(
    data['version'] == study.version &&
        data['plan'] == planHash &&
        data['catalogue'] == digest(catalogue()) &&
        data['repeats'] == repeats &&
        data['previewCount'] == previewCount &&
        data['riskLimit'] == riskLimit &&
        digest(data['policy']) == digest(fieldPolicy.toJson()),
    '사전 계획 또는 입력 불일치',
  );
}

/// Count the same outcomes for each policy. Summons are visible only to
/// retrospective analysis, never to the pre-battle prediction.
Json riskSummary(Json data, Json report) {
  check(report['sheet'] == digest(data), '입력 시트 불일치');
  final results = report['results'] as Json;
  final rows = (data['rows'] as List).cast<Json>();
  check(results.length == rows.length, '결과 행 수 불일치');
  final groups = <String, Map<String, int>>{};
  final denominators = <String, String>{};
  final winBaselines = <String, String>{};
  final study = RiskStudy.fromSheet(data);
  final settlement = study.settlement;
  final compareOpening = study == RiskStudy.v5;
  void count(String group, Json run, [String? policy]) {
    final status = run['status'] as String;
    final key = policy == null ? group : '$group/$policy';
    if (policy != null) denominators[key] = '$group/all';
    if (settlement &&
        const {
          'candidate',
          'guarded',
          'settled',
          'added',
          'byOpening',
        }.contains(policy)) {
      winBaselines[key] = '$group/candidate';
    }
    final counts = groups.putIfAbsent(key, () => {});
    counts['n'] = (counts['n'] ?? 0) + 1;
    counts[status] = (counts[status] ?? 0) + 1;
    if (status == 'win' && run['rounds'] == 1) {
      counts['firstRoundWins'] = (counts['firstRoundWins'] ?? 0) + 1;
    }
    if (run.containsKey('winningInjury')) {
      counts['injuredWins'] = (counts['injuredWins'] ?? 0) + 1;
    } else if (compareOpening && status == 'win') {
      counts['cleanWins'] = (counts['cleanWins'] ?? 0) + 1;
    }
  }

  for (final row in rows) {
    final id = row['id'];
    final cohort = data['extra'].contains(row['scene']) ? 'extra' : 'primary';
    for (final profile in conditions(row)) {
      final prefix = '$cohort/${profile.name}';
      final trial = results[id][profile.name] as Json;
      final runs = (trial['runs'] as List).cast<Json>();
      check(runs.length == repeats, '시드 누락 $id');
      final candidate = trial['candidate'] as bool;
      final guarded = trial['guarded'] as bool;
      final settled = settlement && (trial['settled'] as bool);
      final byOpening = compareOpening && (trial['byOpening'] as bool);
      if (compareOpening) {
        check(
          const {'enemy', 'normal', 'party'}.contains(trial['opening']) &&
              byOpening == (trial['opening'] == 'enemy' ? guarded : settled),
          '선공별 판정 불일치 $id',
        );
      }
      final initial = trial.containsKey('initial');
      check(
        candidate == trial.containsKey('preview') &&
            !(candidate && initial) &&
            guarded ==
                (candidate && trial['preview']['riskCount'] <= riskLimit),
        '예측 불일치 $id',
      );
      if (settlement) {
        final risk = trial['preview']?['riskCount'] ?? 0;
        final wins = trial['preview']?['winningInjuries'] ?? 0;
        check(
          wins >= 0 &&
              wins <= risk &&
              risk <= previewCount &&
              settled == (candidate && risk - wins <= riskLimit),
          '승리 정산 불일치 $id',
        );
      }
      final policies = [
        'all',
        if (trial['current']) 'current',
        if (candidate) 'candidate',
        if (guarded) 'guarded',
        if (settled) 'settled',
        if (byOpening) 'byOpening',
        if (byOpening && !guarded) 'gainedVsV3',
        if (compareOpening && settled && !byOpening) 'heldVsV4',
        if (settled && !guarded) 'added',
        if (candidate && !guarded) 'dropped',
      ];
      for (final run in runs) {
        if (run['winningInjury'] case final Json injury) {
          check(
            run['status'] == 'win' && run['rounds'] == injury['round'],
            '승리 라운드 불일치 $id',
          );
        }
        count('$prefix/all', run);
        if (run['status'] == 'retreated') continue;
        final summoned = run.containsKey('summoned');
        if (initial) count('$prefix/initial', run);
        if (summoned) count('$prefix/summoned', run);
        for (final policy in policies) {
          count('$prefix/menu', run, policy);
          if (initial || summoned) continue;
          count('$prefix/valid', run, policy);
          count('$prefix/opening/${trial['opening']}', run, policy);
          count('$prefix/scene/${row['scene']}', run, policy);
          if (compareOpening &&
              (profile == Health.one60 || profile == Health.one51)) {
            count('$prefix/slot/${row['slot']}', run, policy);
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
        if (denominators[key] case final String total)
          'allowRate': groups[key]!['n']! / groups[total]!['n']!,
        if (groups[winBaselines[key]]?['win'] case final int wins)
          'winRetention': (groups[key]!['win'] ?? 0) / wins,
      },
  };
}
