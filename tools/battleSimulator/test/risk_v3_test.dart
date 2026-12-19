import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/risk_v3.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';

import '../bin/risk.dart' show planHash;
import '../bin/sheet.dart' show read;

void main() {
  final data = read('sheets/risk-v3.json.gz');
  final report = read('sheets/risk-results-v3.json.gz');
  final results = report['results'] as Json;
  final rows = (data['rows'] as List).cast<Json>();
  Json find(String id) => rows.singleWhere((r) => r['id'] == id);
  BattleSetup setup(Json row, Health health) =>
      riskSetup(data['scenes'][row['scene']], row, health);

  test('사전 계획과 입력 재생성, v2 이후의 독립 시드 및 결과 고정', () {
    final field = read('sheets/field-v2.json.gz');
    checkRisk(data, planHash());
    final extra = {
      for (final id in (data['extra'] as List).cast<String>())
        id: data['scenes'][id],
    };
    expect(digest(freezeRisk(field, extra, planHash())), digest(data));
    expect(
      digest(data),
      '438fc3850bf7f544dc6bd5515a71b81f870a534d9ab234fcb6b151b718cac4f9',
    );
    expect(
      digest(results),
      '0804ff78af006a7869c3cc7726c32f71ae2ac696eea5078c6e3fc7989be381d4',
    );
    expect(rows, hasLength(6750));
    expect(
      rows.first['seed'],
      greaterThan(field['rows'].last['retreatSeed'] + repeats - 1),
    );
    expect(
      rows.first['retreatSeed'],
      greaterThan(rows.last['seed'] + repeats - 1),
    );
    expect(rows.last['retreatSeed'] + repeats, lessThanOrEqualTo(1000000));
  });

  test('5인 일행의 좌석별 50행, 1인 제외, 보조 일원과 다른 자원 보존', () {
    for (final scene in (data['scenes'] as Json).keys) {
      final group = rows.where((r) => r['scene'] == scene);
      if (scene == '3-49') {
        expect(group.every((r) => !r.containsKey('slot')), isTrue);
        expect(conditions(group.first), [Health.base, Health.all60]);
        continue;
      }
      for (var i = 0; i < 5; i++) {
        expect(group.where((r) => r['slot'] == i), hasLength(50));
      }
    }
    final row = find('R00290');
    final base = setup(row, Health.base);
    expect(base.party.last.isAssistant, isTrue);
    for (final h in conditions(row)) {
      final variant = setup(row, h);
      for (final (i, c) in base.party.indexed) {
        final changed =
            !c.isAssistant &&
            (h == Health.all60 || (h != Health.base && c.slot == row['slot']));
        expect(variant.party[i].toJson(), {
          ...c.toJson(),
          if (changed) 'hp': (c.maxHp * (h == Health.one51 ? .51 : .60)).ceil(),
        });
      }
    }
  });

  test('예측은 평가 시드와 독립이며 위험 1회까지 허용하고 2회부터 보류', () {
    for (final (id, n) in [('R00290', 1), ('R00025', 2)]) {
      final row = find(id);
      final trial = FieldTrial({
        ...row,
        'seed': 7,
        'retreatSeed': 8,
      }, setup(row, Health.one60));
      final prediction = decisions(trial);
      final preview = prediction['preview'];
      expect(preview, results[id]['one60']['preview']);
      expect(preview['firstSeed'], greaterThanOrEqualTo(1000000));
      expect(preview['rounds'], 2);
      expect(preview['riskCount'], n);
      expect(preview['firstHits'], {'4': n});
      expect(preview['margins'], hasLength(5));
      expect(preview['margins']['4'], n == 1 ? 21 : 14);
      expect(prediction['guarded'], n == 1);
    }
    expect(results['R00005']['all60']['preview']['rounds'], 1);
    expect(results['R05754']['base'].containsKey('preview'), isFalse);
  });

  test('허용 후 부상, 보류 후 승리, 개전 면역, 추가 세 장면을 재생', () {
    for (final id in [
      'R00290',
      'R00025',
      'R00005',
      'R05754',
      'R06001',
      'R06251',
      'R06501',
    ]) {
      expect(evaluateRisk(data, find(id)), results[id], reason: id);
    }
    final row = find('R00290');
    final trace = FieldTrial(row, setup(row, Health.one60)).run(2, trace: true);
    expect(trace['seed'], 301159);
    expect(trace['status'], 'injury');
    expect(trace['injury']['hp'], 81);
    expect(trace['injury']['slot'], 4);
    expect(trace['rounds'], 1);
  });

  test('사전 도주·면역 제외와 보완안의 허용 및 보류 합계 검증', () {
    final s = riskSummary(data, report);
    var n = 0;
    for (final cohort in ['primary', 'extra']) {
      for (final h in Health.values) {
        final p = '$cohort/${h.name}';
        final all = s['$p/all'];
        n += all['n'] as int;
        expect(s['$p/menu/all']['n'], all['n'] - all['retreated']);
        for (final k in ['n', 'win', 'injury', 'surrender']) {
          expect(
            s['$p/valid/candidate'][k] ?? 0,
            (s['$p/valid/guarded'][k] ?? 0) + (s['$p/valid/dropped'][k] ?? 0),
          );
        }
      }
    }
    expect(n, 106000);
    expect(s['primary/base/initial']['manual50'], 405);
    expect(s['primary/base/valid/all']['n'], 22735);
    expect(s['primary/one60/valid/guarded']['win'], 8563);
    expect(s['primary/all60/valid/guarded']['allowRate'], 4703 / 22735);
    expect(s['primary/all60/opening/normal/dropped']['firstRoundWins'], 2340);
  });
}
