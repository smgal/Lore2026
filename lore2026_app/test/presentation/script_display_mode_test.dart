import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/title_flow.dart';
import 'package:lore2026_app/application/scripting/draconian_text.dart';
import 'package:lore2026_app/application/scripting/orc_text.dart';
import 'package:lore2026_app/application/scripting/troll_text.dart';
import 'package:lore2026_app/application/scripting/kobold_text.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/application/world_text.dart' show partyMemberName;
import 'package:lore2026_app/domain/window/episode_title_window.dart';
import 'package:lore2026_app/domain/window/letter_window_data.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/domain/window/text_input_window_data.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/panels/battle/battle_screen.dart';
import 'package:lore2026_app/presentation/panels/window_view.dart';
import 'package:lore2026_app/presentation/screens/in_game_view.dart';
import 'package:lore2026_app/presentation/screens/episode_title_view.dart';
import 'package:lore2026_app/presentation/screens/title_screen_view.dart';
import 'package:lore2026_app/utils/hd_text_utils.dart';
import 'package:lore_battle/lore_battle.dart' as battle;
import 'package:lore_battle_text/lore_battle_text.dart' as bt;
import 'package:lore_world/lore_world.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages, classGenderName;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = HDLanguageSettings();
  final host = HDFlutterUiHost();
  final session = HDGameSession();
  final hangul = RegExp(r'[가-힣]');
  final encoders = {
    HDLanguage.orc: encodeOrc,
    HDLanguage.troll: encodeTroll,
    HDLanguage.kobold: encodeKobold,
    HDLanguage.draconian: encodeDraconian,
  };

  setUpAll(() async {
    for (final family in [
      'DungGeunMo',
      'LoreTitle',
      'LoreCreation',
      ...HDConfig.scriptFonts,
    ]) {
      await (FontLoader(
        family,
      )..addFont(rootBundle.load('assets/fonts/$family.ttf'))).load();
    }
    for (final language in HDLanguage.values) {
      final family = language.cjkFont;
      if (family != null) {
        await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$family.otf'))).load();
      }
    }
    await (FontLoader('LanguageMenuCjk')
      ..addFont(rootBundle.load('assets/fonts/LanguageMenuCjk.otf'))).load();
    await settings.loadResources();
    SharedPreferences.setMockInitialValues({});
    await settings.init();
  });

  tearDown(() async {
    HDWindowManager().clear();
    host.resetForTest();
    session.clearCurrentMap();
    await settings.select(HDLanguage.korean);
  });

  test('반신반인 표시에서 모든 정식 번역 언어의 직업과 특성을 함께 표시한다', () async {
    final hero = Member(
      family: Family.fighter,
      classId: ClassId.knight,
      abilities: List.filled(8, 10),
      demigodOrigin: TraitOrigin.acquired,
    );
    const expected = {
      HDLanguage.english: 'Demigod',
      HDLanguage.japanese: '半神半人',
      HDLanguage.simplifiedChinese: '半神',
      HDLanguage.traditionalChinese: '半神',
    };
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      final role = classGenderName(hero);
      expect(role, contains(entry.value));
      expect(role, isNot(matches(RegExp(r'[가-힣]|\{arg\d+\}'))));
    }
  });

  test('모든 문자 모드에서 원문·숫자·태그·기존 종족 문자·동적 인자를 보존한다', () async {
    const sample = '@B로드안@@: 123개의 황금을 얻었습니다.';
    for (final entry in encoders.entries) {
      await settings.select(entry.key);
      final encoded = settings.displayText(sample);
      expect(encoded, entry.value(sample));
      expect(settings.displayText(encoded), encoded);
      expect(encoded, contains('@B'));
      expect(encoded, contains('@@'));
      for (final other in encoders.values) {
        final foreign = other('돌아가라 12!');
        final mixed = settings.displayText('주민: $foreign 알겠습니다.');
        expect(mixed, contains(foreign));
        expect(mixed, isNot(matches(hangul)));
      }
      expect(
        LoreMessages.text('test.dynamic', '{arg1}에게 {arg0}개', {
          'arg0': 13,
          'arg1': '슴갈',
        }),
        '슴갈에게 13개',
      );
      final painter = TextPainter(textDirection: TextDirection.ltr);
      const style = TextStyle(
        fontFamily: 'DungGeunMo',
        fontFamilyFallback: HDConfig.scriptFonts,
        fontSize: 16,
      );
      for (final line in HDTextUtils.splitToRawLines(
        '@B${'길고 긴 모험 이야기 ' * 11}@@',
        464,
        style,
      )) {
        painter.text = HDTextUtils.parseRichText(line, baseStyle: style);
        painter.layout();
        expect(painter.width, lessThanOrEqualTo(464.01));
      }
      final paragraphs = HDTextUtils.splitToRawLines('@B첫째\n\n둘째@@', 464, style);
      expect(paragraphs, hasLength(3));
      expect(paragraphs.last, contains('@B'));
      painter.dispose();
    }
  });

  test('영어 및 CJK의 긴 대화는 공백과 색상 태그에 관계없이 화면 폭에 맞는다', () async {
    const style = TextStyle(
      fontFamily: 'DungGeunMo',
      fontFamilyFallback: HDConfig.scriptFonts,
      fontSize: 16,
    );
    for (final mode in HDLanguage.values.where((l) => !l.usesKoreanResources)) {
      await settings.select(mode);
      final text = settings.source('cm2.ep3.episode.8a7599bccab0e343', '');
      expect(text.length, greaterThan(100));
      final lines = HDTextUtils.splitToRawLines('@B$text@@', 464, style);
      expect(lines.length, greaterThan(1));
      for (final line in lines) {
        final painter = TextPainter(
          text: HDTextUtils.parseRichText(line, baseStyle: style, converted: true),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(painter.width, lessThanOrEqualTo(464.1), reason: '${mode.id}: $line');
        painter.dispose();
      }
    }
  });

  testWidgets('정식 번역에서 주인공 이름은 계급명과 같아도 원문으로 표시한다', (tester) async {
    final hero = Member(
      name: '메이지',
      family: Family.mage,
      classId: ClassId.mage,
      abilities: List.filled(8, 17),
      hp: 170,
      mp: 170,
    );
    session.party.world = LoreWorld.newGame(Episode.ep3, hero);
    session.setScreenMode(HDScreenMode.inGame);
    tester.view.physicalSize = const Size(800, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const roles = {
      HDLanguage.english: 'Mage(Male)',
      HDLanguage.japanese: 'メイジ(男性)',
      HDLanguage.simplifiedChinese: '法师(男性)',
      HDLanguage.traditionalChinese: '法師(男性)',
    };
    for (final entry in roles.entries) {
      await settings.select(entry.key);
      host.resetForTest();
      HDGameMain().inspectCharacter(0);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: InGameView())),
      );
      await tester.pump();
      expect(find.text(hero.name), findsWidgets);
      expect(find.text(entry.value), findsWidgets);
      expect(
        find.text(entry.key == HDLanguage.english ? 'Agility' : '敏捷'),
        findsOneWidget,
      );
      expect(settings.displayText('메이지'), isNot(hero.name));
      expect(settings.displayText(partyMemberName(0)), hero.name);
      expect(settings.displayText(HDScriptEngine().expand('{주인공}')), hero.name);
      expect(
        settings.displayText(
          LoreMessages.text('test.name', '{arg0}', {
            'arg0': partyMemberName(0),
          }),
        ),
        hero.name,
      );
      final encounter = battle.Battle(
        battle.BattleSetup(
          party: [
            battle.CombatantSnapshot(
              slot: 0,
              name: hero.name,
              hp: 170,
              maxHp: 170,
            ),
          ],
          enemyKeys: ['orc_warrior'],
          seed: 1,
        ),
      );
      final names = bt.LoreBattleNames(encounter);
      expect(settings.displayText(names.member(0).text), hero.name);
      final line = bt.battleLines(const battle.ActionSkipped(0), names).single;
      expect(settings.displayText(line), contains(hero.name));
      if (entry.key.cjkFont != null) {
        final spans = settings.localizedSpans(
          '${hero.name}${entry.value}',
          const TextStyle(),
        );
        expect(spans.first.text, hero.name);
        expect(spans.first.style?.fontFamily, 'DungGeunMo');
        expect(spans.last.style?.fontFamily, entry.key.cjkFont);
      }
      expect(hero.name, '메이지');
      expect(tester.takeException(), isNull);
    }
  });

  for (final mode in HDLanguage.values.where((l) => l != HDLanguage.korean)) {
    testWidgets('${mode.id} 모드에서 800×480 HUD·전투·선택·편별 오프닝·편지를 표시한다', (
      tester,
    ) async {
      await settings.select(mode);
      final heroName = mode.isScriptMode ? '슴갈' : 'Hero';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 480);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      Future<void> show(Widget view) => tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            fontFamily: 'DungGeunMo',
            fontFamilyFallback: HDConfig.scriptFonts,
          ),
          home: Scaffold(
            body: RepaintBoundary(key: key, child: ColoredBox(color: Colors.black, child: view)),
          ),
        ),
      );
      void verify() {
        expect(tester.takeException(), isNull);
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');
        for (final text in texts) {
          expect(text, isNot(matches(hangul)), reason: text);
        }
      }

      Future<void> capture(String name) async {
        const directory = String.fromEnvironment('LORE_SCREENSHOTS');
        if (directory.isEmpty) return;
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$directory/${mode.id}-$name.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      final titleMenu = host.showMenu([
        HDTitleFlow().title, HDTitleFlow().newGameMenuLabel,
        settings.source('title.continue', HDTitleFlow.continueLabel),
        settings.source('title.credits', HDTitleFlow.creditsLabel),
        settings.source('title.cellar', HDTitleFlow.cellarLabel), settings.menuLabel,
      ]);
      await show(const TitleScreenView());
      expect(tester.takeException(), isNull);
      expect(find.text(settings.displayText(HDTitleFlow.trilogyTitle)), findsOneWidget);
      expect(find.text('5] ${settings.menuLabel}'), findsNWidgets(3));
      await capture('title');
      host.chooseMenu(host.activeMenu!, 0);
      await titleMenu;

      session.party.world = LoreWorld(
        episode: Episode.ep3,
        seats: [
          Member(
            name: heroName,
            family: Family.fighter,
            classId: 2,
            level: 10,
            hp: 100,
            abilities: const [12, 10, 10, 12, 10, 12, 12, 10],
          ),
          null,
          null,
          null,
          null,
          null,
        ],
        gold: 1240,
        food: 42,
        arrows: 18,
      );
      session.gameOption.mapName = '로어 대륙';
      session.setScreenMode(HDScreenMode.inGame);
      host.beginNarrative();
      host.setHeader('@B성의 군주@@');
      await host.addLog(
        mode.isScriptMode
            ? '@B로드안@@: 이 세계에 온 것을 진심으로 환영하오. 앞으로 많은 모험이 기다리고 있소.'
            : '나는 @B로드안@@이오.',
        kind: ConsoleLine.result,
      );
      await show(const Stack(children: [InGameView(), HDWindowLayer()]));
      await tester.pump();
      verify();
      expect(find.text(settings.displayText('이름')), findsOneWidget);
      expect(session.party.world.member(0)!.name, heroName);
      await capture('field');

      final enemy = battle.Battle(
        battle.BattleSetup(
          party: [
            battle.CombatantSnapshot(slot: 0, name: heroName, hp: 100, maxHp: 100),
          ],
          enemyKeys: ['orc_warrior', 'orc_king'],
          seed: 1,
        ),
      );
      await show(
        Center(
          child: SizedBox(
            width: 288,
            height: 288,
            child: HDEnemyPane(battle: enemy.view),
          ),
        ),
      );
      verify();
      await capture('battle');

      final menu = HDSelectionWindow(
        choices: ['어떻게 하겠습니까?', '그 문서를 읽어 보고 싶다', '그냥 지나가겠다'],
        centered: true,
      );
      HDWindowManager().addWindow(menu);
      await show(const HDWindowLayer());
      verify();
      await capture('menu');
      menu.confirm(2);
      expect(await menu.result, 2);
      HDWindowManager().clear();

      if (!mode.isScriptMode) {
        final input = HDTextInputWindow(prompt: '당신의 이름 :');
        HDWindowManager().addWindow(input);
        await show(const HDWindowLayer());
        await tester.pump();
        final typedName = switch (mode) {
          HDLanguage.japanese => '蒼月',
          HDLanguage.simplifiedChinese => '勇者',
          HDLanguage.traditionalChinese => '龍騎士',
          _ => 'HeroName',
        };
        final field = find.byType(TextField);
        await tester.enterText(field, typedName);
        await tester.pump();
        expect(tester.widget<TextField>(field).controller!.text, typedName);
        expect(tester.takeException(), isNull);
        await capture('name');
        tester.widget<TextField>(field).onSubmitted!(typedName);
        expect(await input.result, typedName);
        HDWindowManager().clear();
      }

      for (var episode = 1; episode <= 3; episode++) {
        final opening = HDEpisodeTitleWindow(episode, [
          '어서 오십시오. LORE의 세계에 당신을 초대합니다.',
        ]);
        await show(EpisodeTitleView(key: ValueKey(episode), window: opening));
        await tester.pump(const Duration(milliseconds: 1100));
        verify();
        if (episode == 3) await capture('opening');
      }

      final letter = HDLetterWindow(
        paragraphs: ['나는 @B로드안@@이오.', '어서 오십시오. LORE의 세계에 당신을 초대합니다.'],
      );
      HDWindowManager().addWindow(letter);
      await show(const HDWindowLayer());
      verify();
      await capture('letter');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
