import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/scripting/text_template.dart';
import 'package:lore2026_app/application/select.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/panels/console_panel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('로어성 출구에서 스켈레톤의 대사와 합류 선택지가 넘치지 않는다', (tester) async {
    final host = HDFlutterUiHost();
    final script = await tester.runAsync(() async {
      await (FontLoader(
        'DungGeunMo',
      )..addFont(rootBundle.load('assets/fonts/DungGeunMo.ttf'))).load();
      return rootBundle.loadString('assets/ep1/CastleLore.cm2');
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDialogPanel())),
      ),
    );
    final speech = RegExp(r'Say\("스켈레톤", "([^"]+)"\)').allMatches(script!);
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
        await host.addLog(formatSpeech('스켈레톤', match[1]!));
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
      expect(host.isWaitingForKey, isFalse);
    }
    await tester.pump();
    expect(find.text('미안하지만 안 되겠소.', findRichText: true), findsOneWidget);
    host.chooseMenu(host.activeMenu!, 1);
    await flow;
    expect(HDSelect().result(), 1);
    host.clearLogs();
  });
}
