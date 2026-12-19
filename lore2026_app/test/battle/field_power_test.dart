import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore_battle/lore_battle.dart';
import 'package:lore2026_app/application/battle_bridge/battle_runner.dart';
import 'package:lore2026_app/application/battle_bridge/cm2_battle_adapter.dart';
import 'package:lore2026_app/application/battle_bridge/lore_bridge.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:lore2026_app/application/dev/dev_scenes.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';

import '../flow/fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('R00001 전원 60% 시드 300001에서 부상한 라운드에 승리하면 수동 전환하지 않는다', () async {
    final book = DevSceneBook.parse(
      File('assets/dev/ep1.json').readAsStringSync(),
    );
    final world = HDDevJump.buildWorld(1, book.resolve('1-06'));
    for (final slot in world.presentSeats.where((s) => s != assistantSeat)) {
      final member = world.seats[slot]!;
      member.hp = (member.maxHp * 60 + 99) ~/ 100;
    }
    final setup = LoreBridge.setupOf(
      world,
      enemyKeys: const ['giant', 'wolf', 'dwarf', 'wolf'],
      overrides: const {},
      seed: 300001,
      isRandomEncounter: true,
    );
    final ui = ScriptedUi((_) => fail('수동 명령 요청'));
    final result = await HDBattleRunner(ui, automatic: true).run(setup);
    expect(result.resultCode, BattleResultCode.win);
    expect(result.combatants.singleWhere((c) => c.slot == 4).hp, 59);
    expect(ui.menus, isEmpty);
    expect(ui.plainLines.join(), isNot(contains('자동 전투를 중단')));
    expect(ui.plainLines.join(), isNot(contains('2번째 턴')));
  });

  test('F07171 시드 128681의 3배 이상 부상 사례를 실제 조우 메뉴와 대조한다', () async {
    final book = DevSceneBook.parse(
      File('assets/dev/ep2.json').readAsStringSync(),
    );
    final party = HDGameSession().party;
    party.world = HDDevJump.buildWorld(2, book.resolve('2-24'));
    final battle = HDCm2BattleAdapter()
      ..init()
      ..seedOverride = 128681
      ..registerEnemy(35);
    final ui = ScriptedUi((items) {
      if (items.contains('자동으로 전투한다')) return items.indexOf('자동으로 전투한다');
      final flee = items.indexWhere((s) => s.contains('도망을 시도함'));
      return flee > 0 ? flee : 1;
    });
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(party.move),
      assets: DiskAssets(),
    );
    HDDevMode().enabled = true;
    addTearDown(() {
      battle.seedOverride = null;
      HDDevMode().enabled = false;
      HDHosts().reset();
    });
    await battle.start(0, isRandomEncounter: true);
    expect(ui.plainLines, contains(contains('3.52배')));
    expect(ui.plainLines, contains(contains('적이 먼저 움직인다')));
    final stop = ui.plainLines.indexWhere((s) => s.contains('베텔규스 (349/880)'));
    expect(stop, greaterThan(0));
    expect(ui.plainLines[stop + 1], contains('3번째 턴'));
  });

  test('v9 8405 요정 다섯은 대등 등급으로 직접 지휘한다', () async {
    final book = DevSceneBook.parse(
      File('assets/dev/ep2.json').readAsStringSync(),
    );
    final party = HDGameSession().party;
    party.world = HDDevJump.buildWorld(2, book.resolve('2-24'));
    final battle = HDCm2BattleAdapter()
      ..init()
      ..seedOverride = 128681;
    for (var i = 0; i < 5; i++) {
      battle.registerEnemy(35);
    }
    final ui = ScriptedUi((items) {
      final flee = items.indexWhere((s) => s.contains('도망을 시도함'));
      return flee > 0 ? flee : 1;
    });
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(party.move),
      assets: DiskAssets(),
    );
    HDDevMode().enabled = true;
    addTearDown(() {
      battle.seedOverride = null;
      HDDevMode().enabled = false;
      HDHosts().reset();
    });
    await battle.start(HDBattleFlag.loseOk, isRandomEncounter: true);
    expect(ui.menus.first, ['', '적과 교전한다', '도망간다']);
    expect(ui.plainLines, contains(contains('전력 판정 : 대등')));
    expect(ui.plainLines, contains(contains('65.3%')));
  });
}
