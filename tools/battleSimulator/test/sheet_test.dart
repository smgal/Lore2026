import 'dart:convert';

import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';
import '../bin/sheet.dart' show read;

void main() {
  late Sheet sheet;
  late Json baseline;
  setUpAll(() {
    sheet = Sheet(read('sheets/v1.json'));
    baseline = read('sheets/baseline.json.gz');
  });
  test('고정 입력, 모든 조건과 시드의 표본 대조', () {
    expect(
      sheet.hash,
      'd9437c1c3092e24b986b711a96e7b9d98978eae57b07d3565cb196978113cf7e',
    );
    expect(baseline['hash'], sheet.hash);
    expect(sheet.seeds, List.generate(20, (i) => i + 1));
    final results = baseline['results'] as Json;
    expect(results.keys, sheet.rows.keys);
    expect(results, hasLength(6515));
    for (final row in results.values) {
      for (final mode in modes) {
        final r = row[mode];
        final counts = <String, int>{};
        for (final status in r['statuses']) {
          counts[status] = (counts[status] ?? 0) + 1;
        }
        expect(counts, r['counts']);
        expect(r['statuses'], hasLength(sheet.seeds.length));
        expect(r['signatures'], hasLength(sheet.seeds.length));
      }
    }
  });
  test('교차 조합 누락, 중복 및 전 편 기본 적 누락 확인', () {
    final cross = <String>{};
    final species = <String>{};
    for (final r in sheet.rows.values) {
      if (r['group'] == '교차') {
        final key = [
          for (final k in [
            'size',
            'level',
            'mix',
            'variable',
            'species',
            'count',
            'enemyLevel',
          ])
            r[k],
        ].join('/');
        expect(cross.add(key), isTrue);
      }
      if (r['group'] == '종별') {
        final setup = sheet.input(r);
        species.add(
          '${setup.episode}/${setup.enemyKeys.single}/${r["variable"]}/${r["size"]}',
        );
      }
    }
    expect(cross, hasLength(9 * 2 * 8 * 2 * 8 * 2));
    for (final c in catalogue()) {
      for (final label in ['원본', '동일 30']) {
        for (final n in [1, 5]) {
          expect(
            species.contains('${c["episode"]}/${c["key"]}/$label/$n'),
            isTrue,
          );
        }
      }
    }
  });
  test('승패가 그대로여도 다른 시드별 지표를 검출하고 다른 시트 비교는 거부', () {
    final before = <String, dynamic>{
      ...baseline,
      'results': {'T00001': baseline['results']['T00001']},
    };
    final after = jsonDecode(jsonEncode(before)) as Json;
    expect(compareReports(before, after)['changed'], isEmpty);
    after['results']['T00001']['finish']['signatures'][2] = 'modified';
    final delta = compareReports(before, after)['changed']['T00001']['finish'];
    expect(delta['changedSeeds'], [3]);
    expect(delta['winDelta'], 0);
    expect(delta['statusChanges'], isEmpty);
    after['hash'] = 'other';
    expect(() => compareReports(before, after), throwsFormatException);
  });
  test('교착 사례의 상한과 개별 재생 지표가 일치한다', () {
    final sim = Simulator(
      sheet.input(sheet.rows['T00017']!),
      sheet.policy('finish'),
    );
    final r = sim.run(3, measure: true);
    expect(r['status'], 'roundLimit');
    expect(r['rounds'], 500);
    expect(
      digest(r).substring(0, 16),
      baseline['results']['T00017']['finish']['signatures'][2],
    );
  });
}
