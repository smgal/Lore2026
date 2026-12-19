import 'dart:convert';
import 'dart:io';

import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/simulator.dart';
import 'package:test/test.dart';
import '../tool/generate.dart' show bindings;

Json read(String name) =>
    jsonDecode(File('examples/$name.json').readAsStringSync());
final scene = read('3-12');
final base = BattleSetup.fromJson(scene['setup']);

Simulator sim({
  int size = 1,
  int n = 1,
  Json hero = const {},
  Json enemy = const {},
  Json policy = const {},
  String opening = 'normal',
  bool assistant = false,
  String key = 'orc_warrior',
}) {
  return Simulator(
    BattleSetup.fromJson({
      ...base.toJson(),
      'party': [
        for (final c in base.party.take(size))
          {...c.toJson(), if (c.slot == 0) ...hero},
        if (assistant) {...base.party.last.toJson(), 'slot': 5, 'hp': 1},
      ],
      'arrows': 30,
      'enemyKeys': List.filled(n, key),
      'enemyOverrides': {'0': enemy},
    }),
    Policy({'opening': opening, ...policy}),
  );
}

void main() {
  test('앱의 조우식과 엔진 이벤트 바인딩 최신 상태', () {
    expect(
      File('lib/bindings.g.dart').readAsStringSync().replaceAll('\r\n', '\n'),
      bindings(),
    );
  });
  test('장면별 실제 레벨과 12개 편성 표본', () {
    expect(
      BattleSetup.fromJson(read('3-10')['setup']).party.map((c) => c.level),
      [3, 5, 3, 3, 4],
    );
    expect(base.party.map((c) => c.level), everyElement(5));
    final cases = experiments(scene, read('orcs'));
    expect(cases, hasLength(12));
    for (final s in cases.values) {
      final counts = s.batch(1, 20)['counts'] as Map<String, int>;
      expect(counts.values.reduce((a, b) => a + b), 20);
      expect(
        counts.keys,
        everyElement(isIn(['win', 'lose', 'injury', 'surrender'])),
      );
    }
  });
  test('50% 경계 및 보조 일원 제외', () {
    expect(
      [
        for (final hp in [50, 51]) fitForAuto(hp, 100, true),
      ],
      [false, true],
    );
    expect(
      [
        for (final hp in [40, 41]) fitForAuto(hp, 81, true),
      ],
      [false, true],
    );
    expect(fitForAuto(100, 100, false), isFalse);
    expect(sim(assistant: true).run(1)['status'], 'win');
    expect(sim(hero: {'hp': 425}).run(1)['status'], 'unavailable');
  });
  test('적 선공 직후 부상, 자동 명령 전에 중단', () {
    final r = sim(
      n: 8,
      opening: 'enemy',
      hero: {'hp': 426},
    ).run(1, trace: true);
    expect(r['status'], 'injury');
    expect(r['rounds'], 1);
    expect(r['steps'], greaterThan(r['injury']['step']));
    expect((r['log'] as List).where((e) => e['command'] != null), isEmpty);
  });
  test('같은 라운드의 승리가 부상보다 우선', () {
    final r = sim(
      hero: {'hp': 426},
      enemy: {'hp': 80, 'agility': 24},
    ).run(1, trace: true);
    expect(r['injury']['round'], 1);
    expect(r['status'], 'win');
    expect(r['final']['outcome']['goldGained'], greaterThan(0));
  });
  test('민첩성 동점, 아군 단독 첫 턴, 상한', () {
    expect(
      sim(opening: 'current', enemy: {'agility': 17}).opening,
      Opening.enemy,
    );
    final r = sim(
      n: 8,
      opening: 'party',
      policy: {'maxRounds': 1},
    ).run(1, trace: true);
    expect(r['status'], 'roundLimit');
    expect(r['final']['party'][0]['hp'], 850);
    expect(
      (r['log'] as List)
          .where((e) => e['command'] != null)
          .single['command']['action'],
      'autoBattle',
    );
    expect(sim(policy: {'maxSteps': 1}).run(1)['status'], 'stepLimit');
  });
  test('항복 중단과 명시적 응답, 포섭 불가', () {
    Json run(Json policy, {bool assistant = false}) => sim(
      size: 3,
      opening: 'enemy',
      enemy: {'hp': 80},
      policy: policy,
      assistant: assistant,
    ).run(2, trace: true);
    expect(run({})['status'], 'surrender');
    final r = run({'mode': 'finish', 'response': 'release'});
    expect(r['surrenders'], 1);
    expect(r['final']['outcome']['mercyGained'], 1);
    expect(
      run({'mode': 'finish', 'response': 'recruit'}, assistant: true)['status'],
      'unsupported',
    );
  });
  test('열세 강제 자동, 사전 도주와 보내 주기', () {
    expect(sim(key: 'troll_hunter').run(1)['status'], 'unavailable');
    final forced = sim(key: 'troll_hunter', policy: {'force': true});
    expect(forced.start['menuAuto'], false);
    expect(forced.run(1)['status'], isNot('unavailable'));
    final weak = sim(
      opening: 'current',
      enemy: {'level': 1, 'agility': 17},
      policy: {'release': true},
    );
    expect(
      weak.batch(1, 20)['counts'].keys,
      unorderedEquals(['retreated', 'released']),
    );
    expect(
      sim(opening: 'current', key: 'zombie', enemy: {'level': 1}).retreat,
      0,
    );
  });
  test('실행 순서를 뒤집어도 HP, MP, 화살, 이벤트가 동일', () {
    final s = sim(
      size: 5,
      n: 8,
      hero: {
        'weaponKey': 'bow',
        'weaponKind': 'shoot',
        'skills': List.filled(6, 90),
      },
    );
    final first = s.run(1, trace: true);
    final second = s.run(2, trace: true);
    expect(first['final']['arrows'], lessThan(30));
    expect(first['final']['party'][3]['mp'], lessThan(base.party[3].mp));
    expect(s.run(2, trace: true), second);
    expect(s.run(1, trace: true), first);
    expect(s.setup.arrows, 30);
  });
  test('같은 시드로 다시 시작한 완주 실험은 부상 뒤에도 진행', () {
    final safety = sim(n: 8).run(1, trace: true);
    final full = sim(
      n: 8,
      policy: {'mode': 'finish', 'response': 'kill'},
    ).run(1, trace: true);
    expect(safety['status'], 'injury');
    expect(full['injury'], safety['injury']);
    expect(full['setup'], safety['setup']);
    expect(full['steps'], greaterThan(safety['steps']));
    expect(full['status'], isIn(['win', 'lose']));
  });
  test('혼성 편성과 개별 거리 및 덮어쓰기', () {
    final s = experiments(read('3-10'), read('mixed')).values.single.setup;
    expect(s.enemyKeys, ['orc_warrior', 'orc_warrior', 'orc_magic_user']);
    expect(s.enemyOverrides[0]!.level, isNull);
    expect(s.enemyOverrides[2]!.level, 6);
    expect(s.enemyOverrides[2]!.distanceCells, 2);
  });
  test('입력 오류는 일괄 실행 전에 거부', () {
    expect(() => sim(key: 'invalid'), throwsFormatException);
    expect(() => sim(n: 9), throwsFormatException);
    expect(() => sim(enemy: {'distanceCells': 4}), throwsFormatException);
    expect(() => Policy({'mode': 'finish'}), throwsFormatException);
    expect(
      () => Policy({'opening': 'enemy', 'partyActsFirst': true}),
      throwsFormatException,
    );
    expect(
      () => Simulator(
        BattleSetup(
          party: [base.party.first, base.party.first],
          enemyKeys: ['orc_warrior'],
          seed: 1,
          isRandomEncounter: true,
        ),
        Policy({}),
      ),
      throwsFormatException,
    );
  });
}
