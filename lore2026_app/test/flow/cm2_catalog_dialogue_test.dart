import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/ports/ui_host.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/domain/console/localized_message.dart';
import 'package:lore_world/lore_world.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;

import 'fake_hosts.dart';

class _DialogueUi extends ScriptedUi {
  _DialogueUi(super.answer);

  final messages = <HDLocalizedMessage>[];

  @override
  Future<void> addLog(
    String message, {
    bool isDialogue = true,
    ConsoleLine kind = ConsoleLine.dialogue,
    bool paragraphBreakBefore = false,
    HDLocalizedMessage? localizedMessage,
  }) async {
    if (localizedMessage != null) messages.add(localizedMessage);
    await super.addLog(message, localizedMessage: localizedMessage);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final settings = HDLanguageSettings();
  final engine = HDScriptEngine();
  final assets = DiskAssets();
  final languages = HDLanguage.values.where((l) => !l.isScriptMode);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.loadResources();
    await settings.init();
  });

  tearDown(() async {
    HDHosts().reset();
    session.gameOption.reset();
    engine.pendingNavigation = null;
    await settings.select(HDLanguage.korean);
  });

  Member member({String name = '', String? rosterKey, int agility = 12}) =>
      Member(
        name: name,
        rosterKey: rosterKey,
        family: Family.fighter,
        classId: 2,
        abilities: [12, 10, 10, 12, 10, agility, 12, 10],
        hp: 100,
      );

  void start(
    Episode episode,
    _DialogueUi ui,
    Member hero, [
    Member? companion,
  ]) {
    session.gameOption.reset();
    session.party.world = LoreWorld(episode: episode, seats: [hero, companion]);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: assets,
    );
  }

  Future<void> runScene(String path, int mode, int x, int y) async {
    expect(await engine.loadScript('assets/$path.cm2'), isTrue);
    engine.setScriptMode(mode);
    engine.setTargetPos(x - 1, y - 1);
    await engine.run();
  }

  void verify(
    _DialogueUi ui,
    String id,
    String korean,
    String slot,
    String name,
  ) {
    final actual = ui.plainLines.map(settings.displayText);
    final templates = settings.capture(() => settings.source(id, ''));
    for (final language in languages) {
      // The same output captured by CM2 must also work when the player changes language.
      final localized = language == HDLanguage.korean
          ? korean
          : templates.forLanguage(language.id).replaceAll(slot, name);
      expect(
        ui.messages.map(
          (m) => LoreMessages.revealNames(m.forLanguage(language.id)),
        ),
        contains(localized),
        reason: '$id (${language.id})',
      );
      if (settings.selected == language) {
        expect(actual, contains(localized));
      }
    }
    expect(
      actual.where(
        (s) => s.contains('\uFDD0') || s.contains('\uFDD1') || s.contains(slot),
      ),
      isEmpty,
    );
  }

  test('NPC 이름·이명·전체 호칭은 언어별로 조회하고 누락 시 이름을 사용한다', () async {
    final ui = _DialogueUi((_) => 1);
    start(Episode.ep1, ui, member(name: '강'));
    await engine.loadFromString(r'''
variable(title)
title.assign(NPC::GetName("ancient_evil", "fullName"))
Talk(title)
Talk("{$title}")
Talk(NPC::GetName("ancient_evil", "epithet"))
Talk(NPC::GetName("lord_ahn", "fullName"))
Talk(NPC::GetName("lord_ahn", "epithet"))
Talk(NPC::GetName("lord_ahn"))
NPC::Talk("ancient_evil", "introduction")
''');
    expect(engine.evaluateOnMap('NPC::KnowsName("ancient_evil")'), 0);
    await settings.select(HDLanguage.english);
    await engine.run();

    final english = ui.messages.map(
      (message) => LoreMessages.revealNames(message.forLanguage('en')),
    ).toList();
    expect(english.take(6), [
      'Malveil, the Ancient Evil',
      'Malveil, the Ancient Evil',
      'The Ancient Evil',
      'Lord Ahn',
      'Lord Ahn',
      'Lord Ahn',
    ]);
    expect(english[6], contains('I am Malveil, the Ancient Evil.'));
    expect(english[6], isNot(startsWith('@BMalveil@@')));
    expect(english.last, startsWith('@BMalveil@@'));
    expect(engine.evaluateOnMap('NPC::KnowsName("ancient_evil")'), 1);
    expect(
      engine.evaluateOnMap('NPC::GetName("archi_monk", "fullName")').toString(),
      'ArchiMonk',
    );
    expect(
      engine.evaluateOnMap('NPC::GetName("archi_mage", "epithet")').toString(),
      'ArchiMage',
    );

    final korean = ui.messages.map(
      (message) => LoreMessages.revealNames(message.forLanguage('ko')),
    ).toList();
    expect(korean.take(6), [
      '에인션트 이블',
      '에인션트 이블',
      '에인션트 이블',
      '로드안',
      '로드안',
      '로드안',
    ]);
    expect(korean[6], contains('나는 에인션트 이블이란 존재이오.'));
  });

  test('늪의 관문 예언서는 에인션트 이블의 이명만 밝힌다', () async {
    final ui = _DialogueUi((_) => 1);
    start(Episode.ep1, ui, member(name: '강'));
    await settings.select(HDLanguage.english);
    await runScene('ep1/SwampGate', 3, 76, 76);

    final book = ui.messages.map((line) => line.forLanguage('en')).join('\n');
    expect(book, contains('a book of prophecy'));
    expect(book, contains('Though his true name is unknown'));
    expect(book, contains('the Ancient Evil'));
    expect(book, isNot(contains('Malveil')));
  });

  test('노티스 푯말은 언어별 히드라 표기를 사용한다', () async {
    final ui = _DialogueUi((_) => 1);
    start(Episode.ep1, ui, member(name: '강'));
    await runScene('ep1/Notice', 2, 51, 30);

    const names = {
      'ko': '히드라',
      'en': 'Hydra',
      'ja': 'ヒドラ',
      'zh-Hans': '希德拉',
      'zh-Hant': '希德拉',
    };
    expect(ui.messages, hasLength(2));
    for (final message in ui.messages) {
      for (final MapEntry(key: language, value: name) in names.entries) {
        expect(message.forLanguage(language), contains(name));
      }
    }
  });

  test('왕실 지하 별관의 실제 봉인 개수를 숫자로 표시한다', () async {
    final ui = _DialogueUi((_) => 1);
    start(Episode.ep1, ui, member(name: '강'));
    session.gameOption.flags['CELLAR_SEAL_W'] = true;
    session.gameOption.flags['CELLAR_SEAL_N'] = true;
    await runScene('ep1/LoreCellar', 2, 26, 34);
    verify(
      ui,
      'cm2.ep1.LoreCellar.304f4ef770d96ce1',
      '현재 해제된 봉인: 2 / 3',
      r'{$seals}',
      '2',
    );
    expect(ui.messages.last.forLanguage('en'), 'Seals Broken: 2 / 3');
  });

  for (final language in languages) {
    test('${language.id}: 실제 석판 발견과 동료의 발화', () async {
      final ui = _DialogueUi((_) => 1);
      start(Episode.ep2, ui, member(name: '강'), member(rosterKey: 'merlin'));
      await settings.select(language);
      session.gameOption.flags['CLUE_ENTRANCE_SEEN'] = true;
      await runScene('ep2/Clue', 3, 25, 25);
      const id = 'cm2.ep2.Clue.b46cca7db064846b';
      final templates = settings.capture(() => settings.source(id, ''));
      final names = settings.capture(() => settings.sourceText('머린'));
      for (final lang in languages) {
        final expected = lang == HDLanguage.korean
            ? '갑자기 일행의 제일 뒤에 있던 머린이 뭔가를 발견하고 일행을 불러 세웠다.'
            : templates
                  .forLanguage(lang.id)
                  .replaceAll(r'{$finder:이/가}', names.forLanguage(lang.id));
        expect(ui.messages.first.forLanguage(lang.id), expected);
        expect(
          ui.messages[1].forLanguage(lang.id),
          contains(names.forLanguage(lang.id)),
        );
      }
      expect(
        ui.messages.first.forLanguage('en'),
        'Suddenly, Merlin, who was at the very back of the party, noticed something and called everyone to a halt.',
      );
      expect(
        ui.messages.first.forLanguage('ja'),
        '突然、一行の一番後ろにいたマーリンが何かを発見し、一行を呼び止めた。',
      );
      expect(session.gameOption.flag('TABLET_CLUE'), isTrue);
    });
  }

  for (final name in ['강', '카노푸스']) {
    for (final language in [HDLanguage.korean, HDLanguage.english]) {
      test('${language.id}: 독화살·트롤·드라콘 대사에 사용자 이름 $name 유지', () async {
        final ui = _DialogueUi((_) => 1);
        await settings.select(language);
        final hero = member(name: '용사');
        final victim = member(name: name, agility: 2);
        start(Episode.ep2, ui, hero, victim);
        // Replay the actual post-victory branch, with its victim selection and death.
        final source = await assets.loadString('assets/ep2/Underworld2.cm2');
        final lines = source.split('\n');
        final from = lines.indexWhere((s) => s.trim() == 'm.assign(999)');
        final to = lines.indexWhere((s) => s.trim() == 'PressAnyKey()', from);
        await engine.loadFromString(
          [
            'variable(m)',
            'variable(who)',
            'variable(victim)',
            for (final line in lines.sublist(from, to + 1)) line.substring(3),
          ].join('\n'),
        );
        await engine.run();
        verify(
          ui,
          'cm2.ep2.Underworld2.11da8022788bcaa6',
          '가디안 레프트의 마법 독화살은 일행 중 가장 민첩성이 낮은 $name에게 명중했다.',
          r'{$victim}',
          name,
        );
        verify(
          ui,
          'cm2.ep2.Underworld2.6112c5d831c1566a',
          '그리고 $name${name == '강' ? '은' : '는'} 즉사했다.',
          r'{$victim:은/는}',
          name,
        );
        expect(victim.dead, greaterThan(0));
        expect(hero.dead, 0);

        final actor = member(name: name);
        ui.messages.clear();
        ui.lines.clear();
        start(Episode.ep3, ui, hero, actor);
        session.gameOption.flags['TROLL_SPEECH'] = true;
        await runScene('ep3/TrolTown', 1, 6, 31);
        verify(
          ui,
          'cm2.ep3.TrolTown.ae846019a7bd7262',
          '그때 당신 옆에 있던 $name${name == '강' ? '이' : '가'} 검을 들어 그를 내리쳤다.',
          r'{$actor:이/가}',
          name,
        );
        expect(session.gameOption.flag('TROLL_PHYSICIST_KILLED'), isTrue);
        expect(session.gameOption.flag('TROLL_RESIDENT_1_DEAD'), isTrue);

        var picks = 0;
        final tombUi = _DialogueUi((_) => ++picks == 1 ? 1 : 2);
        start(Episode.ep3, tombUi, hero, actor);
        await runScene('ep3/DracTown', 3, 89, 103);
        verify(
          tombUi,
          'cm2.ep3.DracTown.b7911af31eca7b48',
          '그는 바로 $name${name == '강' ? '이었다' : '였다'}.',
          r'{$actor:이었다/였다}',
          name,
        );
        expect(picks, 2);
        expect(session.gameOption.flag('DRACO_TOMB_ENTERED'), isFalse);
        expect(engine.pendingNavigation, isNull);
      });
    }
  }
}
