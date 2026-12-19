import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/risk_v3.dart';
import 'package:lore_battle_simulator/settlement_v4.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';

import '../bin/risk.dart' show planHash;
import '../bin/sheet.dart' show read;

void main() {
  final v3 = read('sheets/risk-v3.json.gz');
  final data = read('sheets/risk-v4.json.gz');
  final report = read('sheets/risk-results-v4.json.gz');
  final rows = (data['rows'] as List).cast<Json>();
  final results = report['results'] as Json;

  test('통상 첫 라운드 승리에서 실제 부상과 예측 부상을 분리한다', () {
    final audit = auditQuickWins(v3, read('sheets/risk-results-v3.json.gz'));
    final counts = audit['counts'];
    expect(counts['rows'], 821);
    expect(counts['wins'], 2340);
    expect(counts['injured'], 376);
    expect(counts['recovered'], 1035);
    expect(counts['recovered/injured'], 154);
    expect(counts['stillRisky'], 1067);
    expect(counts['noOverlap'], 238);
    expect(audit['cases'].first['injury']['hp'], 59);
  });

  test('v4 계획과 27개 장면 재생성, v3와 분리한 평가 시드', () {
    const study = RiskStudy.v4;
    checkRisk(data, planHash(study), study: study);
    final rebuilt = freezeRisk(
      read('sheets/field-v2.json.gz'),
      {for (final id in v3['extra']) id as String: v3['scenes'][id]},
      planHash(study),
      study: study,
    );
    expect(digest(rebuilt), digest(data));
    expect(digest(data['scenes']), digest(v3['scenes']));
    expect(
      digest(data),
      'c3599a8a3277c8b6376b58f37881fd5ca556a1d46d02df51ee6ff57ee4250bf9',
    );
    expect(
      digest(results),
      '745f89541973f628b86274b1b3f2dcb25c70035d5a37dfa593382a940a555d8e',
    );
    expect(rows, hasLength(13500));
    expect(
      rows.first['seed'],
      greaterThan(v3['rows'].last['retreatSeed'] + repeats - 1),
    );
    expect(
      rows.first['retreatSeed'],
      greaterThan(rows.last['seed'] + repeats - 1),
    );
    expect(rows.last['retreatSeed'] + repeats, lessThanOrEqualTo(1000000));
  });

  test('동일 예측에서 승리한 부상만 차감하며 실제 부상 중단도 보존한다', () {
    for (final id in [
      'S00010',
      'S00319',
      'S00354',
      'S06351',
      'S12001',
      'S13500',
    ]) {
      final row = rows.singleWhere((r) => r['id'] == id);
      expect(evaluateRisk(data, row), results[id], reason: id);
      for (final h in conditions(row)) {
        final old = decisions(
          FieldTrial({
            ...row,
            'seed': 5,
            'retreatSeed': 7,
          }, riskSetup(data['scenes'][row['scene']], row, h)),
        );
        final trial = results[id][h.name];
        expect(trial['guarded'], old['guarded']);
        if (trial['candidate']) {
          expect(
            {...trial['preview'] as Json}..remove('winningInjuries'),
            old['preview'],
          );
        }
      }
    }
    final win = results['S00010']['all60'];
    expect(win['guarded'], isFalse);
    expect(win['settled'], isTrue);
    expect(win['preview']['winningInjuries'], 8);
    expect(win['runs'][0]['winningInjury']['hp'], 34);
    final stop = results['S00319']['one60'];
    expect(stop['preview']['riskCount'], 3);
    expect(stop['preview']['winningInjuries'], 2);
    expect(stop['settled'], isTrue);
    expect(stop['runs'][3]['status'], 'injury');
  });

  test('추가 허용분과 기존 허용분 합계, 승리 유지율과 중단 수', () {
    final s = riskSummary(data, report);
    var n = 0;
    for (final cohort in ['primary', 'extra']) {
      for (final h in Health.values) {
        final p = '$cohort/${h.name}';
        n += s['$p/all']['n'] as int;
        for (final group in [
          'valid',
          'menu',
          'opening/enemy',
          'opening/normal',
          'opening/party',
        ]) {
          final base = '$p/$group';
          for (final key in [
            'n',
            'win',
            'injuredWins',
            'injury',
            'surrender',
            'manual50',
            'lose',
          ]) {
            expect(
              s['$base/settled']?[key] ?? 0,
              (s['$base/guarded']?[key] ?? 0) + (s['$base/added']?[key] ?? 0),
              reason: '$base/$key',
            );
          }
        }
      }
    }
    expect(n, 212000);
    expect(s['primary/all60/valid/settled']['winRetention'], 12278 / 22516);
    expect(s['primary/all60/valid/added']['injuredWins'], 367);
    expect(s['primary/all60/valid/added']['injury'], 84);
    expect(s['primary/one60/opening/enemy/settled']['win'], 3184);
  });
}
