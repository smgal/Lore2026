import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/battle_bridge/cm2_battle_adapter.dart';
import 'package:lore2026_app/application/battle_bridge/encounter.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/ports/ui_host.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';

import '../flow/fake_hosts.dart';

class _Ui extends ScriptedUi implements AutoBattleConsole {
  _Ui(super.answer);
  final pauses = <bool>[];
  bool proceed = true;
  @override
  void beginAutoLog() {}
  @override
  void endAutoLog() {}
  @override
  Future<bool> readAutoLog({required bool canContinue}) async {
    pauses.add(canContinue);
    return proceed && canContinue;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final battle = HDCm2BattleAdapter();
  late Member hero;
  late _Ui ui;
  late int first;
  Object? stopAtManualMenu;
  int seedFor(bool success) => List.generate(
    1000,
    (i) => i,
  ).firstWhere((s) => (Random(s).nextInt(100) < 30) == success);
  setUp(() {
    first = 2;
    stopAtManualMenu = null;
    ui = _Ui((items) {
      if (items.contains('적과 교전한다')) return first;
      if (stopAtManualMenu != null && items.first.contains('전투 모드')) {
        throw stopAtManualMenu!;
      }
      final flee = items.indexWhere((line) => line.contains('도망'));
      if (flee > 0) return flee;
      return 1;
    });
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(HDGameSession().party.move),
      assets: DiskAssets(),
    );
    hero = rosterEp1['hercules']!.build()..level = 15;
    hero.hp = hero.maxHp;
    final world = LoreWorld.newGame(Episode.ep1, hero);
    world.give('weapon.long_sword');
    world.equip(0, 'weapon.long_sword');
    HDGameSession().party.world = world;
    battle
      ..init()
      ..seedOverride = seedFor(false)
      ..registerEnemy(1)
      ..overrideEnemy(1, 'level', 1)
      ..overrideEnemy(1, 'agility', 10);
  });
  tearDown(() {
    battle.init();
    battle.seedOverride = null;
    HDDevMode().enabled = false;
    HDHosts().reset();
  });
  Future<void> play() =>
      battle.start(HDBattleFlag.loseOk, isRandomEncounter: true);

  void prepareKnight(int enemy, int seed) {
    hero = Member(
      name: '슴갈',
      family: Family.fighter,
      classId: ClassId.knight,
      level: 5,
      abilities: List.filled(8, 17),
      skills: [45, 45, 45, 0, 45, 45],
      hp: 850,
      baseAc: 4,
      weapon: 'weapon.falchion',
      shield: 'shield.leather',
    );
    HDGameSession().party.world = LoreWorld.newGame(Episode.ep3, hero);
    battle
      ..init()
      ..seedOverride = seed
      ..registerEnemy(enemy);
  }

  test('T00017 시드 3에서 소환 뒤에만 예외를 알리고 51번째 턴에 직접 지휘한다', () async {
    // 혼자 싸우는 주인공에게는 도망 명령이 없어 수동 복귀까지 확인한다.
    stopAtManualMenu = Object();
    Future<void> run(bool dev) async {
      HDDevMode().enabled = dev;
      prepareKnight(29, 3);
      battle.overrideEnemy(1, 'level', 5);
      await expectLater(play(), throwsA(same(stopAtManualMenu)));
      expect(ui.pauses, [...List.filled(49, true), false]);
      expect(ui.menus.first, contains('자동으로 전투한다'));
      expect(ui.menus[1][1], '자동 전투 (이번 턴)');
      expect(ui.menus[1].join(), isNot(contains('도망')));
      expect(ui.plainLines, contains(contains('51번째 턴')));
      expect(battle.active!.enemies.last.key, 'dark_sorcerer');
    }

    await run(false);
    final original = battle.active!.enemies.map((e) => e.hp).toList();
    final lines = ui.plainLines;
    expect(lines.join(), isNot(contains('검증 예외')));
    ui.lines.clear();
    ui.pauses.clear();
    ui.menus.clear();
    await run(true);
    expect(battle.active!.enemies.map((e) => e.hp), original);
    final log = ui.plainLines;
    expect(log, contains(contains('개인합  아군 338.7 / 적 102.8 · 3.30배')));
    expect(log, contains(contains('예상 완주 승률')));
    expect(log, contains(contains('압도적 우세 · 자동 허용')));
    final summoned = log.indexWhere((s) => s.contains('생성시켰다'));
    expect(summoned, greaterThan(0));
    expect(log[summoned + 1], contains('소환 후 검증 예외 · 다크 소서러 물리 저항 100'));
    expect(log.where((s) => s.contains('검증 예외')), hasLength(1));
    // 개발자용 조우 문구 뒤의 실제 턴별 행동과 수동 복귀까지 같다.
    Iterable<String> turns(List<String> log) => log
        .skipWhile((s) => !s.contains('1번째 턴'))
        .where((s) => !s.contains('[개발]'));
    expect(turns(log), orderedEquals(turns(lines)));
  });

