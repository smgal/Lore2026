import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';

/// 대화 창의 한 쪽 — 머리글이 있으면 그만큼 줄을 덜 담는다.
///
/// 1부 오프닝은 머리글(「오래전부터 만날 운명이었던 당신에게 드리는 글」) 아래에
/// 긴 글을 낸다. 늘 13줄을 담던 때는 13번째 줄이 「계속하려면 누르십시오 ...」
/// 줄을 덮었다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final host = HDFlutterUiHost();

  tearDown(() {
    host.dismissKeyWait();
    host.clearLogs();
  });

  test('머리글이 없으면 14줄, 한 줄 머리글이 있으면 11줄', () {
    host.clearLogs();
    expect(host.linesPerPage, 14);
    host.setHeader('오래전부터 만날 운명이었던 당신에게 드리는 글');
    expect(host.linesPerPage, 11);
  });

  test('줄바꿈된 선택지가 남은 공간을 넘으면 본문을 읽은 뒤 선택한다', () async {
    host.setHeader('질문');
    for (var i = 0; i < host.linesPerPage - 2; i++) {
      await host.addLog('본문');
    }
    final choice = host.showMenu(['질문', '긴 선택지 ' * 12], clearLogs: false);
    expect(host.isWaitingForKey, isTrue);
    expect(host.activeMenu, isNull);
    expect(host.consoleLog.events, hasLength(9));
    host.dismissKeyWait();
    await Future<void>.delayed(Duration.zero);
    expect(host.header, '질문');
    expect(host.consoleLog.events, isEmpty);
    host.chooseMenu(host.activeMenu!, 1);
    expect(await choice, 1);
  });

  test('머리글을 유지하고 입력마다 본문 한 줄만 밀어 올린다', () async {
    host.clearLogs();
    host.setHeader('알비레오의 예언서');
    for (var i = 1; i <= 11; i++) {
      await host.addLog('줄 $i');
    }
    expect(host.isWaitingForKey, isFalse);
    expect(host.hasNextLine, isFalse);
    for (var next = 12; next <= 13; next++) {
      final writing = host.addLog('줄 $next');
      expect(host.isWaitingForKey, isTrue);
      expect(host.hasNextLine, isTrue);
      expect(host.consoleLog.events.last, '줄 ${next - 1}');
      host.dismissKeyWait();
      await writing;
      expect(host.hasNextLine, isFalse);
      expect(
        host.consoleLog.events,
        List.generate(11, (i) => '줄 ${next - 10 + i}'),
      );
      expect(host.header, '알비레오의 예언서');
    }
  });
}
