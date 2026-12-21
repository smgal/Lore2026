import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/scripting/text_template.dart';
import 'package:lore2026_app/application/select.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';
import 'package:lore2026_app/presentation/panels/console_panel.dart';
import 'package:lore2026_app/utils/hd_text_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final host = HDFlutterUiHost();
  Future<void> openDialog(WidgetTester tester) async {
    host.clearLogs();
    await tester.runAsync(() async {
      await (FontLoader(
        'DungGeunMo',
      )..addFont(rootBundle.load('assets/fonts/DungGeunMo.ttf'))).load();
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDialogPanel())),
      ),
    );
  }

  testWidgets('공백 없는 긴 본문은 빠짐없이 읽고 나서 선택지를 표시한다', (tester) async {
    await openDialog(tester);
    final body = '가' * 120;
    final flow = HDTileEventDispatcher().runExclusive(() async {
      await host.addLog('@B$body@@');
      for (var i = 0; i < 10; i++) {
        await host.addLog('본문 $i');
      }
      await host.showMenu(['질문', '예', '아니오'], clearLogs: false);
    });
    for (var i = 0; i < 20 && !host.isWaitingForKey; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump();
    expect(host.isWaitingForKey, isTrue);
    expect(host.activeMenu, isNull);
    final lines = host.consoleLog.events.toList();
    final hint = find.text('▼▼▼');
    expect(lines, hasLength(14));
    expect(
      tester.getBottomLeft(find.text('본문 8', findRichText: true)).dy,
      lessThan(tester.getTopLeft(hint).dy),
    );
    double opacity() => tester
        .widget<Opacity>(
          find.ancestor(of: hint, matching: find.byType(Opacity)).first,
        )
        .opacity;
    expect(opacity(), 1);
    await tester.pump(const Duration(milliseconds: 499));
    expect(opacity(), 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(opacity(), 0);
    await tester.pump(const Duration(milliseconds: 500));
    expect(opacity(), 1);
    final input = HDInputDispatcher();
    expect(input.process(LogicalKeyboardKey.shiftLeft), isFalse);
    expect(input.process(LogicalKeyboardKey.arrowDown), isTrue);
    await tester.pumpAndSettle();
    expect(host.consoleLog.events.take(lines.length - 1), lines.skip(1));
    lines.add(host.consoleLog.events.last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(hint, findsNothing);
    expect(find.text('계속하려면 누르십시오 ...'), findsOneWidget);
    expect(input.process(LogicalKeyboardKey.arrowDown), isFalse);
    expect(input.process(LogicalKeyboardKey.space), isTrue);
    await tester.pumpAndSettle();
    expect(lines.skip(lines.length - 10), List.generate(10, (i) => '본문 $i'));
    final wrapped = lines.take(lines.length - 10);
    expect(wrapped, everyElement(startsWith('@B')));
    expect(
      wrapped.map((s) => HDTextUtils.parseRichText(s).toPlainText()).join(),
      body,
    );
    expect(find.text('아니오', findRichText: true), findsOneWidget);
    host.chooseMenu(host.activeMenu!, 1);
    await flow;
  });

  testWidgets('한 쪽보다 긴 선택지에서 첫 항목과 끝 항목을 오가며 선택한다', (tester) async {
    await openDialog(tester);
    final items = ['질문', for (var i = 1; i <= 7; i++) '선' * 31 + '$i'];
    var result = 0;
    final flow = HDTileEventDispatcher().runExclusive(() async {
      result = await host.showMenu(items, clearLogs: false);
    });
    await tester.pumpAndSettle();
    final input = HDInputDispatcher();
    for (final index in [7, 1, 7]) {
      input.process(
        index == 7 ? LogicalKeyboardKey.arrowUp : LogicalKeyboardKey.arrowDown,
      );
      await tester.pumpAndSettle();
      expect(host.activeMenu!.selectedIndex, index);
      final view = tester.getRect(find.byType(SingleChildScrollView));
      final row = tester.getRect(find.text(items[index], findRichText: true));
      expect(row.top, greaterThanOrEqualTo(view.top - 0.01));
      expect(row.bottom, lessThanOrEqualTo(view.bottom + 0.01));
    }
    input.process(LogicalKeyboardKey.enter);
    await flow;
    expect(result, 7);
  });

  testWidgets('로어성 출구에서 스켈레톤의 대사와 합류 선택지가 넘치지 않는다', (tester) async {
    await openDialog(tester);
    final script = await tester.runAsync(
      () => rootBundle.loadString('assets/ep1/npcs/skeleton/dialog.cm2'),
    );
    final speech = RegExp(r'NPC::Say\("([^"]+)"\)').allMatches(script!);
    expect(speech, hasLength(2));
    final flow = HDTileEventDispatcher().runExclusive(() async {
      final ask = HDSelect()
        ..init()
        ..add('여기서 나가기를 원합니까?')
        ..add('예, 그렇습니다.')
        ..add('아니오, 원하지 않습니다.');
      await ask.run();
      await host.addLog('당신이 LORE 성을 떠나려는 순간 누군가가 당신을 불렀다.');
      for (final match in speech) {
        await host.addLog(
          formatSpeech('스켈레톤', match[1]!),
          paragraphBreakBefore: true,
        );
      }
      final select = HDSelect()
        ..init()
        ..add('어떻게 하겠습니까?')
        ..add('당신을 환영하오.')
        ..add('미안하지만 안 되겠소.');
      await select.run();
    });
    await tester.pump();
    host.chooseMenu(host.activeMenu!, 1);
    for (var i = 0; i < 25 && host.activeMenu == null; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (host.isWaitingForKey) host.dismissKeyWait();
    }
    await tester.pump();
    expect(find.text('미안하지만 안 되겠소.', findRichText: true), findsOneWidget);
    host.chooseMenu(host.activeMenu!, 1);
    await flow;
    expect(HDSelect().result(), 1);
    host.clearLogs();
  });

  testWidgets('화자 대사 사이에 화면상 빈 줄 한 줄이 생긴다', (tester) async {
    await openDialog(tester);
    final first = find.text('로드안: 나는 Lord Ahn이오.', findRichText: true);
    final second = find.text('로드안: 이야기를 시작하겠소.', findRichText: true);
    final flow = HDTileEventDispatcher().runExclusive(() async {
      await host.addLog(
        formatSpeech('로드안', '나는 Lord Ahn이오.'),
        paragraphBreakBefore: true,
      );
      await host.addLog(
        formatSpeech('로드안', '이야기를 시작하겠소.'),
        paragraphBreakBefore: true,
      );
    });
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();
    expect(host.consoleLog.events, hasLength(3));
    expect(first, findsOneWidget);
    expect(second, findsOneWidget);
    expect(
      tester.getTopLeft(second).dy - tester.getBottomLeft(first).dy,
      closeTo(HDConfig.consoleFontSize * HDConfig.consoleLineHeight, 0.1),
    );
    host.dismissKeyWait();
    await tester.pumpAndSettle();
    await flow;
  });
}
