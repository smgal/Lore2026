import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HDGameMain();
  final host = HDFlutterUiHost();
  final lines = host.consoleLog.events;

  setUp(() {
    host.resetForTest();
    host.beginNarrative();
  });
  tearDown(() {
    host.dismissKeyWait();
    host.resetForTest();
  });

  Future<void> finish({bool wait = false, bool autoFlush = true}) async {
    final done = host.endNarrative(autoFlush: autoFlush);
    expect(host.isWaitingForKey, wait);
    if (wait) host.dismissKeyWait();
    await done;
    expect(host.isWaitingForKey, isFalse);
    expect(host.viewMode, HDConsoleViewMode.progress);
  }

  test('CM2에서 직접 넘긴 보상과 다음 결과가 함께 남는다', () async {
    final engine = HDScriptEngine();
    await engine.loadFromString('''
Notice("황금 + 5")
PressAnyKey()
Result("문이 열렸다.")
''');
    engine.setScriptMode(HDTileAction.event.scriptMode);
    final running = engine.run();
    await Future<void>.delayed(Duration.zero);
    expect(host.isWaitingForKey, isTrue);
    host.dismissKeyWait();
    await running;
    await finish();
    expect(lines, ['@B[ 황금 + 5 ]@@', '문이 열렸다.']);
    expect(host.consoleLog.progress, [lines.first]);
  });

  test('CM2 화자 대사는 앞에 본문이 있을 때만 한 줄 띄운다', () async {
    final engine = HDScriptEngine();
    await engine.loadFromString('''
Say("로드안", "나는 Lord Ahn이오.")
Say("로드안", "이제부터 이야기를 시작하겠소.")
Talk("잠시 뒤 경비가 다가왔다.")
Say("경비", "안녕하시오.")
Say("", "화자 없는 글.")
Notice("황금 + 5")
''');
    await engine.run();
    expect(lines, [
      '@B로드안@@: 나는 Lord Ahn이오.',
      '',
      '@B로드안@@: 이제부터 이야기를 시작하겠소.',
      '잠시 뒤 경비가 다가왔다.',
      '',
      '@B경비@@: 안녕하시오.',
      '화자 없는 글.',
      '@B[ 황금 + 5 ]@@',
    ]);
    await finish(wait: true);
    expect(lines, ['@B[ 황금 + 5 ]@@']);
  });

  test('가득 찬 화면에서 빈 줄과 다음 화자 대사를 함께 넘긴다', () async {
    for (var i = 0; i < host.linesPerPage; i++) {
      await host.addLog('줄 $i');
    }
    final next = host.addLog('@B경비@@: 안녕하시오.', paragraphBreakBefore: true);
    expect(host.isWaitingForKey, isTrue);
    host.dismissKeyWait();
    await next;
    expect(host.isWaitingForKey, isFalse);
    expect(lines, hasLength(host.linesPerPage));
    expect(lines.sublist(lines.length - 2), ['', '@B경비@@: 안녕하시오.']);
    await finish(wait: true);
  });

  test('결과는 취소·무출력·진행 기록을 거쳐 다음 본문에서 교체된다', () async {
    await host.addLog('저장 완료', kind: ConsoleLine.result);
    await finish();
    host.beginNarrative();
    await finish();
    host.beginNarrative();
    await host.addLog('걸음', isDialogue: false);
    await finish();
    expect(lines, ['저장 완료']);
    host.beginNarrative();
    await host.addLog('문이 열렸다', kind: ConsoleLine.result);
    await finish();
    expect(lines, ['문이 열렸다']);
  });

  test('대사와 보상 여러 쪽을 읽으면 보상만 남고 진행 기록은 중복되지 않는다', () async {
    host.setHeader('성주');
    await host.addLog('잘 왔소.');
    await host.addLog('@B[ EXP + 10 ]@@', kind: ConsoleLine.result);
    final page = host.waitForAnyKey();
    host.dismissKeyWait();
    await page;
    host.clearLogs(keepResults: true);
    await host.addLog('이 열쇠를 받으시오.');
    await host.addLog('물의 열쇠', kind: ConsoleLine.result);
    await finish(wait: true);
    expect(lines, ['@B[ EXP + 10 ]@@', '물의 열쇠']);
    expect(host.header, isEmpty);
    expect(host.consoleLog.progress, ['@B[ EXP + 10 ]@@']);
  });

  test('푯말은 한 번 읽고 유지하며 일반 대사는 읽은 뒤 닫는다', () async {
    final engine = HDScriptEngine();
    await engine.loadFromString('Talk("레버 (25,27)")');
    engine.setScriptMode(HDTileAction.sign.scriptMode);
    await engine.run();
    await finish(wait: true);
    expect(lines, ['레버 (25,27)']);
    host.beginNarrative();
    await engine.loadFromString('Talk("안녕하시오.")');
    engine.setScriptMode(HDTileAction.talk.scriptMode);
    await engine.run();
    expect(lines, ['안녕하시오.']);
    await finish(wait: true);
    expect(lines, isEmpty);
  });

  test('명시적 삭제와 장면 전환은 이전 결과를 복원하지 않는다', () async {
    await host.addLog('이전', kind: ConsoleLine.result);
    host.clearLogs();
    await finish();
    expect(lines, isEmpty);
    host.beginNarrative();
    await host.addLog('전환', kind: ConsoleLine.result);
    await finish(autoFlush: false);
    expect(lines, isEmpty);
  });

  test('넘친 결과는 쪽 경계에서만 기다리고 최근 한 화면만 남는다', () async {
    final size = host.linesPerPage;
    for (var i = 0; i < size; i++) {
      await host.addLog('줄 $i', kind: ConsoleLine.result);
    }
    final next = host.addLog('마지막', kind: ConsoleLine.result);
    expect(host.isWaitingForKey, isTrue);
    host.dismissKeyWait();
    await next;
    await finish();
    expect(lines, hasLength(size));
    expect(lines.first, '줄 1');
    expect(lines.last, '마지막');
  });
}
