import 'package:lore_battle_simulator/outcome_v6.dart';
import 'package:lore_battle_simulator/risk_v3.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';

import '../bin/outcome.dart' show outcomePlanHash;
import '../bin/sheet.dart' show read;

void main() {
  final data = read('sheets/risk-v5.json.gz');
  final previous = read('sheets/risk-results-v5.json.gz');
  final report = read('sheets/outcome-results-v6.json.gz');
  final results = report['results'] as Json;
  final rows = (data['rows'] as List).cast<Json>();
  Json row(String id) => rows.singleWhere((r) => r['id'] == id);

  test('전력비 구간은 HP 절반 여부와 독립이며 경계값을 포함한다', () {
    for (final (ally, enemy, band) in [
      (0, 1, 'below1'),
      (1, 1, '1to2'),
      (2, 1, '2to3'),
      (3, 1, 'atLeast3'),
      (3, 0, 'undefined'),
    ]) {
      expect(powerBand({'ally': ally, 'enemy': enemy}), band);
    }
  });

  test('첫 부상 후의 승리와 패배, 사망 동반 승리, 500라운드 미결 재현', () {
    for (final id in ['O00560', 'O06916', 'O03510', 'O11501', 'O00023']) {
      expect(evaluateOutcome(data, row(id)), results[id], reason: id);
    }
    final win = results['O00560']['all60'][2];
    expect(
      previous['results']['O00560']['all60']['runs'][2]['status'],
      'injury',
    );
    expect(win['status'], 'win');
    expect(win['rounds'], 2);
    expect(win['halfHp'], isTrue);
    expect(results['O06916']['all60'][0]['status'], 'lose');
    expect(results['O06916']['all60'][0]['rounds'], 11);
    expect(results['O03510']['all60'][0]['status'], 'win');
    expect(results['O03510']['all60'][0]['death'], isTrue);
    expect(results['O11501']['all60'][0]['status'], 'roundLimit');
    expect(results['O11501']['all60'][0]['rounds'], 500);
  });

  test('HP 지표 기록을 꺼도 승패와 소모 자원, 난수 진행이 같다', () {
    final r = row('O00560');
    final trial = OutcomeTrial(
      r,
      riskSetup(data['scenes'][r['scene']], r, Health.all60),
    );
    Json replay(bool track) => trial.sim.run(
      702239,
      retreatSeed: 802239,
      trace: true,
      measure: true,
      trackHalfHp: track,
    );
    final tracked = replay(true);
    expect(tracked.remove('halfHp'), true);
    expect(tracked, replay(false));
  });

  test('사전 도주와 미결을 승률에서 분리하고 기존 9건의 최종 승리 확인', () {
    expect(
      digest(results),
      'aab6b976c4e36924f00544a277a4764f83b4f0d10b9b46a3ad31fdd79e955141',
    );
    final s = outcomeSummary(data, previous, report, outcomePlanHash());
    final all = s['total/menu/all'];
    expect(all['n'] + s['total/retreated']['n'], 212000);
    expect(all['winRate'], 201026 / (201026 + 3262));
    expect(all['unresolved'], 1128);
    expect(s['total/previous/injury/all']['win'], 54769);
    expect(s['primary/all60/previousInjury/enemy/byOpening']['win'], 9);
    expect(s['primary/all60/opening/enemy/byOpening']['win'], 124);
    expect(s['total/ratio/atLeast3']['lose'], 183);
    expect(s['total/menu/candidate']['win'], 158692);
    for (final key in [
      'total/menu/all',
      'total/retreated',
      'total/menu/candidate',
    ]) {
      final a = s[key];
      expect(a['n'], a['decided'] + a['unresolved']);
    }
  });
}
