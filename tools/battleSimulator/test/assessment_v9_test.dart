import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart' show Json;
import 'package:test/test.dart';

import '../bin/sheet.dart' show read;

void main() {
  test('v8 요정과 바실리스크 고전력 패배를 보정하되 과거 전력비는 유지한다', () {
    final data = read('sheets/boundary-v8.json.gz');
    final row = (data['rows'] as List).cast<Json>().singleWhere(
      (r) => r['id'] == 3349,
    );
    final setup = BattleSetup.fromJson(row['setup']);
    final before = setup.toJson();
    final assessment = EncounterAssessment(setup, PowerOpening.enemy);
    expect(assessment.base.ratio, row['ratio']);
    expect(assessment.winProbability, closeTo(.91186, .0001));
    expect(assessment.grade, PowerGrade.favorable);
    expect(assessment.grantsPriority(legacyPriority: true), isFalse);
    expect(
      EncounterAssessment(setup, PowerOpening.party).winProbability!,
      greaterThan(assessment.winProbability!),
    );
    expect(setup.toJson(), before);
  });

  test('v9 새 필드 판정은 고정 결과와 동일한 경계와 조건을 사용한다', () {
    final data = read('sheets/assessment-v9.json.gz');
    final report = read('sheets/assessment-results-v9.json.gz');
    expect(report['sheet'], digest(data));
    final rows = (data['rows'] as List).cast<Json>();
    for (final id in [1, 8405, 16050]) {
      final row = rows.singleWhere((r) => r['id'] == id);
      final measured = report['results']['$id'] as Json;
      final assessment = EncounterAssessment(
        BattleSetup.fromJson(row['setup']),
        PowerOpening.values.byName(measured['ordinary']),
      );
      expect(assessment.winProbability, measured['probability']);
      expect(assessment.grade.name, measured['grade']);
      expect(
        assessment.mayAutoBattle,
        ['favorable', 'overwhelming'].contains(measured['grade']),
      );
      expect(
        assessment.grantsPriority(legacyPriority: measured['oldPriority']),
        measured['oldPriority'] && measured['grade'] == 'overwhelming',
      );
    }
  });
}
