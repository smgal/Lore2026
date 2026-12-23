import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/draconian_text.dart';
import 'package:lore2026_app/application/scripting/kobold_text.dart';
import 'package:lore2026_app/application/scripting/orc_text.dart';
import 'package:lore2026_app/application/scripting/troll_text.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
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

  for (final language in HDLanguage.values.where((l) => l != HDLanguage.korean)) {
    test('${language.id}: 1·2·3부의 실제 오프닝과 로드안 의뢰를 진행한다', () async {
      final ui = ScriptedUi((_) => 1);
      HDHosts().bind(ui: ui, movement: InstantMovement(session.party.move), assets: DiskAssets());
      await settings.select(language);
      for (var ep = 1; ep <= 3; ep++) {
        final hero = Member(name: language.isScriptMode ? '슴갈' : 'Hero', family: Family.fighter, classId: 2, abilities: const [12, 10, 10, 12, 10, 12, 12, 10], hp: 100);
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
        expect(hero.name, language.isScriptMode ? '슴갈' : 'Hero');
        expect(settings.selected, language);
        expect(session.gameOption.flag('ORC_SCRIPT'), isFalse);
        expect(session.gameOption.flag('ORC_SPEECH'), isFalse);
        ui.lines.clear();
        await engine.loadFromString('Talk(JoinString("주인공: ", JoinString(Player::GetName(1), " "), 12))');
        await engine.run();
        expect(LoreMessages.revealNames(ui.plainLines.single), '주인공: ${hero.name} 12');
        if (!language.isScriptMode) {
          expect(settings.displayText(ui.plainLines.single), contains(hero.name));
        }
      }
    });
  }

  for (final language in HDLanguage.values.where((l) => !l.usesKoreanResources)) {
    test('${language.id}: 종족 글과 말을 습득하면 선택 언어로 해독한다', () async {
      final ui = ScriptedUi((_) => 1);
      HDHosts().bind(ui: ui, movement: InstantMovement(session.party.move), assets: DiskAssets());
      await settings.select(language);
      final samples = [
        ('orc', '글', 'ORC_SCRIPT', '가않감우 983으로?', encodeOrc),
        ('orc', '말', 'ORC_SPEECH', '인간은 절대 이곳으로 들여보내지 않겠다. 자! 덤벼라.', encodeOrc),
        ('tro', '글', 'TROLL_SCRIPT', '가않감우 983으로?', encodeTroll),
        ('tro', '말', 'TROLL_SPEECH', '침략자!!', encodeTroll),
        ('kob', '글', 'KOBOLD_SCRIPT', '당신 앞의 용암을 건너게 해주겠소', encodeKobold),
        ('kob', '말', 'KOBOLD_SPEECH', '정말 끈질긴 인간들이군. 번번이 패하면서 또 시비를 걸어 오다니...', encodeKobold),
        ('dra', '글', 'DRACO_SCRIPT', '가않감우 983으로?', encodeDraconian),
        ('dra', '말', 'DRACO_SPEECH', '이제, 앉을까!', encodeDraconian),
      ];
      for (final (alias, kind, flag, original, encode) in samples) {
        final tag = '{$alias:$kind:$original}';
        final translation = settings.sourceText(tag);
        expect(translation, isNot(tag));
        final decoded = translation.substring('{$alias:$kind:'.length, translation.length - 1);
        for (final learned in [false, true]) {
          session.gameOption.flags[flag] = learned;
          final otherFlag = flag.endsWith('_SCRIPT')
              ? flag.replaceFirst('_SCRIPT', '_SPEECH')
              : flag.replaceFirst('_SPEECH', '_SCRIPT');
          session.gameOption.flags[otherFlag] = !learned;
          ui.lines.clear();
          await engine.loadFromString('Talk("$tag")');
          await engine.run();
          expect(ui.plainLines.single, learned ? decoded : encode(original));
          expect(session.gameOption.flag(flag), learned);
          expect(session.gameOption.flag(otherFlag), !learned);
        }
      }
    });
  }
}
