import 'package:flutter_test/flutter_test.dart';
import 'package:lore_battle/lore_battle.dart';
import 'package:lore2026_app/application/battle_bridge/battle_runner.dart';
import 'package:lore2026_app/application/ports/ui_host.dart';

import '../flow/fake_hosts.dart';

class _Console extends ScriptedUi implements AutoBattleConsole {
  _Console()
    : super((menu) => menu.contains('놓아 준다') ? menu.indexOf('놓아 준다') : 0);

  final pauses = <bool>[];
  bool reading = false;
  @override
  void beginAutoLog() => reading = true;
  @override
  void endAutoLog() => reading = false;
  @override
  Future<bool> readAutoLog({required bool canContinue}) async {
    pauses.add(canContinue);
    return canContinue;
  }
}

// 적은 행동할 때마다 독으로 HP 50을 잃는다. 물리 공격으로는 피해를 줄 수 없다.
BattleSetup _duel({
  int enemyHp = 2550,
  int hp = 200,
  bool enemyFirst = false,
  bool partyFirst = false,
}) => BattleSetup(
  party: [
    CombatantSnapshot(
      slot: 0,
      name: '궁수',
      hp: hp,
      maxHp: hp,
      poison: 1,
      weaponKind: WeaponKind.shoot,
      weaponKey: 'bow',
    ),
  ],
  arrows: 60,
  enemyKeys: ['orc_warrior'],
  enemyOverrides: {
    0: EnemyOverride(
      hp: enemyHp,
      level: 1,
      endurance: 1,
      poison: 1,
      accuracyPhysical: 0,
      physicalResistance: 100,
    ),
  },
  seed: 1,
  isRandomEncounter: true,
  canEscape: false,
  enemyActsFirst: enemyFirst,
  partyActsFirst: partyFirst,
);

