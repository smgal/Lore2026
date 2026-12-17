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

  test('1부 세 지역의 입장 대본이 두 시야 능력을 함께 막는다', () async {
    for (final id in ['1-54', '1-57', '1-58']) {
      await jump(id);
      expect(session.allowsSightPowers, isFalse, reason: id);
    }
  });
}
