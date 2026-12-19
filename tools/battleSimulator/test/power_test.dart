import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:lore_battle_simulator/evaluation.dart';
import 'package:lore_battle_simulator/power.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';
import '../bin/sheet.dart' show read;

void main() {
  test('상한 라운드에 종료하면 정산 우선, 다음 라운드부터 수동 또는 도주 가능한 무승부', () {
    for (final status in ['win', 'lose', 'injury', 'surrender']) {
      expect(stopAt(status, 50, 50, canEscape: true, allowDraw: true), status);
    }
    expect(stopAt('win', 51, 50, canEscape: true), 'manual');
    expect(stopAt('win', 51, 50, canEscape: false, allowDraw: true), 'manual');
    expect(stopAt('win', 51, 50, canEscape: true, allowDraw: true), 'draw');
    expect(stopAt('roundLimit', 50, 50, canEscape: false), 'manual');
    expect(stopAt('exception', 60, 50, canEscape: true), 'exception');
  });
  test('개전과 소환 시드의 예외를 각각 제외하고 집계 원본을 유지', () {
    final outcomes = {
      'statuses': ['win', 'roundLimit', 'injury', 'win'],
    };
    final audit = <String, dynamic>{
      'initial': [],
      'summons': {
        '2': ['x'],
        '4': ['x'],
      },
      'rounds': [50, 500, 51, 3],
    };
    final a = classify(outcomes, audit, [1, 2, 3, 4]);
    expect(a['n'], 2);
    expect(a['excluded']['summoned'], [2, 4]);
    expect(a['over']['50'], {'injury': 1});
    final b = classify(
      outcomes,
      {
        ...audit,
        'initial': ['x'],
      },
      [1, 2, 3, 4],
    );
    expect(b['n'], 0);
    expect(b['excluded']['initial'], [1, 2, 3, 4]);
    expect(outcomes['statuses'], hasLength(4));
  });
  test('무기 기술, 화살과 방패, 저항 반영 및 동일 편성 중복 배율 방지', () {
    const c = CombatantSnapshot(
      slot: 0,
      name: 'A',
      level: 5,
      hp: 500,
      maxHp: 500,
      accuracy: 17,
      strength: 17,
      weaponKind: WeaponKind.shoot,
      weaponKey: 'bow',
      weaponPower: 55,
      skills: [0, 0, 0, 70, 80, 0],
    );
    Json evaluate({int arrows = 10, int resistance = 0, int shield = 0}) =>
        powers(
          BattleSetup(
            party: [
              CombatantSnapshot.fromJson({
                ...c.toJson(),
                'shieldPower': shield,
              }),
            ],
            enemyKeys: ['orc_warrior'],
            arrows: arrows,
            seed: 1,
            enemyOverrides: {0: EnemyOverride(physicalResistance: resistance)},
          ),
        );
    final base = evaluate();
    expect(evaluate(arrows: 0)['autoTeam']['ally'], 0);
    expect(evaluate(arrows: 0)['basic'], base['basic']);
    expect(evaluate(resistance: 100)['autoTeam']['ally'], 0);
    expect(
      evaluate(shield: 5)['autoTeam']['enemy'],
      lessThan(base['autoTeam']['enemy']),
    );
    const u = (attack: 25.0, life: 100.0);
    expect(team([u, u]), 100);
    expect(individual([u, u]), 100);
  });
  test('동점 순위와 승패 표본 가중치', () {
    Json row(double x, int w) => {
      'powers': {
        'size': {'share': x},
      },
      'safety': {'n': 10, 'wins': w},
    };
    expect(auc([row(.5, 0), row(.5, 10)], 'size', 'safety'), .5);
    expect(auc([row(.6, 10), row(.4, 0)], 'size', 'safety'), 1);
    expect(auc([row(.6, 10)], 'size', 'safety'), isNull);
  });
  test('고정한 3차 결과의 입력, 공용 자동 개인합 및 표본 수 검증', () {
    final sheet = Sheet(read('sheets/v1.json'));
    final report = read('sheets/power-v1.json.gz');
    final audit = read('sheets/audit-v1.json.gz');
    expect(report['sheet'], sheet.hash);
    expect(report['baseline'], audit['baselineHash']);
    expect(report['rows'], hasLength(sheet.rows.length));
    for (final r in report['rows']) {
      final s = sheet.input(sheet.rows[r['id']]!);
      expect(r['split'], partition(s));
      final power = AutoPower(s);
      final expected = r['powers']['autoIndividual'];
      expect(power.allyScore, expected['ally'], reason: r['id']);
      expect(power.enemyScore, expected['enemy'], reason: r['id']);
      for (final mode in modes) {
        final z = r[mode];
        final excluded = (z['excluded'] as Json).values
            .expand((e) => (e as List).cast<int>())
            .toList();
        expect(excluded.toSet(), hasLength(excluded.length));
        expect(z['n'] + excluded.length, sheet.seeds.length);
      }
    }
    final match = report['summary']['matched'];
    expect(match['autoIndividual']['allowed'], match['grade']['allowed']);
    expect(
      report['summary']['safety']['excluded'].keys,
      unorderedEquals(['initial', 'summoned']),
    );
  });
}
