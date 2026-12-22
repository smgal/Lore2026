import 'dart:ui' as ui;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/domain/window/episode_title_window.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/application/title_flow.dart';
import 'package:lore2026_app/presentation/screens/title_screen_view.dart';
import 'package:lore2026_app/presentation/screens/title_replay_view.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';
import 'package:lore2026_app/presentation/panels/window_view.dart';
import 'package:lore2026_app/presentation/screens/episode_title_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    HDWindowManager().clear();
    HDFlutterUiHost().resetForTest();
    HDGameSession().setScreenMode(HDScreenMode.title);
  });

  test('title fonts and fallback share a baseline during reveal', () async {
    for (final family in ['LoreTitle', 'LoreCreation', 'DungGeunMo']) {
      final loader = FontLoader('BaselineTest$family');
      loader.addFont(rootBundle.load('assets/fonts/$family.ttf'));
      await loader.load();
    }

    TextPainter layoutText(String text, String family, double size) {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'BaselineTest$family',
            fontFamilyFallback: const ['BaselineTestDungGeunMo'],
            fontSize: size,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    (double, double) lineMetrics(String text, String family, double size) {
      final painter = layoutText(text, family, size);
      try {
        final line = painter.computeLineMetrics().single;
        return (line.baseline, line.height);
      } finally {
        painter.dispose();
      }
    }

    Future<int> bottomInkRow(String text, String family, double size) async {
      final painter = layoutText(text, family, size);
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), Offset.zero);
      final picture = recorder.endRecording();
      painter.dispose();

      const width = 32;
      const height = 40;
      final image = await picture.toImage(width, height);
      picture.dispose();
      final pixels =
          (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      image.dispose();
      for (var row = height - 1; row >= 0; row--) {
        for (var x = 0; x < width; x++) {
          final alpha = pixels.getUint8((row * width + x) * 4 + 3);
          if (alpha >= 128) return row;
        }
      }
      throw StateError('No ink drawn for $family $text');
    }

    for (final size in [16.0, 32.0]) {
      final fallback = lineMetrics('장·짐', 'DungGeunMo', size);
      for (final family in ['LoreTitle', 'LoreCreation']) {
        expect(lineMetrics('기', family, size), fallback, reason: family);
        expect(lineMetrics('기장·짐', family, size), fallback, reason: family);
      }
      for (final (family, letter) in [
        ('LoreTitle', 'A'),
        ('LoreTitle', 'a'),
        ('LoreTitle', '0'),
        ('LoreCreation', '1'),
      ]) {
        expect(
          await bottomInkRow(letter, family, size),
          await bottomInkRow(letter, 'DungGeunMo', size),
          reason: '$family $letter at ${size}px',
        );
      }
    }
  });

  testWidgets('제목을 다섯 번 누를 때마다 개발자 모드를 전환하고 저장한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    HDDevMode().enabled = false;
    final game = HDGameMain();
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: TitleScreenView()),
    ));
    for (final enabled in [true, false]) {
      final result = game.showMenu([
        HDTitleFlow.trilogyTitle,
        HDTitleFlow.newGameLabel,
        HDTitleFlow.continueLabel,
        HDTitleFlow.creditsLabel,
        if (HDDevMode().enabled) HDTitleFlow.devMenuLabel,
      ]);
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text(HDTitleFlow.trilogyTitle));
      }
      expect(HDDevMode().enabled, !enabled);
      expect(game.activeMenu, isNotNull);
      await tester.tap(find.text(HDTitleFlow.trilogyTitle));
      await tester.pumpAndSettle();
      expect(await result, 0);
      expect(HDDevMode().enabled, enabled);
      await HDDevMode().init();
      expect(HDDevMode().enabled, enabled);
    }
  });

  testWidgets('1부는 여섯 초 뒤에도 스크롤하고 Enter로 캐릭터 생성 도입부를 연다', (tester) async {
    final title = HDEpisodeTitleWindow(1, List.filled(25, '여는 글'));
    HDWindowManager().addWindow(title);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: EpisodeTitleView(window: title),
      ),
    );
    await tester.pump(const Duration(seconds: 6));
    for (final key in [
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.controlRight,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      HDInputDispatcher().process(key);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    HDInputDispatcher().process(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(title.phase, TitlePhase.opening);
    HDInputDispatcher().process(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(await title.finished, isTrue);
  });

  testWidgets('첫 화면에서 메뉴를 방향키로 옮긴 뒤 터치로 선택한다', (tester) async {
    final game = HDGameMain();
    final items = [
      HDTitleFlow.trilogyTitle,
      ...HDTitleFlow.episodeTitles,
      HDTitleFlow.continueLabel,
      HDTitleFlow.creditsLabel,
      HDTitleFlow.devJumpLabel,
      HDTitleFlow.devMenuLabel,
    ];
    final result = game.showMenu(items, initialChoice: 3);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: TitleScreenView()),
      ),
    );
    expect(HDWindowManager().windows, isEmpty);
    final first = find.text('1] ${items[1]}');
    expect(first, findsNWidgets(3));
    expect(tester.widget<Text>(first.first).style!.color, const Color(0xff000000));
    expect(
      tester.widget<Text>(first.last).style!.color,
      const Color(0xff5555ff),
    );
    expect(
      tester.widget<Text>(find.text('3] ${items[3]}').last).style!.color,
      const Color(0xffffff55),
    );
    HDInputDispatcher().process(LogicalKeyboardKey.arrowDown);
    await tester.idle();
    await tester.pump();
    final resume = find.text('4] ${items[4]}').last;
    expect(tester.widget<Text>(resume).style!.color, const Color(0xffffff55));
    expect(find.text('7] ${items[7]}'), findsWidgets);
    final menu = game.activeMenu;
    for (final key in [LogicalKeyboardKey.escape, LogicalKeyboardKey.keyQ]) {
      expect(HDInputDispatcher().process(key), isTrue);
      await tester.pump();
      expect(game.activeMenu, same(menu));
      expect(menu!.selectedIndex, 4);
      expect(tester.widget<Text>(resume).style!.color, const Color(0xffffff55));
    }
    await tester.tap(resume);
    expect(await result, 4);
    expect(game.activeMenu, isNull);
  });

  testWidgets('개발자 메뉴를 취소하면 첫 메뉴의 4번으로 돌아온다', (tester) async {
    final game = HDGameMain();
    final engine = HDScriptEngine();
    final previousDevMode = HDDevMode().enabled;
    addTearDown(() => HDDevMode().enabled = previousDevMode);
    addTearDown(() => engine.pendingNavigation = null);
    HDDevMode().enabled = true;

    final flow = HDTitleFlow().run();
    try {
      final input = HDInputDispatcher();
      expect(input.process(LogicalKeyboardKey.digit4), isTrue);
      await tester.idle();
      expect(HDWindowManager().windows.single, isA<HDSelectionWindow>());
      expect(input.process(LogicalKeyboardKey.escape), isTrue);
      await tester.idle();
      expect(game.activeMenu!.selectedIndex, 4);
    } finally {
      engine.pendingNavigation = (path: 'test', hasExplicit: false, nx: 0, ny: 0);
      HDWindowManager().clear();
      if (game.activeMenu case final menu?) game.chooseMenu(menu, 0);
      await flow;
    }
  });

  testWidgets('Language 메뉴에서 9개 언어를 키보드와 터치로 선택한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = HDLanguageSettings();
    await settings.init();
    addTearDown(() async => settings.select(HDLanguage.korean));
    final game = HDGameMain();
    final engine = HDScriptEngine();
    final previousDevMode = HDDevMode().enabled;
    addTearDown(() => HDDevMode().enabled = previousDevMode);
    addTearDown(() => engine.pendingNavigation = null);
    HDDevMode().enabled = false;
    final flow = HDTitleFlow().run();
    try {
      await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: SizedBox(
          width: HDConfig.gameScreenWidth,
          height: HDConfig.gameScreenHeight,
          child: Stack(children: [TitleScreenView(), HDWindowLayer()]),
        )),
      ));
      final input = HDInputDispatcher();
      expect(find.text('5] Language: 한국어'), findsNWidgets(3));
      for (final language in HDLanguage.values) {
        if (language == HDLanguage.korean) {
          expect(input.process(LogicalKeyboardKey.digit5), isTrue);
        } else {
          await tester.tap(find.text('5] ${settings.menuLabel}').last);
        }
        await tester.idle();
        await tester.pump();
        final window = HDWindowManager().windows.single as HDSelectionWindow;
        expect(window.choices, [
          'Language:',
          ...HDLanguage.values.map((language) => language.choiceLabel),
        ]);
        expect(window.selectedIndex, settings.selected.index + 1);
        expect(window.maxVisibleItems, 9);
        for (final choice in HDLanguage.values) {
          expect(find.text(choice.choiceLabel), findsOneWidget);
        }
        if (language == HDLanguage.korean) {
          expect(input.process(LogicalKeyboardKey.enter), isTrue);
        } else if (language == HDLanguage.english) {
          expect(input.process(LogicalKeyboardKey.arrowDown), isTrue);
          expect(input.process(LogicalKeyboardKey.enter), isTrue);
        } else {
          await tester.tap(
            find.text(language.choiceLabel),
            kind: language == HDLanguage.japanese
                ? ui.PointerDeviceKind.mouse
                : ui.PointerDeviceKind.touch,
          );
        }
        await tester.idle();
        await tester.pump();
        expect(settings.selected, language);
        expect(find.text('5] Language: ${language.displayName}'), findsNWidgets(3));
        expect(game.activeMenu!.selectedIndex, 5);
      }
      expect(input.process(LogicalKeyboardKey.enter), isTrue);
      await tester.idle();
      await tester.pump();
      expect(input.process(LogicalKeyboardKey.escape), isTrue);
      await tester.idle();
      await tester.pump();
      expect(settings.selected, HDLanguage.draconian);
      expect(game.activeMenu!.selectedIndex, 5);
      // 기존 개발자 메뉴와 샘플의 순번도 유지한다.
      HDDevMode().enabled = true;
      game.chooseMenu(game.activeMenu!, 0);
      await tester.idle();
      await tester.pump();
      expect(game.activeMenu!.items[4], HDTitleFlow.devMenuLabel);
      expect(game.activeMenu!.items[5], HDTitleFlow.cellarLabel);
      expect(game.activeMenu!.items[6], 'Language: 드라코니안');
      expect(input.process(LogicalKeyboardKey.digit6), isTrue);
      await tester.idle();
      await tester.pump();
      expect(input.process(LogicalKeyboardKey.digit2), isTrue);
      await tester.idle();
      await tester.pump();
      expect(find.text('6] Language: English'), findsNWidgets(3));
    } finally {
      engine.pendingNavigation = (path: 'test', hasExplicit: false, nx: 0, ny: 0);
      HDWindowManager().clear();
      if (game.activeMenu case final menu?) game.chooseMenu(menu, 0);
      await flow;
    }
  });

  testWidgets('편 선택과 저장 슬롯 창은 내용에 맞는 너비로 게임 화면 중앙에 열린다', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(
        width: HDConfig.gameScreenWidth,
        height: HDConfig.gameScreenHeight,
        child: HDWindowLayer(),
      )),
    ));
    final screen = tester.getRect(find.byType(HDWindowLayer));
    for (final items in [
      [HDTitleFlow.newGameLabel, ...HDTitleFlow.episodeTitles],
      ['불러 내고 싶은 게임을 선택하십시오.', for (var i = 1; i <= 4; i++)
        '제2부  긴 이름을 가진 주인공 $i · 로어 대륙 · 774년 1월 1일'],
    ]) {
      final result = HDFlutterUiHost().showWindowMenu(items, centered: true);
      await tester.pump();
      final box = tester.getRect(find.byType(Container).first);
      final selection = HDWindowManager().windows.single as HDSelectionWindow;
      expect(box.width, HDWindowWidget.selectionBox(selection).$2);
      expect(box.width, greaterThanOrEqualTo(400));
      expect(box.center, screen.center);
      if (items.first == HDTitleFlow.newGameLabel) {
        HDInputDispatcher().process(LogicalKeyboardKey.escape);
        expect(await result, 0);
      } else {
        await tester.tap(find.text(items.last));
        expect(await result, 4);
      }
      await tester.pump();
    }
  });

  testWidgets('첫 메뉴는 숫자와 숫자패드, Enter로 고를 수 있다', (tester) async {
    final game = HDGameMain();
    final items = [HDTitleFlow.trilogyTitle, ...HDTitleFlow.episodeTitles];
    for (final (key, choice) in [
      (LogicalKeyboardKey.digit1, 1),
      (LogicalKeyboardKey.numpad3, 3),
      (LogicalKeyboardKey.numpadEnter, 2),
    ]) {
      final result = game.showMenu(items, initialChoice: 2);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      expect(HDInputDispatcher().process(key), isFalse);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      expect(game.activeMenu, isNotNull);
      HDInputDispatcher().process(key);
      expect(await result, choice);
    }
  });

  testWidgets('중앙 선택 창은 시스템 단축키를 통과시키고 하위 창 입력을 막는다', (tester) async {
    final input = HDInputDispatcher();
    final windows = HDWindowManager();
    final lowerResult = HDFlutterUiHost().showWindowMenu(['아래', '선택']);
    final result = HDFlutterUiHost().showWindowMenu(['위', '선택'], centered: true);
    final selection = windows.windows.last;

    for (final (modifier, key) in [
      (LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyQ),
      (LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.keyQ),
      (LogicalKeyboardKey.altLeft, LogicalKeyboardKey.escape),
      (LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyR),
    ]) {
      await tester.sendKeyDownEvent(modifier);
      expect(input.process(key), isFalse);
      await tester.sendKeyUpEvent(modifier);
      expect(windows.windows, hasLength(2));
      expect(selection.isVisible, isTrue);
    }

    expect(input.process(LogicalKeyboardKey.escape), isTrue);
    expect(await result, 0);
    expect(windows.windows, hasLength(1));
    expect(input.process(LogicalKeyboardKey.enter), isTrue);
    expect(await lowerResult, 1);
  });

  test('선택 창을 외부에서 닫으면 취소 결과를 한 번만 반환한다', () async {
    final windows = HDWindowManager();
    for (final close in <void Function(HDSelectionWindow)>[
      (selection) => selection.hide(),
      (_) => windows.hideTopWindow(),
      windows.removeWindow,
      (_) => windows.clear(),
    ]) {
      final result = HDFlutterUiHost().showWindowMenu(['메뉴', '선택']);
      final selection = windows.windows.single as HDSelectionWindow;
      close(selection);
      selection.cancel();
      selection.confirm();
      expect(await result, 0);
      expect(windows.windows, isEmpty);
    }
  });

  testWidgets('중앙 선택 창의 비활성 항목은 탭하거나 확정할 수 없다', (tester) async {
    final result = HDFlutterUiHost().showWindowMenu(
      ['메뉴', '활성', '비활성'],
      centered: true,
      enabledCount: 1,
    );
    final selection = HDWindowManager().windows.single as HDSelectionWindow;
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(
        width: HDConfig.gameScreenWidth,
        height: HDConfig.gameScreenHeight,
        child: HDWindowLayer(),
      )),
    ));

    final disabled = find.text('비활성');
    expect(disabled, findsOneWidget);
    expect(
      find.ancestor(
        of: disabled,
        matching: find.byWidgetPredicate(
          (widget) => widget is GestureDetector && widget.onTap != null,
        ),
      ),
      findsNothing,
    );
    selection.confirm(0);
    selection.confirm(2);
    selection.confirm(3);
    await tester.pump();
    expect(selection.isVisible, isTrue);
    selection.confirm(1);
    selection.cancel();
    expect(await result, 1);
  });

  testWidgets('편별 오프닝이 타이틀 리플레이의 틱을 멈춘다', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: TitleScreenView()),
    ));
    final replay = find.byType(TitleReplayView);
    final state = tester.state(replay);
    bool ticking() => TickerMode.valuesOf(tester.element(replay)).enabled;
    expect(ticking(), isTrue);

    final finished = HDFlutterUiHost().showEpisodeTitle(1, ['여는 글']);
    await tester.pump();
    expect(ticking(), isFalse);

    HDWindowManager().hideTopWindow();
    expect(await finished, isFalse);
    await tester.pump();
    expect(ticking(), isTrue);
    expect(tester.state(replay), same(state));
  });

  testWidgets('타이틀을 외부에서 닫으면 대기와 애니메이션이 끝난다', (tester) async {
    final windows = HDWindowManager();
    for (final close in <void Function(HDEpisodeTitleWindow)>[
      (title) => title.hide(),
      (_) => windows.hideTopWindow(),
      windows.removeWindow,
      (_) => windows.clear(),
    ]) {
      final finished = HDFlutterUiHost().showEpisodeTitle(1, ['여는 글']);
      final title = windows.windows.single as HDEpisodeTitleWindow;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: EpisodeTitleView(window: title),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      close(title);
      title.hide();
      title.advance();
      await tester.idle();
      expect(await finished, isFalse);
      expect(windows.windows, isEmpty);
      expect(tester.binding.transientCallbackCount, 0);
    }
  });

  testWidgets('메시지의 빈 곳을 눌러 진행하고 긴 오류는 스크롤로 읽는다', (tester) async {
    final game = HDGameMain();
    final wait = game.waitForAnyKey();
    final error = List.generate(12, (i) => '오류 $i').join('\n');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: TitleScreenView(error: error)),
      ),
    );
    expect(tester.takeException(), isNull);
    final scroll = Scrollable.of(tester.element(find.text(error))).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    final box = tester.getRect(find.byType(SingleChildScrollView).first);
    await tester.tapAt(box.center);
    expect(game.isWaitingForKey, isFalse);
    await wait;
  });

  for (final episode in [1, 2, 3]) {
    testWidgets('제$episode부 프레임은 게임 화면을 채우고 여는 글은 중앙 영역에 놓인다', (tester) async {
      final title = HDEpisodeTitleWindow(episode, ['여는 글']);
      final view = find.byType(EpisodeTitleView);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: HDConfig.gameScreenWidth,
              height: HDConfig.gameScreenHeight,
              child: EpisodeTitleView(window: title),
            ),
          ),
        ),
      );
      final screen = tester.getRect(view);
      final frame = find
          .descendant(of: view, matching: find.byType(CustomPaint))
          .first;
      expect(tester.getRect(frame), screen);
      await tester.pump(const Duration(seconds: 1));
      final contentLeft = screen.center.dx - 320;
      expect(tester.getTopLeft(find.text('여는 글')).dx, contentLeft + 71);

      await tester.tapAt(screen.topLeft + const Offset(10, 100));
      await tester.pump();
      expect(await title.finished, isTrue);
      expect(title.isVisible, isFalse);
    });

    testWidgets('제$episode부 여는 글의 이동, 색 변화, 캐릭터 생성 자동 전환', (tester) async {
      final title = HDEpisodeTitleWindow(
        episode,
        List.generate(12, (i) => '줄 $i'),
      );
      HDWindowManager().addWindow(title);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: HDWindowLayer(),
        ),
      );
      await tester.pump(Duration(milliseconds: episode == 3 ? 976 : 610));

      final line = find.text('줄 0');
      double y() => tester.getTopLeft(line).dy;
      Color color() => tester.widget<Text>(line).style!.color!;
      final entryY = y();
      final entryColor = color();
      await tester.pump(const Duration(milliseconds: 1200));
      expect(y(), lessThan(entryY));
      expect(color().g, greaterThan(entryColor.g));

      final exitStarts = episode == 1 ? 7 * 2500 : 8 * 2400;
      await tester.pump(Duration(milliseconds: exitStarts - 1200));
      final exitColor = color();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(color().g, lessThan(exitColor.g));
      await tester.pump(const Duration(seconds: 90));
      expect(line, findsNothing);
      expect(await title.finished, isTrue);
      expect(title.isVisible, isFalse);
    });
  }
}