  test('T05225 시드 1에서 개전 시 물리 면역과 적 전력 0을 함께 표시한다', () async {
    HDDevMode().enabled = true;
    prepareKnight(5, 1);
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '도망간다']);
    expect(ui.plainLines, contains(contains('판정 보류 · 자동 불가')));
    expect(ui.plainLines, contains(contains('개인합  아군 0.0 / 적 0.0 · 판정 보류')));
    expect(ui.plainLines, contains(contains('검증 예외 · 다크 소서러 물리 저항 100')));
    expect(ui.plainLines.join(), isNot(contains('검증 후보')));
  });

  test('개인합 3배 미만에서도 우세 판정과 건강 조건이면 자동을 허용한다', () async {
    HDDevMode().enabled = true;
    prepareKnight(29, 3);
    battle
      ..registerEnemy(29)
      ..overrideEnemy(1, 'level', 5)
      ..overrideEnemy(2, 'level', 5);
    first = 3;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '자동으로 전투한다', '도망간다']);
    expect(ui.plainLines, contains(contains('우세 · 자동 허용')));
    expect(ui.plainLines, contains(contains('1.65배')));
  });

  test('등급 가안과 홀수 HP 경계', () {
    expect(gradeEncounter(5, 3), EncounterGrade.favorable);
    expect(gradeEncounter(10, 6), EncounterGrade.overwhelming);
    expect(gradeEncounter(10, 10), EncounterGrade.favorable);
    expect(gradeEncounter(10, 11), EncounterGrade.dangerous);
    expect(fitForAuto(40, 81, true), isFalse);
    expect(fitForAuto(41, 81, true), isTrue);
    expect(fitForAuto(81, 81, false), isFalse);
    expect(fitForAuto(20, 81, true, hpPercent: 25), isFalse);
    expect(fitForAuto(21, 81, true, hpPercent: 25), isTrue);
    expect(fitForAuto(1, 81, true, hpPercent: 0), isTrue);
    expect(fitForAuto(81, 81, false, hpPercent: 0), isFalse);
    expect(standsGround('skeleton_soldier'), isTrue);
    expect(standsGround('troll_berserker'), isTrue);
    expect(standsGround('orc'), isFalse);
  });
  test('도주하지 않는 스켈레톤이 섞이면 잔류하고 보내 주기 대신 도망을 고른다', () async {
    battle
      ..seedOverride = seedFor(true)
      ..registerEnemy(19)
      ..overrideEnemy(2, 'level', 1);
    hero.abilities[7] = 100;
    first = 3;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '자동으로 전투한다', '도망간다']);
    expect(ui.plainLines.join(), contains('첫 라운드에는 일행만'));
    expect(battle.lastOutcome, isNull);
  });

  test('다른 대원 한 명만 부상해도 자동 전투가 숨겨진다', () async {
    final world = HDGameSession().party.world;
    final ally = rosterEp1['hercules']!.build()
      ..level = 15
      ..hp = 1;
    expect(world.join(ally).isRefused, isFalse);
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '그냥 보내 준다']);
  });

  test('적 도주 성공 시 결과 한 줄만 남긴다', () async {
    battle.seedOverride = seedFor(true);
    await play();
    expect(ui.menus, isEmpty);
    expect(ui.plainLines.single, contains('오크'));
    expect(battle.lastOutcome, isNull);
  });
  test('절반 HP에서는 2번이 보내 주기이고 전투가 열리지 않는다', () async {
    hero.hp = hero.maxHp ~/ 2;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '그냥 보내 준다']);
    expect(battle.lastOutcome, isNull);
  });
  test('도주 실패 후 자동 전투는 개인 명령 없이 끝난다', () async {
    battle.overrideEnemy(1, 'hp', 1);
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '자동으로 전투한다', '그냥 보내 준다']);
    expect(ui.pauses.last, isFalse);
    expect(battle.lastOutcome, isNotNull);
    expect(ui.plainLines.join(), isNot(contains('[개발]')));
  });
  test('개전 물리 면역은 레벨상 우선권 조건에도 자동과 사전 도주를 허용하지 않는다', () async {
    HDDevMode().enabled = true;
    battle
      ..overrideEnemy(1, 'resistance', 101)
      ..overrideEnemy(1, 'accuracy', 0);
    hero.abilities[7] = 100;
    first = 2;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '도망간다']);
    expect(ui.plainLines, contains(contains('판정 보류 · 자동 불가')));
    expect(ui.plainLines, contains(contains('개인합  아군 0.0 / 적 0.0 · 판정 보류')));
    expect(ui.plainLines, contains(contains('검증 예외 · 오크 물리 저항 101')));
    expect(ui.plainLines.join(), isNot(contains('검증 후보')));
    expect(ui.plainLines.join(), isNot(contains('첫 라운드에는 일행만')));
  });
  test('개발자 모드에서도 부상 조건이 전력비보다 우선한다', () async {
    HDDevMode().enabled = true;
    hero.hp = hero.maxHp ~/ 2;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '그냥 보내 준다']);
    expect(ui.plainLines, contains(contains('자동 불가 (HP·행동 조건 미달)')));
    expect(ui.plainLines, contains(contains('예상 완주 승률')));
  });
  test('우선권 조건을 만족하지 않는 무리에서는 3번이 도망이고 부상 시 2번이다', () async {
    hero.abilities[7] = 100;
    battle.overrideEnemy(1, 'level', 15);
    first = 3;
    await play();
    expect(ui.menus.single.last, '도망간다');
    hero.hp = hero.maxHp ~/ 2;
    battle
      ..init()
      ..registerEnemy(1)
      ..overrideEnemy(1, 'level', 15);
    first = 2;
    await play();
    expect(ui.menus.last, ['', '적과 교전한다', '도망간다']);
  });
  test('혼성 무리의 최고 레벨이 높아도 전력이 충분하면 자동을 허용한다', () async {
    hero.abilities[7] = 100;
    battle
      ..registerEnemy(2)
      ..overrideEnemy(2, 'level', 16);
    first = 3;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '자동으로 전투한다', '도망간다']);
    expect(ui.plainLines.join(), isNot(contains('첫 라운드에는 일행만')));
  });
  test('HP 중단 기준을 25%로 설정하면 절반 HP에서도 자동 항목을 표시한다', () async {
    HDGameSession().party.world.options.autoStopHpPercent = 25;
    hero.hp = hero.maxHp ~/ 2;
    first = 3;
    await play();
    expect(ui.menus.single, ['', '적과 교전한다', '자동으로 전투한다', '그냥 보내 준다']);
  });
  test('이벤트 전투에서는 압도적 우세도 기존 메뉴를 사용한다', () async {
    HDDevMode().enabled = true;
    hero.abilities[7] = 100;
    await battle.start(HDBattleFlag.loseOk);
    expect(ui.menus.single, ['', '적과 교전한다', '도망간다']);
    expect(ui.plainLines.join(), isNot(contains('[개발]')));
  });
  test('Esc가 다음 라운드의 명령을 돌려준다', () async {
    ui.proceed = false;
    // 적만 행동하는 첫 턴을 보장해 한 방에 끝나는 전투를 피한다.
    battle
      ..overrideEnemy(1, 'level', 15)
      ..overrideEnemy(1, 'agility', 50);
    await play();
    expect(ui.pauses, [true]);
    expect(ui.menus.length, greaterThan(1));
    expect(ui.menus[1][1], '자동 전투 (이번 턴)');
  });
  test('적 선공 라운드에서 절반이 되면 자동 명령 전에 멈춘다', () async {
    hero
      ..hp = hero.maxHp ~/ 2 + 1
      ..poison = 1;
    battle
      ..overrideEnemy(1, 'level', 15)
      ..overrideEnemy(1, 'agility', 50);
    await play();
    expect(ui.pauses, [false]);
    expect(ui.plainLines.join(), contains('자동 전투를 중단'));
    expect(ui.menus.length, greaterThan(1));
  });
  test('긴 자동 기록은 입력 대기 없이 쌓이고 스크롤로 턴이 넘어가지 않는다', () async {
    final host = HDFlutterUiHost()..beginAutoLog();
    final input = HDInputDispatcher();
    for (var i = 0; i < 35; i++) {
      await host.addLog('line $i');
    }
    final next = host.readAutoLog(canContinue: true);
    expect(host.consoleLog.events.last, 'line 34');
    input.process(LogicalKeyboardKey.arrowUp);
    expect(host.consoleLog.events.last, 'line 33');
    input.process(LogicalKeyboardKey.pageUp);
    expect(host.readingAutoLog, isTrue);
    input.process(LogicalKeyboardKey.end);
    expect(host.consoleLog.events.last, 'line 34');
    input.process(LogicalKeyboardKey.enter);
    expect(await next, isTrue);
    final stop = host.readAutoLog(canContinue: true);
    input.process(LogicalKeyboardKey.escape);
    expect(await stop, isFalse);
    host.endAutoLog();
  });

  testWidgets('Enter 반복은 다음 턴까지 진행하고 중단·항복·정산 확인에서 멈춘다', (tester) async {
    HDInputDispatcher().registerGlobalHandler();
    final host = HDFlutterUiHost()..beginAutoLog();
    const key = LogicalKeyboardKey.enter;
    final first = host.readAutoLog(canContinue: true);
    await tester.sendKeyDownEvent(key);
    expect(await first, isTrue);
    final second = host.readAutoLog(canContinue: true);
    await tester.sendKeyRepeatEvent(key);
    expect(await second, isTrue);
    final last = host.readAutoLog(canContinue: false);
    await tester.sendKeyRepeatEvent(key);
    expect(host.readingAutoLog, isTrue);
    await tester.sendKeyUpEvent(key);
    await tester.sendKeyEvent(key);
    expect(await last, isFalse);
    host.endAutoLog();
  });
}
