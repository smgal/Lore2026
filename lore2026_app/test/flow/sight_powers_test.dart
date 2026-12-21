import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/save_manager.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final engine = HDScriptEngine();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HDHosts().bind(
      ui: ScriptedUi((_) => 1),
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await session.init();
  });

  tearDown(HDHosts().reset);

  Future<void> jump(String id) async {
    final dev = HDDevJump();
    final book = (await dev.book(int.parse(id[0])))!;
    await dev.jump(book, id);
    await engine.executePendingNavigation();
    expect(session.gameOption.mapName, book.byId(id)!.map);
  }

  test('3-26 코볼트성에서 두 효과를 따로 저장하고 맵 전환 시 해제한다', () async {
    await jump('3-26');
    final w = session.party.world;
    expect(session.allowsSightPowers, isTrue);
    expect(w.castFieldEsp(0, FieldEsp.clairvoyance).ok, isTrue);
    w.buffs.finishWalkingStep();
    expect(w.castFieldEsp(0, FieldEsp.extrasensory).ok, isTrue);
    final skill = w.protagonist!.fieldEspSkill;
    expect(await HDSaveManager.saveGame(0), isTrue);
    w.buffs.clearSightPowers();
    expect(await HDSaveManager.loadGame(0), isTrue);
    final restored = session.party.world;
    expect(restored.buffs.clairvoyanceSteps, skill - 1);
    expect(restored.buffs.extrasensorySteps, skill);
    expect(await session.loadMapFromFile('E3_UnderGrd'), isTrue);
    expect(restored.buffs.hasSightPower, isFalse);
  });

  for (final family in [Family.fighter, Family.mage]) {
    test('3-49 ${family.name} 주인공 혼자 초감각 경계와 만료 후 크리스탈 진입', () async {
      await jump('3-49');
      final w = session.party.world;
      final hero = w.protagonist!
        ..family = family
        ..classId = family == Family.fighter ? ClassId.fighter : ClassId.mage
        ..fieldEspSkill = 19
        ..mp = 0;
      for (final seat in w.presentSeats.toList()) {
        if (seat != Seat.protagonist) w.dismiss(seat);
      }
      expect(w.presentSeats, [Seat.protagonist]);
      final hp = hero.hp;
      expect(
        w.castFieldEsp(0, FieldEsp.extrasensory).reason,
        RefusalReason.espTooWeak,
      );
      expect(hero.hp, hp);
      hero.fieldEspSkill = 20;
      final cost = w.fieldEspCost(hero, FieldEsp.extrasensory);
      expect(w.castFieldEsp(0, FieldEsp.extrasensory).ok, isTrue);
      expect(hero.hp, hp - cost.hp);
      expect(w.buffs.extrasensorySteps, 20);
      for (var i = 0; i < 20; i++) {
        w.buffs.finishWalkingStep();
      }
      expect(w.buffs.hasSightPower, isFalse);

      // 목적지에서 능력의 활성 여부와 관계없이 이야기용 크리스탈이 작동한다.
      session.party.setPosition(45, 47);
      expect(
        w
            .useCrystal(CrystalKey.chromatic, rng: Random(1))
            .has<StoryCrystalUsed>(),
        isTrue,
      );
      engine.usedItemKey = CrystalKey.chromatic;
      try {
        await engine.runMapMode(HDScriptMode.item);
      } finally {
        engine.usedItemKey = '';
      }
      await engine.executePendingNavigation();
      expect(session.gameOption.mapName, 'E3_Dome');
      expect(session.timer?.id, 2);
    });
  }

  test('1부 세 지역의 입장 대본이 두 시야 능력을 함께 막는다', () async {
    for (final id in ['1-54', '1-57', '1-58']) {
      await jump(id);
      expect(session.allowsSightPowers, isFalse, reason: id);
      expect(session.allowsFarSight, isFalse, reason: id);
    }
  });
}
