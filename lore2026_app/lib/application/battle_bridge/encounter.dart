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
    '$who 나타났으나 일행을 보자마자 달아났다.',
    '$topic 일행과 마주치자 황급히 자취를 감추었다.',
    if (subject.endsWith('무리') || subject == '적들') '$who 일행을 발견하고는 뿔뿔이 흩어졌다.',
    if (key.startsWith('orc') || key == 'bandit')
      '$topic 일행의 무장을 살피더니 슬그머니 길을 비켰다.',
    if (key.startsWith('kobold') || key == 'goblin') '$who 겁에 질려 비명을 지르며 달아났다.',
    if (key.endsWith('wolf')) '$who 꼬리를 말고 달아났다.',
  ];
  if (famous && rng.nextBool()) {
    return '$topic 일행의 기세에 눌려 감히 다가오지도 못했다.';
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
