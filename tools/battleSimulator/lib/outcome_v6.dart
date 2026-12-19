import 'package:lore_battle/lore_battle.dart';

import 'field_v2.dart';
import 'risk_v3.dart';
import 'sheet.dart';
import 'simulator.dart';

final outcomePolicy = Policy({
  'opening': 'current',
  'force': true,
  'mode': 'finish',
  'response': 'release',
  'maxRounds': 500,
  'maxSteps': 20000,
});

/// Run the battle independently of the archived auto eligibility and stops.
class OutcomeTrial {
  OutcomeTrial(this.row, BattleSetup setup)
    : sim = Simulator(setup, outcomePolicy);

  final Json row;
  final Simulator sim;

  // Preserve the opening when testing what would happen if the enemy stayed.
  late final withoutRetreat = Simulator(
    sim.setup,
    Policy({...outcomePolicy.toJson(), 'opening': sim.opening.name}),
  );

  Json run(int index, {bool trace = false}) {
    check(index >= 0 && index < repeats, '시드 범위 오류');
    final summons = <String>{};
    Json fight(Simulator engine) => engine.run(
      row['seed'] + index,
      retreatSeed: row['retreatSeed'] + index,
      trace: trace,
      measure: true,
      trackHalfHp: true,
      onReinforcement: (e) {
        if (e.physicalResistance >= 100) summons.add(e.key);
      },
    );
    final actual = fight(sim);
    final retreated = actual['status'] == 'retreated';
    final result = retreated ? fight(withoutRetreat) : actual;
    final status = result['status'];
    check(
      const {
        'win',
        'lose',
        'evade',
        'roundLimit',
        'stepLimit',
      }.contains(status),
      '${row['id']} $index $status ${result['error']}',
    );
    return {
      if (trace) ...result,
      if (retreated) 'retreated': true,
      if (trace && retreated) 'retreatRoll': actual['retreatRoll'],
      'status': status,
      'rounds': result['rounds'],
      if (result['halfHp']) 'halfHp': true,
      if (result['down'] == 1) 'incapacitated': true,
      if (result['dead'] == 1) 'death': true,
      if (result['surrenders'] > 0) 'released': true,
      if (summons.isNotEmpty) 'summoned': summons.toList(),
    };
  }
}

Json evaluateOutcome(Json data, Json row) {
  final scene = data['scenes'][row['scene']] as Json;
  final variants = <String, dynamic>{};
  for (final h in conditions(row)) {
    final trial = OutcomeTrial(row, riskSetup(scene, row, h));
    variants[h.name] = [for (var i = 0; i < repeats; i++) trial.run(i)];
  }
  return variants;
}

String powerBand(Json trial) {
  if (trial['enemy'] == 0) return 'undefined';
  final ratio = trial['ally'] / trial['enemy'];
  if (ratio < 1) return 'below1';
  if (ratio < 2) return '1to2';
  if (ratio < 3) return '2to3';
  return 'atLeast3';
}

/// Join only after evaluation. No v5 stop or selector influences the fight.
Json outcomeSummary(Json data, Json previous, Json report, String plan) {
  final rows = (data['rows'] as List).cast<Json>();
  check(
    data['version'] == 5 &&
        report['version'] == 6 &&
        report['sheet'] == digest(data) &&
        previous['sheet'] == report['sheet'] &&
        report['plan'] == plan &&
        digest(report['policy']) == digest(outcomePolicy.toJson()),
    '시트 또는 정책 불일치',
  );
  final results = report['results'] as Json;
  final old = previous['results'] as Json;
  check(results.length == rows.length && old.length == rows.length, '행 수 불일치');
  final groups = <String, Map<String, int>>{};
  void count(String key, Json run) {
    final c = groups.putIfAbsent(key, () => {});
    void add(String name) => c[name] = (c[name] ?? 0) + 1;
    add('n');
    add(run['status']);
    for (final flag in ['halfHp', 'incapacitated', 'death', 'released']) {
      if (run[flag] == true) add(flag);
    }
    if (run['rounds'] > 50) add('over50');
    if (run['status'] == 'win' && run['halfHp'] == true) add('halfHpWins');
  }

  for (final row in rows) {
    final id = row['id'];
    final cohort = data['extra'].contains(row['scene']) ? 'extra' : 'primary';
    for (final h in conditions(row)) {
      final prefix = '$cohort/${h.name}';
      final prior = old[id][h.name] as Json;
      final runs = (results[id][h.name] as List).cast<Json>();
      check(
        runs.length == repeats && prior['runs'].length == repeats,
        '시드 누락 $id',
      );
      final band = powerBand(prior);
      final selectors = [
        'all',
        for (final name in [
          'current',
          'candidate',
          'guarded',
          'settled',
          'byOpening',
        ])
          if (prior[name]) name,
      ];
      for (final (index, run) in runs.indexed) {
        final before = prior['runs'][index];
        final status = before['status'];
        check(
          const {
            'win',
            'lose',
            'evade',
            'roundLimit',
            'stepLimit',
          }.contains(run['status']),
          '완주 결과 오류 $id ${h.name} $index',
        );
        check(
          (status == 'retreated') == (run['retreated'] == true),
          '사전 도주 불일치 $id ${h.name} $index',
        );
        if (status == 'win' || status == 'lose') {
          check(
            run['status'] == status && run['rounds'] == before['rounds'],
            '기존 승패 불일치 $id ${h.name} $index',
          );
        }
        if (status == 'retreated') {
          count('$prefix/retreated', run);
          count('total/retreated', run);
          continue;
        }
        final initial = prior.containsKey('initial');
        final summoned = run.containsKey('summoned');
        if (initial) count('$prefix/initial', run);
        if (summoned) count('$prefix/summoned', run);
        count('$prefix/grade/${prior['grade']}', run);
        count('$prefix/ratio/$band', run);
        count('total/ratio/$band', run);
        if (!initial && !summoned) count('$prefix/validRatio/$band', run);
        for (final policy in selectors) {
          count('total/menu/$policy', run);
          count('total/previous/$status/$policy', run);
          count('$prefix/menu/$policy', run);
          count('$prefix/previous/$status/$policy', run);
          count('$prefix/opening/${prior['opening']}/$policy', run);
          if (status == 'injury') {
            count('$prefix/previousInjury/${prior['opening']}/$policy', run);
          }
          if (!initial && !summoned) count('$prefix/valid/$policy', run);
        }
      }
    }
  }
  Json metrics(Map<String, int> c) {
    final won = c['win'] ?? 0;
    final decided = won + (c['lose'] ?? 0);
    return {
      ...c,
      'decided': decided,
      'unresolved': c['n']! - decided,
      'winRate': decided == 0 ? null : won / decided,
    };
  }

  return {
    for (final key in groups.keys.toList()..sort()) key: metrics(groups[key]!),
  };
}
