import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:lore_battle_text/lore_battle_text.dart' show enemyDisplayName;

import '../battle_bridge/encounter.dart';

bool _immune(EnemyView enemy) => enemy.physicalResistance >= 100;

/// 실제 조우 판정에 사용한 입력과 결과를 개발자 메뉴에 표시한다.
List<String> encounterPowerLines(
  EncounterAssessment assessment, {
  required bool healthy,
  required bool autoAllowed,
}) {
  final power = assessment.base;
  final ratio = power.ratio;
  final immune = power.enemies.where(_immune).firstOrNull;
  final comparison = ratio == null ? '판정 보류' : '${ratio.toStringAsFixed(2)}배';
  final probability = assessment.winProbability;
  return [
    '[개발] ${powerGradeLabel(assessment.grade)} · 자동 ${autoAllowed ? "허용" : "불가"}'
        '${healthy ? "" : " (HP·행동 조건 미달)"}',
    '개인합  아군 ${power.allyScore.toStringAsFixed(1)} / '
        '적 ${power.enemyScore.toStringAsFixed(1)} · $comparison',
    if (immune != null)
      '검증 예외 · ${enemyDisplayName(immune)} 물리 저항 ${immune.physicalResistance}'
    else if (probability != null)
      '예상 완주 승률 ${probability >= .999 ? "99.9% 이상" : "${(probability * 100).toStringAsFixed(1)}%"}'
    else
      '예상 완주 승률 판정 보류',
  ];
}

String? summonedPowerException(EnemyView enemy) => _immune(enemy)
    ? '[개발] 소환 후 검증 예외 · ${enemyDisplayName(enemy)} 물리 저항 ${enemy.physicalResistance}'
    : null;
