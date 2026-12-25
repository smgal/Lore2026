import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/presentation/panels/window_view.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/select.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/domain/console/localized_message.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/utils/hd_text_utils.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/panels/console_panel.dart';
import 'package:lore2026_app/presentation/panels/input_panel.dart';
import 'package:lore_battle/lore_battle.dart' as battle;
import 'package:lore_battle_text/lore_battle_text.dart' as battle_text;
import 'package:lore_world/lore_world.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = HDLanguageSettings();
  final host = HDFlutterUiHost();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.loadResources();
    await settings.init();
    for (final font in ['DungGeunMo', ...HDConfig.scriptFonts]) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('assets/fonts/$font.ttf'))).load();
    }
    for (final language in HDLanguage.values) {
      if (language.cjkFont case final font?) {
        await (FontLoader(
          font,
        )..addFont(rootBundle.load('assets/fonts/$font.otf'))).load();
      }
    }
  });

  setUp(() => HDDevMode().enabled = true);

  tearDown(() async {
    HDDevMode().enabled = false;
    HDWindowManager().clear();
    host.resetForTest();
    HDGameSession().gameOption.reset();
    await settings.select(HDLanguage.korean);
  });

  test('전투 기술과 물품 목록에서 이름과 대상별 비용을 번역한다', () async {
    const option = battle.SkillOption(
      magicId: 101,
      category: battle.SkillCategory.attackOne,
      tier: 1,
      scope: battle.SkillScope.oneEnemy,
      resource: battle.SkillResource.mp,
      cost: 10,
      affordable: true,
      perTarget: true,
    );
    final group = battle_text.skillGroups([option]).single;
    const expected = {
      HDLanguage.english: ('Magic Arrow', 'MP 10/enemy', 'HP Potion'),
      HDLanguage.japanese: ('魔法の矢', 'MP 10×敵の数', '体力回復薬'),
      HDLanguage.simplifiedChinese: ('魔法箭', 'MP 10/名敌人', '体力恢复药物'),
      HDLanguage.traditionalChinese: ('魔法箭', 'MP 10/名敵人', '體力恢復藥物'),
    };
    final hangul = RegExp(r'[가-힣ㄱ-ㅣ]');
    for (final entry in expected.entries) {
      await settings.select(entry.key);
      expect(battle_text.skillLine(option), contains(entry.value.$1));
      expect(battle_text.skillCostLabel(option), entry.value.$2);
      expect(
        battle_text.itemLineWithCount(battle.ItemKey.hpPotion, 2),
        contains(entry.value.$3),
      );
      expect(battle_text.skillGroupLabel(group), isNot(matches(hangul)));
      expect(battle_text.skillGroupHeader(group), isNot(matches(hangul)));
    }
  });

  testWidgets('F8 changes an existing CM2 speech and preserves its key wait', (
    tester,
  ) async {
    final game = HDGameMain();
    final session = HDGameSession();
    final hero = Member(
      name: 'Hero',
      family: Family.fighter,
      classId: 2,
      abilities: List.filled(8, 10),
      hp: 100,
    );
    session.party.world = LoreWorld.newGame(Episode.ep1, hero);
    final engine = HDScriptEngine();
    await engine.loadFromString('''
Say("로드안", "난 당신을 믿소, {주인공}.")
PressAnyKey()
Ask("여기서 나가기를 원합니까?")
if (Equal(Select::Result(), 1))
    Flag::Set("RUNTIME_LANGUAGE_CONFIRMED")
''');
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDialogPanel())),
      ),
    );
    final running = HDTileEventDispatcher().runExclusive(engine.run);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(host.isWaitingForKey, isTrue);
    expect(
      find.textContaining('난 당신을 믿소, Hero.', findRichText: true),
      findsOneWidget,
    );

    final gold = session.party.world.gold;
    final x = session.party.x;
    final y = session.party.y;
    for (final language in HDLanguage.values.skip(1)) {
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.f8), isTrue);
      await tester.idle();
      await tester.pump();
      expect(settings.selected, language);
      expect(host.isWaitingForKey, isTrue);
      expect(host.activeMenu, isNull);
      expect(session.party.world.gold, gold);
      expect((session.party.x, session.party.y), (x, y));
      expect(session.gameOption.flag('RUNTIME_LANGUAGE_CONFIRMED'), isFalse);
      final plain = host.displayEvents
          .map(
            (line) =>
                HDTextUtils.parseRichText(line, converted: true).toPlainText(),
          )
          .join('');
      if (language.isScriptMode) {
        expect(plain, isNot(matches(RegExp(r'[가-힣]'))));
        expect(plain, contains('Hero'));
      } else {
        final template = settings.source(
          'cm2.ep1.CastleLore.282e1c4833a0e9fa',
          '난 당신을 믿소, {주인공}.',
        );
        expect(plain, contains(template.replaceAll('{주인공}', 'Hero')));
      }
      expect(tester.takeException(), isNull);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await tester.idle();
    await tester.pump();
    expect(settings.selected, HDLanguage.korean);
    expect(
      find.textContaining('난 당신을 믿소, Hero.', findRichText: true),
      findsOneWidget,
    );

    expect(game.processKey(LogicalKeyboardKey.enter), isTrue);
    await tester.pumpAndSettle();
    final menu = host.activeMenu!;
    expect(menu.items[1], '예, 그렇습니다.');
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await tester.idle();
    await tester.pump();
    expect(host.activeMenu, same(menu));
    expect(menu.selectedIndex, 1);
    expect(menu.items[1], isNot('예, 그렇습니다.'));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.idle();
    await tester.pump();
    expect(settings.selected, HDLanguage.korean);
    expect(menu.items[1], '예, 그렇습니다.');
    expect(
      (await SharedPreferences.getInstance()).getString(
        HDLanguageSettings.preferenceKey,
      ),
      'ko',
    );
    expect(session.gameOption.flag('RUNTIME_LANGUAGE_CONFIRMED'), isFalse);
    game.processKey(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await running;
    expect(session.gameOption.flag('RUNTIME_LANGUAGE_CONFIRMED'), isTrue);

    host.clearLogs();
    final longTranslation = List.filled(
      40,
      'A longer translated sentence.',
    ).join(' ');
    final writing = host.addLog(
      '짧은 대사',
      localizedMessage: HDLocalizedMessage({
        'ko': '짧은 대사',
        'en': longTranslation,
      }),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await writing;
    final waiting = host.waitForAnyKey();
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await tester.idle();
    await tester.pump();
    expect(host.displayEvents.length, greaterThan(host.linesPerPage));
    expect(host.isWaitingForKey, isTrue);
    expect(tester.takeException(), isNull);
    game.processKey(LogicalKeyboardKey.enter);
    await waiting;
  });

  testWidgets('진행 기록 제목과 빈 기록 안내는 F8 전환 직후 갱신된다', (tester) async {
    final game = HDGameMain();
    await settings.select(HDLanguage.simplifiedChinese);
    host.showInfoPane(HDInfoPaneMode.eventLog);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    expect(find.text('进度记录'), findsOneWidget);
    expect(find.text('无记录'), findsOneWidget);

    await settings.select(HDLanguage.korean);
    await tester.pump();
    expect(find.text('진행 기록'), findsOneWidget);
    expect(find.text('기록 없음'), findsOneWidget);

    const headings = ['Progress Log', '進行記録', '进度记录', '進度紀錄'];
    const emptyLabels = ['No records', '記録なし', '无记录', '無紀錄'];
    for (var index = 0; index < headings.length; index++) {
      expect(game.processKey(LogicalKeyboardKey.f8), isTrue);
      await tester.idle();
      await tester.pump();
      expect(find.text(headings[index]), findsOneWidget);
      expect(find.text(emptyLabels[index]), findsOneWidget);
      expect(find.text('진행 기록'), findsNothing);
    }
    expect(game.infoPaneMode, HDInfoPaneMode.eventLog);
    expect(tester.takeException(), isNull);
  });

  testWidgets('일반 모드에서는 필드 주 메뉴에서 언어를 선택하고 F8은 무시한다', (tester) async {
    final game = HDGameMain();
    final session = HDGameSession();
    HDDevMode().enabled = false;
    session.setScreenMode(HDScreenMode.inGame);
    session.setNewMap(MapModel()..init(20, 20));
    session.party.world = LoreWorld.newGame(
      Episode.ep1,
      Member(
        name: 'Hero',
        family: Family.fighter,
        classId: 2,
        abilities: List.filled(8, 10),
        hp: 100,
      ),
    );
    session.party.isMoving = false;
    addTearDown(() {
      session.clearCurrentMap();
      session.setScreenMode(HDScreenMode.title);
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 800, height: 480, child: HDWindowLayer()),
          ),
        ),
      ),
    );
    final waiting = host.waitForAnyKey();
    expect(game.processKey(LogicalKeyboardKey.f8), isTrue);
    await tester.idle();
    await tester.pump();
    expect(settings.selected, HDLanguage.korean);
    expect(host.isWaitingForKey, isTrue);
    host.dismissKeyWait();
    await waiting;

    final map = session.map;
    final world = session.party.world;
    final coordinates = (session.party.x, session.party.y);
    final menu = game.showMainMenu();
    await tester.pumpAndSettle();
    final main = HDWindowManager().windows.single as HDSelectionWindow;
    expect(main.choices.last, 'Language: 한국어');
    expect(find.text('Language: 한국어', findRichText: true), findsOneWidget);
    main.confirm(main.choices.length - 1);
    await tester.pumpAndSettle();
    final picker = HDWindowManager().windows.single as HDSelectionWindow;
    expect(picker.choices, [
      'Language:',
      ...HDLanguage.values.map((l) => l.choiceLabel),
    ]);
    expect(picker.selectedIndex, 1);
    picker.confirm(HDLanguage.orc.index + 1);
    await tester.idle();
    await tester.pumpAndSettle();
    await menu;
    expect(settings.selected, HDLanguage.orc);
    expect(
      (await SharedPreferences.getInstance()).getString(
        HDLanguageSettings.preferenceKey,
      ),
      'orc',
    );
    expect(session.map, same(map));
    expect(session.party.world, same(world));
    expect((session.party.x, session.party.y), coordinates);

    final again = game.showMainMenu();
    await tester.pumpAndSettle();
    final reopened = HDWindowManager().windows.single as HDSelectionWindow;
    expect(find.text('Language: 오크', findRichText: true), findsOneWidget);
    reopened.confirm(reopened.choices.length - 1);
    await tester.pumpAndSettle();
    final cancel = HDWindowManager().windows.single as HDSelectionWindow;
    expect(cancel.selectedIndex, HDLanguage.orc.index + 1);
    cancel.cancel();
    await tester.pumpAndSettle();
    await again;
    expect(settings.selected, HDLanguage.orc);
    expect(game.currentInputMode, HDInputMode.map);
  });

  testWidgets('성 출입 질문은 각 언어에서 예와 아니오를 한 번씩 표시한다', (
    tester,
  ) async {
    final game = HDGameMain();
    final engine = HDScriptEngine();
    const prompts = [
      '여기서 나가기를 원합니까?',
      '로어성에 들어가기를 원합니까?',
      'LORE 성에 들어가기를 원합니까?',
    ];
    const expected = {
      HDLanguage.english: ('Leave here?', 'Enter Castle Lore?', 'Yes', 'No'),
      HDLanguage.japanese: ('ここから出ますか？', 'ロア城に入りますか？', 'はい', 'いいえ'),
      HDLanguage.simplifiedChinese: ('要离开这里吗？', '要进入罗尔城吗？', '是', '否'),
      HDLanguage.traditionalChinese: ('要離開這裡嗎？', '要進入羅爾城嗎？', '是', '否'),
    };

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDialogPanel())),
      ),
    );
    for (final (index, prompt) in prompts.indexed) {
      await settings.select(HDLanguage.korean);
      await engine.loadFromString('Ask("$prompt")');
      final running = HDTileEventDispatcher().runExclusive(engine.run);
      await tester.pump();
      final menu = game.activeMenu!;
      expect(menu.items, [prompt, '예, 그렇습니다.', '아니오, 원하지 않습니다.']);
      final choice = index == 0 ? 2 : 1;
      try {
        for (final entry in expected.entries) {
          await settings.select(entry.key);
          await tester.pumpAndSettle();
          final (exitPrompt, enterPrompt, yes, no) = entry.value;
          final question = index == 0 ? exitPrompt : enterPrompt;
          expect(game.activeMenu, same(menu));
          expect(menu.items, [question, yes, no]);
          final visible = tester
              .widgetList<RichText>(find.byType(RichText))
              .map((widget) => widget.text.toPlainText())
              .toList();
          expect(visible, containsAll([question, yes, no]), reason: entry.key.id);
        }
      } finally {
        host.chooseMenu(menu, choice);
        await tester.pumpAndSettle();
        await running;
      }
      expect(HDSelect().result(), choice);
    }
  });
}
