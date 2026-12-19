import 'dart:math';

import 'package:lore_world_text/lore_world_text.dart' show josa;

enum EncounterGrade { overwhelming, favorable, dangerous }

/// 밸런스 검증용 가안. 판정식이 바뀌어도 메뉴와 개전 처리는 유지한다.
EncounterGrade gradeEncounter(double partyLevel, int strongest) {
  if (strongest > partyLevel) return EncounterGrade.dangerous;
  if (strongest <= partyLevel * .6 && partyLevel - strongest >= 3) {
    return EncounterGrade.overwhelming;
  }
  return EncounterGrade.favorable;
}

bool fitForAuto(int hp, int maxHp, bool conscious) =>
    conscious && hp * 2 > maxHp;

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
