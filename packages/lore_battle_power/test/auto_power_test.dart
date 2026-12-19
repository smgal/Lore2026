import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:test/test.dart';

CombatantSnapshot mage({int slot = 0, int hp = 100, int mp = 100}) =>
    CombatantSnapshot(
      slot: slot,
      name: 'Mage',
      family: Family.mage,
      classId: ClassId.mage,
      skills: const [10, 0, 0, 0, 0, 0],
      hp: hp,
      maxHp: 100,
      mp: mp,
      maxMp: 100,
      accuracy: 20,
    );

AutoPower estimate(List<CombatantSnapshot> party, {int seed = 1}) => AutoPower(
  BattleSetup(party: party, enemyKeys: ['dark_sorcerer'], seed: seed),
);

void main() {
  test('완주 승률 등급 경계와 면역 예외', () {
    expect(EncounterAssessment.gradeForProbability(.249), PowerGrade.inferior);
    expect(EncounterAssessment.gradeForProbability(.25), PowerGrade.even);
    expect(EncounterAssessment.gradeForProbability(.749), PowerGrade.even);
    expect(EncounterAssessment.gradeForProbability(.75), PowerGrade.favorable);
    expect(EncounterAssessment.gradeForProbability(.989), PowerGrade.favorable);
    expect(
      EncounterAssessment.gradeForProbability(.99),
      PowerGrade.overwhelming,
    );
    expect(
      EncounterAssessment.gradeForProbability(null),
      PowerGrade.unassessed,
    );
    final immune = EncounterAssessment(
      BattleSetup(party: [mage()], enemyKeys: ['dark_sorcerer'], seed: 1),
      PowerOpening.normal,
    );
    expect(immune.immune, isTrue);
    expect(immune.winProbability, isNull);
    expect(immune.mayAutoBattle, isFalse);
    expect(immune.grantsPriority(legacyPriority: true), isFalse);
  });

  test('개인별 현재 HP로 계산하고 보조 일원은 제외한다', () {
    final power = estimate([
      mage(),
      mage(slot: 1, hp: 25),
      mage(slot: assistantSeat),
    ]);
    expect(power.allies, hasLength(2));
    expect(power.allyScore, closeTo(estimate([mage()]).allyScore * 1.5, 1e-9));
    expect(power.enemyScore, 0);
    expect(power.ratio, isNull);
  });

  test('물리 면역 적에게 자동 마법은 MP 여유만큼만 기여하며 시드에 무관하다', () {
    expect(estimate([mage(mp: 10)]).allyScore, 0);
    expect(estimate([mage(mp: 11)]).allies.single.attack, 10);
    expect(estimate([mage(mp: 12)]).allies.single.attack, 20);
    expect(estimate([mage(mp: 13)]).allies.single.attack, 30);
    expect(
      estimate([mage()], seed: 99).allyScore,
      estimate([mage()]).allyScore,
    );
  });

  test('사거리와 화살을 반영하고 전투 입력은 바꾸지 않는다', () {
    const archer = CombatantSnapshot(
      slot: 0,
      name: 'Archer',
      hp: 200,
      maxHp: 200,
      strength: 17,
      accuracy: 17,
      weaponKey: 'bow',
      weaponKind: WeaponKind.shoot,
      weaponPower: 45,
      skills: [0, 0, 0, 50, 0, 0],
    );
    const setup = BattleSetup(
      party: [archer],
      enemyKeys: ['orc_warrior'],
      seed: 2,
      arrows: 1,
      enemyOverrides: {0: EnemyOverride(distanceCells: 2)},
    );
    final before = setup.toJson();
    final power = AutoPower(setup);
    expect(power.enemies.single.distanceCells, 2);
    expect(power.allies.single.attack, greaterThan(0));
    expect(
      power.allies.single.attack,
      expectedMemberDamage(archer, power.enemies.single, 0) / 3,
    );
    expect(setup.toJson(), before);
  });
}
