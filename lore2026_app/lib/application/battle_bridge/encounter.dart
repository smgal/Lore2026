import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'dart:math';

import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:lore_world_text/lore_world_text.dart' show josa;

enum EncounterGrade { overwhelming, favorable, dangerous }

/// 기존 레벨 비교. 사전 도주와 우선권 조건의 일부이며 이전 시트 재현에 사용한다.
EncounterGrade gradeEncounter(double partyLevel, int strongest) {
  if (strongest > partyLevel) return EncounterGrade.dangerous;
  if (strongest <= partyLevel * .6 && partyLevel - strongest >= 3) {
    return EncounterGrade.overwhelming;
  }
  return EncounterGrade.favorable;
}

bool fitForAuto(int hp, int maxHp, bool conscious, {int hpPercent = 50}) =>
    conscious && hp * 100 > maxHp * hpPercent.clamp(0, 100);

bool standsGround(String key) =>
    const {
      'zombie',
      'mummy',
      'rotten_corpse',
      'ghost',
      'phantom',
      'spirit',
      'death_skull',
      'death_knight',
      'major_mummy',
      'wraith',
      'great_lich',
      'vampire',
      'frenzied_sword',
    }.contains(key) ||
    key.startsWith('skeleton') ||
    key.endsWith('_revenant') ||
    key.contains('berserker') ||
    key.contains('golem');

int retreatPercent(int agility) => (agility * 3).clamp(5, 90);

String retreatLine(Random rng, String subject, String key, bool famous) {
  final who = josa(subject, '이/가');
  final topic = josa(subject, '은/는');
  final lines = [
    LoreMessages.text(
      "lore2026_app.lib.application.battle_bridge.encounter.message.b611fad25d6ce45c",
      "{arg0} 나타났으나 일행을 보자마자 달아났다.",
      {'arg0': who},
    ),
    LoreMessages.text(
      "lore2026_app.lib.application.battle_bridge.encounter.message.d0ac38e0bbd27255",
      "{arg0} 일행과 마주치자 황급히 자취를 감추었다.",
      {'arg0': topic},
    ),
    if (subject.endsWith('무리') || subject == '적들')
      LoreMessages.text(
        "lore2026_app.lib.application.battle_bridge.encounter.message.73f29be4fcb259be",
        "{arg0} 일행을 발견하고는 뿔뿔이 흩어졌다.",
        {'arg0': who},
      ),
    if (key.startsWith('orc') || key == 'bandit')
      LoreMessages.text(
        "lore2026_app.lib.application.battle_bridge.encounter.message.c9fb25330f9d63fe",
        "{arg0} 일행의 무장을 살피더니 슬그머니 길을 비켰다.",
        {'arg0': topic},
      ),
    if (key.startsWith('kobold') || key == 'goblin')
      LoreMessages.text(
        "lore2026_app.lib.application.battle_bridge.encounter.message.55a7b263da2e8353",
        "{arg0} 겁에 질려 비명을 지르며 달아났다.",
        {'arg0': who},
      ),
    if (key.endsWith('wolf'))
      LoreMessages.text(
        "lore2026_app.lib.application.battle_bridge.encounter.message.5e82b82d2ec6b199",
        "{arg0} 꼬리를 말고 달아났다.",
        {'arg0': who},
      ),
  ];
  if (famous && rng.nextBool()) {
    return LoreMessages.text(
      "lore2026_app.lib.application.battle_bridge.encounter.message.5856e3bac5909a4f",
      "{arg0} 일행의 기세에 눌려 감히 다가오지도 못했다.",
      {'arg0': topic},
    );
  }
  return lines[rng.nextInt(lines.length)];
}

String powerGradeLabel(PowerGrade grade) => switch (grade) {
  PowerGrade.inferior => '열세',
  PowerGrade.even => '대등',
  PowerGrade.favorable => '우세',
  PowerGrade.overwhelming => '압도적 우세',
  PowerGrade.unassessed => '판정 보류',
};
