import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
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
  final comparison = ratio == null
      ? '판정 보류'
      : LoreMessages.text(
          "lore2026_app.lib.application.dev.encounter_power.message.49017e5ae661ca6d",
          "{arg0}배",
          {'arg0': ratio.toStringAsFixed(2)},
        );
  final probability = assessment.winProbability;
  return [
    LoreMessages.text(
      "lore2026_app.lib.application.dev.encounter_power.message.e54e98fa9316969c",
      "[개발] {arg0} · 자동 {arg1}{arg2}",
      {
        'arg0': powerGradeLabel(assessment.grade),
        'arg1': autoAllowed ? "허용" : "불가",
        'arg2': healthy ? "" : " (HP·행동 조건 미달)",
      },
    ),
    LoreMessages.text(
      "lore2026_app.lib.application.dev.encounter_power.message.d6cf8ff803820aba",
      "개인합  아군 {arg0} / 적 {arg1} · {arg2}",
      {
        'arg0': power.allyScore.toStringAsFixed(1),
        'arg1': power.enemyScore.toStringAsFixed(1),
        'arg2': comparison,
      },
    ),
    if (immune != null)
      LoreMessages.text(
        "lore2026_app.lib.application.dev.encounter_power.message.69c446ec860eeb5e",
        "검증 예외 · {arg0} 물리 저항 {arg1}",
        {'arg0': enemyDisplayName(immune), 'arg1': immune.physicalResistance},
      )
    else if (probability != null)
      LoreMessages.text(
        "lore2026_app.lib.application.dev.encounter_power.message.22f37f19f72069c6",
        "예상 완주 승률 {arg0}",
        {
          'arg0': probability >= .999
              ? "99.9% 이상"
              : "${(probability * 100).toStringAsFixed(1)}%",
        },
      )
    else
      '예상 완주 승률 판정 보류',
  ];
}

String? summonedPowerException(EnemyView enemy) => _immune(enemy)
    ? LoreMessages.text(
        "lore2026_app.lib.application.dev.encounter_power.message.6440384621543e01",
        "[개발] 소환 후 검증 예외 · {arg0} 물리 저항 {arg1}",
        {'arg0': enemyDisplayName(enemy), 'arg1': enemy.physicalResistance},
      )
    : null;
