import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/risk_v3.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';

import '../bin/risk.dart' show planHash;
import '../bin/sheet.dart' show read;

void main() {
  const study = RiskStudy.v5;
  final data = read('sheets/risk-v5.json.gz');
  final report = read('sheets/risk-results-v5.json.gz');
  final results = report['results'] as Json;
  final rows = (data['rows'] as List).cast<Json>();

  test('v5 계획과 조우표 고정, 새 편성 및 시드 분리', () {
    checkRisk(data, planHash(study), study: study);
    final previous = read('sheets/risk-v4.json.gz');
    final rebuilt = freezeRisk(
      read('sheets/field-v2.json.gz'),
      {
        for (final id in previous['extra'])
          id as String: previous['scenes'][id],
      },
      planHash(study),
      study: study,
    );
    expect(digest(rebuilt), digest(data));
    expect(digest(data['scenes']), digest(previous['scenes']));
    expect(
      digest(data),
      'c915766d73b131de8875f7acc676ec78da577a9532ce2b567ba18241ecbd2a2e',
    );
    expect(
      digest(results),
      'cd249a9271b0cda4371ddb85332937f9f8914962830e95e4fcfc01af912064fa',
    );
    expect(rows, hasLength(13500));
    expect(
      rows.first['seed'],
      greaterThan(previous['rows'].last['retreatSeed'] + repeats - 1),
    );
    expect(
      rows.first['retreatSeed'],
      greaterThan(rows.last['seed'] + repeats - 1),
    );
    expect(rows.last['retreatSeed'] + repeats, lessThanOrEqualTo(1000000));
  });

  test('선공별 허용은 적 선공의 v3 및 통상·아군 선공의 v4와 일치', () {
    final seen = <String>{};
    for (final row in rows) {
      for (final h in conditions(row)) {
        final trial = results[row['id']][h.name];
        final opening = trial['opening'] as String;
        final enemy = opening == 'enemy';
        expect(trial['byOpening'], enemy ? trial['guarded'] : trial['settled']);
        if (trial['settled'] && !trial['guarded'] && seen.add(opening)) {
          final setup = riskSetup(data['scenes'][row['scene']], row, h);
          final copy = FieldTrial({...row, 'seed': 1, 'retreatSeed': 2}, setup);
          final prediction = decisions(copy, study: study);
          expect(prediction['preview'], trial['preview']);
          expect(prediction['byOpening'], !enemy);
          expect(
            prediction['byOpening'],
            decisions(copy, study: enemy ? RiskStudy.v3 : RiskStudy.v4)[enemy
                ? 'guarded'
                : 'settled'],
          );
          expect(evaluateRisk(data, row), results[row['id']]);
        }
      }
    }
    expect(seen, {'enemy', 'normal', 'party'});
  });

  test('부상 동반 승리와 중단을 분리하고 기준 간 차이와 좌석별 합계를 검산', () {
    final s = riskSummary(data, report);
    int count(String group, String key) => s[group]?[key] ?? 0;
    var total = 0;
    for (final cohort in ['primary', 'extra']) {
      for (final h in Health.values) {
        final prefix = '$cohort/${h.name}';
        total += count('$prefix/all', 'n');
        for (final group in [
          'menu',
          'valid',
          'opening/enemy',
          'opening/normal',
          'opening/party',
        ]) {
          final base = '$prefix/$group';
          for (final key in [
            'n',
            'win',
            'cleanWins',
            'injuredWins',
            'injury',
            'surrender',
            'lose',
            'manual50',
          ]) {
            int value(String policy) => count('$base/$policy', key);
            expect(
              value('byOpening'),
              value('guarded') + value('gainedVsV3'),
              reason: '$base/$key',
            );
            expect(
              value('settled'),
              value('byOpening') + value('heldVsV4'),
              reason: '$base/$key',
            );
            if (group == 'valid' && (h == Health.one60 || h == Health.one51)) {
              var sum = 0;
              for (var i = 0; i < 5; i++) {
                sum += count('$prefix/slot/$i/byOpening', key);
              }
              expect(sum, value('byOpening'));
            }
          }
          for (final policy in [
            'candidate',
            'guarded',
            'settled',
            'byOpening',
          ]) {
            final k = '$base/$policy';
            expect(
              count(k, 'win'),
              count(k, 'cleanWins') + count(k, 'injuredWins'),
            );
          }
        }
      }
    }
    expect(total, 212000);
    expect(s['primary/all60/valid/byOpening']['winRetention'], 12434 / 22747);
    expect(count('primary/base/valid/heldVsV4', 'cleanWins'), 1061);
    expect(count('primary/one60/valid/heldVsV4', 'injury'), 55);
    expect(count('primary/all60/valid/gainedVsV3', 'injuredWins'), 382);
  });
}
