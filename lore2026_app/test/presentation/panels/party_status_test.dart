import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/menu_flows.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final host = HDFlutterUiHost();
  final session = HDGameSession();

  setUp(() {
    host.resetForTest();
    HDWindowManager().clear();
    session.clearCurrentMap();
    session.setScreenMode(HDScreenMode.inGame);
    session.setNewMap(MapModel()..init(20, 20));
    game.party.isMoving = false;
  });

  tearDown(() {
    host.resetForTest();
    HDWindowManager().clear();
    session.clearCurrentMap();
    session.setScreenMode(HDScreenMode.title);
  });

  test('이벤트 로그 상태에서 주 메뉴의 "일행의 상황을 본다"를 고르면 좌하단이 즉시 전환된다', () async {
    await host.addLog('@C일행은 독이 있는 늪에 들어갔다!!!@@', isDialogue: false);
    expect(host.infoPaneMode, HDInfoPaneMode.eventLog);

    final menuFuture = HDMenuFlows().showMainMenu();
    await Future<void>.delayed(Duration.zero);

    final selection = HDWindowManager().windows.last as HDSelectionWindow;
    selection.confirm(1); // 1. 일행의 상황을 본다
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(host.isWaitingForKey, isFalse);
    expect(game.currentInputMode, HDInputMode.map);
    expect(host.consoleLog.events, isEmpty);
  });

  test('새 맵으로 이동하면 진행 기록이 비워지고 좌하단이 일행 상황으로 복귀한다', () async {
    await host.addLog('@C일행은 용암 지대로 들어섰다!!!@@', isDialogue: false);
    expect(host.infoPaneMode, HDInfoPaneMode.eventLog);
    expect(host.consoleLog.progress, isNotEmpty);

    session.setNewMap(MapModel()..init(20, 20));
    await Future<void>.delayed(Duration.zero);

    expect(host.consoleLog.progress, isEmpty);
    expect(host.infoPaneMode, HDInfoPaneMode.partyStatus);
  });
}
