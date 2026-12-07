import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/window/episode_title_window.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';
import 'package:lore2026_app/presentation/panels/window_view.dart';
import 'package:lore2026_app/presentation/screens/episode_title_view.dart';

void main() {
  tearDown(HDWindowManager().clear);

  testWidgets('1부는 여섯 초 뒤에도 스크롤하고 Enter로 메뉴 그림자와 본문을 차례로 그린다', (tester) async {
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
    expect(title.phase, TitlePhase.menu);
    expect(find.text('여는 글'), findsNothing);
    expect(find.text(title.choices[1]), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.widget<Text>(find.text(title.choices[1])).style!.color,
      const Color(0xff000000),
    );
    await tester.pump(const Duration(milliseconds: 480));
    final first = find.text(title.choices[1]).last;
    expect(tester.widget<Text>(first).style!.color, const Color(0xff5555ff));
    HDInputDispatcher().process(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(title.selectedIndex, 1);
    expect(tester.widget<Text>(first).style!.color, const Color(0xffffff55));
    HDInputDispatcher().process(LogicalKeyboardKey.numpad2);
    expect(await title.result, 2);
  });

  testWidgets('숫자 메뉴에서 첫 Enter는 선택만 표시하고 두 번째 Enter가 확정한다', (tester) async {
    final title = HDEpisodeTitleWindow(2, ['여는 글']);
    HDWindowManager().addWindow(title);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: EpisodeTitleView(window: title),
      ),
    );
    title.advance();
    await tester.pump();
    HDInputDispatcher().process(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(title.isVisible, isTrue);
    expect(title.cursorMoved, isTrue);
    HDInputDispatcher().process(LogicalKeyboardKey.numpadEnter);
    expect(await title.result, 1);
  });

  for (final episode in [1, 2, 3]) {
    testWidgets('제$episode부 여는 글의 이동, 색 변화, 메뉴 전환', (tester) async {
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
      expect(title.phase, TitlePhase.menu);
      expect(line, findsNothing);
      expect(title.selectedIndex, episode == 3 ? 2 : 1);

      final result = title.result;
      HDInputDispatcher().process(LogicalKeyboardKey.digit1);
      if (episode == 1) {
        await tester.pump();
        expect(title.phase, TitlePhase.creationIntro);
        await tester.pump(const Duration(seconds: 4));
        expect(find.text('캐릭터 만들기 프로그램   제 1.5 탄'), findsWidgets);
        await tester.pump(const Duration(seconds: 2));
      }
      expect(await result, 1);
    });
  }

  testWidgets('건너뛴 입력을 메뉴에서 다시 쓰지 않고 3부 제작 개요를 보고 돌아온다', (tester) async {
    final title = HDEpisodeTitleWindow(3, ['첫 줄']);
    HDWindowManager().addWindow(title);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: HDWindowLayer(),
      ),
    );
    HDInputDispatcher().process(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(title.phase, TitlePhase.menu);
    await tester.tap(find.text('이 게임 제작의  개요').last);
    await tester.pump();
    expect(title.phase, TitlePhase.staff);
    HDInputDispatcher().process(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(title.phase, TitlePhase.opening);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('첫 줄'), findsOneWidget);
    await tester.tap(find.text('첫 줄'));
    await tester.pump();
    HDInputDispatcher().process(LogicalKeyboardKey.escape);
    expect(await title.result, 0);
  });
}
