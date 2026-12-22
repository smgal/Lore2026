import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore_world/lore_world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = HDLanguageSettings();
  final engine = HDScriptEngine();
  final session = HDGameSession();
  final hangul = RegExp(r'[가-힣]');

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.loadResources();
    await settings.init();
  });

  tearDown(() async {
    HDHosts().reset();
    session.gameOption.reset();
    await settings.select(HDLanguage.korean);
  });

  for (final language in HDLanguage.values.where((l) => l.isScriptMode)) {
    test('${language.id}: 1·2·3부의 실제 오프닝과 로드안 의뢰를 진행한다', () async {
      final ui = ScriptedUi((_) => 1);
      HDHosts().bind(ui: ui, movement: InstantMovement(session.party.move), assets: DiskAssets());
      await settings.select(language);
      for (var ep = 1; ep <= 3; ep++) {
        final hero = Member(name: '슴갈', family: Family.fighter, classId: 2, abilities: const [12, 10, 10, 12, 10, 12, 12, 10], hp: 100);
        final world = LoreWorld.newGame(Episode.fromNumber(ep)!, hero);
        session.party.world = world;
        session.gameOption.reset();
        ui.lines.clear();
        expect(await engine.loadEpisode(ep), isTrue);
        final opening = await engine.readOpeningLines();
        expect(opening, isNotEmpty);
        for (final line in opening) {
          expect(settings.displayText(line), isNot(matches(hangul)));
        }
        final stage = ep == 3 ? 'MAIN_STAGE' : 'LORD_STAGE';
        session.gameOption.variables[stage] = ep == 3 ? 2 : 0;
        final gold = world.gold;
        await engine.loadFromString('NPC::Talk("lord_ahn", "default")');
        await engine.run();
        expect(ui.lines, isNotEmpty);
        for (final line in ui.lines) {
          expect(settings.displayText(line), isNot(matches(hangul)), reason: line);
        }
        expect(session.gameOption.variable(stage), ep == 3 ? 3 : 1);
        expect(world.gold, gold + (switch (ep) { 2 => 1000, 3 => 5000, _ => 0 }));
        expect(hero.name, '슴갈');
        expect(settings.selected, language);
        expect(session.gameOption.flag('ORC_SCRIPT'), isFalse);
        expect(session.gameOption.flag('ORC_SPEECH'), isFalse);
        ui.lines.clear();
        await engine.loadFromString('Talk(JoinString("주인공: ", JoinString(Player::GetName(1), " "), 12))');
        await engine.run();
        expect(ui.plainLines.single, '주인공: 슴갈 12');
      }
    });
  }
}