void main() {
  late _Console ui;
  late HDBattleRunner runner;
  setUp(() {
    ui = _Console();
    runner = HDBattleRunner(ui, automatic: true);
  });

  test('주인공의 첫 메뉴는 한 턴만 자동으로 실행하고 다음 턴에 개인 명령을 받는다', () async {
    var menus = 0;
    final scripted = ScriptedUi((items) {
      menus++;
      if (menus == 1) return 1;
      return items.indexWhere((item) => item.contains('버팀'));
    });
    final outcome = await HDBattleRunner(scripted).run(
      const BattleSetup(
        party: [
          CombatantSnapshot(
            slot: 0,
            name: '주인공',
            hp: 200,
            maxHp: 200,
            weaponKind: WeaponKind.shoot,
            weaponKey: 'bow',
          ),
          CombatantSnapshot(
            slot: 1,
            name: '동료',
            hp: 200,
            maxHp: 200,
            weaponKind: WeaponKind.shoot,
            weaponKey: 'bow',
          ),
        ],
        arrows: 10,
        enemyKeys: ['orc_warrior'],
        enemyOverrides: {
          0: EnemyOverride(
            hp: 100,
            poison: 1,
            accuracyPhysical: 0,
            physicalResistance: 100,
          ),
        },
        seed: 1,
      ),
    );
    expect(scripted.menus, hasLength(3));
    final [heroFirst, heroSecond, companion] = scripted.menus;
    expect(heroFirst[1], '자동 전투 (이번 턴)');
    expect(heroSecond, heroFirst);
    expect(heroFirst.join(), isNot(contains('도망')));
    expect(companion.first, contains('동료'));
    expect(companion.join(), contains('도망을 시도함'));
    expect(companion.join(), isNot(contains('자동 전투')));
    expect(outcome.resultCode, BattleResultCode.win);
    expect(outcome.arrowsUsed, 2);
  });

  for (final enemyFirst in [true, false]) {
    test(
      '${enemyFirst ? "적" : "일행"} 전용 첫 턴 포함 50라운드 뒤 도주 불가 전투를 직접 마친다',
      () async {
        final outcome = await runner.run(
          _duel(
            enemyFirst: enemyFirst,
            partyFirst: !enemyFirst,
            enemyHp: enemyFirst ? 2550 : 2500,
          ),
        );
        expect(ui.pauses, [...List.filled(49, true), false]);
        expect(ui.reading, isFalse);
        expect(ui.plainLines, contains(contains('50라운드가 끝났습니다')));
        expect(ui.plainLines, contains(contains('51번째 턴')));
        expect(ui.menus.single.join(), isNot(contains('도망')));
        expect(ui.menus.single[1], '자동 전투 (이번 턴)');
        expect(outcome.resultCode, BattleResultCode.win);
        expect(outcome.arrowsUsed, enemyFirst ? 49 : 50);
        expect(outcome.combatants.single.hp, 150);
      },
    );
  }

  test('50라운드에 부상하면 라운드 제한보다 부상 이유를 먼저 알린다', () async {
    await runner.run(_duel(hp: 100));
    expect(ui.menus, hasLength(1));
    expect(ui.plainLines, contains(contains('궁수 (50/100)')));
    expect(ui.plainLines.join(), isNot(contains('50라운드가 끝났습니다')));
  });

  test('25% HP 기준에서는 절반 HP에 도달해도 라운드 제한으로만 중단한다', () async {
    await HDBattleRunner(
      ui,
      automatic: true,
      autoStopHpPercent: 25,
    ).run(_duel(hp: 100));
    expect(ui.plainLines, contains(contains('50라운드가 끝났습니다')));
    expect(ui.plainLines.join(), isNot(contains('생명력이 절반 이하')));
  });

  test('50라운드 승리 정산은 한 번만 하고 수동 명령을 묻지 않는다', () async {
    final outcome = await runner.run(_duel(enemyHp: 2500));
    expect(outcome.resultCode, BattleResultCode.win);
    expect(ui.pauses, [...List.filled(49, true), false]);
    expect(ui.menus, isEmpty);
    expect(ui.plainLines.where((s) => s.contains('금을 얻었다')), hasLength(1));
    expect(ui.plainLines.join(), isNot(contains('직접 지휘')));
  });

  test('50라운드에 처음으로 적의 공격이 명중해 패하면 패배 정산만 한다', () async {
    final outcome = await runner.run(
      const BattleSetup(
        party: [CombatantSnapshot(slot: 0, name: '기사', hp: 100, maxHp: 100)],
        enemyKeys: ['orc_warrior'],
        enemyOverrides: {
          0: EnemyOverride(
            hp: 3000,
            accuracyPhysical: 1,
            strength: 500,
            physicalResistance: 100,
          ),
        },
        isRandomEncounter: true,
        seed: 151,
      ),
    );
    expect(ui.pauses, [...List.filled(49, true), false]);
    expect(ui.menus, isEmpty);
    expect(outcome.resultCode, BattleResultCode.lose);
    expect(ui.plainLines.where((s) => s.contains('패했다')), hasLength(1));
    expect(ui.plainLines.join(), isNot(contains('직접 지휘')));
  });

  test('항복은 자동으로 답하지 않고 직접 놓아 준다', () async {
    final outcome = await runner.run(
      const BattleSetup(
        party: [
          CombatantSnapshot(
            slot: 0,
            name: '기사',
            hp: 100,
            maxHp: 100,
            level: 20,
          ),
        ],
        enemyKeys: ['orc_warrior'],
        enemyOverrides: {
          0: EnemyOverride(
            hp: 1,
            accuracyPhysical: 0,
            strength: 500,
            physicalResistance: 100,
          ),
        },
        isRandomEncounter: true,
        seed: 2,
      ),
    );
    expect(ui.pauses, [false]);
    expect(ui.menus.single.first, contains('항복'));
    expect(outcome.mercyGained, greaterThan(0));
  });
}
