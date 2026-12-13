import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/menu_flows.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final host = HDFlutterUiHost();
  final session = HDGameSession();

  Future<HDSelectionWindow> openStatusSubmenu() async {
    await Future<void>.delayed(Duration.zero);
    final mainMenu = HDWindowManager().windows.last as HDSelectionWindow;
    expect(mainMenu.choices[1], '일행 또는 개인의 상태를 본다');
    mainMenu.confirm(1);
    await Future<void>.delayed(Duration.zero);
    return HDWindowManager().windows.last as HDSelectionWindow;
  }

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

  test('이벤트 로그 상태에서 주 메뉴 → 상태 하위 메뉴의 "일행의 상황을 본다"를 고르면 좌하단이 즉시 전환된다', () async {
    await host.addLog('@C일행은 독이 있는 늪에 들어갔다!!!@@', isDialogue: false);
    expect(host.infoPaneMode, HDInfoPaneMode.eventLog);

    final menuFuture = HDMenuFlows().showMainMenu();
    final sub = await openStatusSubmenu();
    sub.confirm(1); // 1. 일행의 상황을 본다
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

  test('주 메뉴 → 상태 하위 메뉴의 "개인의 상황을 본다"에서 인물을 고르면 좌하단이 개인 상황으로 즉시 전환된다', () async {
    game.party.world = LoreWorld(
      episode: Episode.ep3,
      seats: [
        Member(
          name: '슴갈',
          family: Family.fighter,
          classId: 2,
          level: 5,
          abilities: const [12, 10, 10, 12, 10, 12, 12, 10],
          hp: 100,
        ),
        Member(
          name: '카노푸스',
          family: Family.mage,
          classId: 1,
          level: 6,
          abilities: const [10, 15, 14, 10, 12, 10, 10, 10],
          hp: 90,
          mp: 60,
        ),
        null,
        null,
        null,
        null,
      ],
    );

    final menuFuture = HDMenuFlows().showMainMenu();
    final sub = await openStatusSubmenu();
    sub.confirm(2); // 2. 개인의 상황을 본다
    await Future<void>.delayed(Duration.zero);

    final seatMenu = HDWindowManager().windows.last as HDSelectionWindow;
    seatMenu.confirm(2); // 2번: 카노푸스 (seat 1)
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.characterStatus);
    expect(host.infoPaneSeat, 1);
    expect(host.isWaitingForKey, isFalse);
    expect(game.currentInputMode, HDInputMode.map);
    expect(host.consoleLog.events, isEmpty);
  });

  test('상태 하위 메뉴 3번(물품/크리스탈)·4번(건강 상태 토글)·1번(기본 복귀)과 맵 이동이 하단 패널을 전환·초기화한다', () async {
    // 3. 일행이 가진 물품을 확인 → 좌하단 inventory(물품 탭) 전환.
    var menuFuture = HDMenuFlows().showMainMenu();
    var sub = await openStatusSubmenu();
    expect(sub.choices[3], '일행이 가진 물품을 확인');
    sub.confirm(3);
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.inventory);
    expect(host.inventoryTab, HDInventoryTab.items);
    expect(host.isWaitingForKey, isFalse);
    expect(host.consoleLog.events, isEmpty);

    // 물품 탭에서 다시 3번 → 크리스탈 탭 전환.
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    expect(sub.choices[3], '크리스탈을 확인');
    sub.confirm(3);
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.inventory);
    expect(host.inventoryTab, HDInventoryTab.crystals);

    // 4. 일행의 건강 상태를 본다 → 우하단 health 전환.
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    expect(sub.choices[4], '일행의 건강 상태를 본다');
    sub.confirm(4);
    await menuFuture;

    expect(host.statusPaneMode, HDStatusPaneMode.health);

    // 4번을 다시 열면 복귀 문구로 바뀌어 있고 선택 시 overview로 복귀.
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    expect(sub.choices[4], '일행의 기본 상태표로 돌아간다');
    sub.confirm(4);
    await menuFuture;

    expect(host.statusPaneMode, HDStatusPaneMode.overview);

    // 건강 상태 + 물품 화면 상태에서 1번("일행의 상황을 본다") → 양쪽 모두 기본 복귀.
    host.showStatusPane(HDStatusPaneMode.health);
    host.showInfoPane(HDInfoPaneMode.inventory);
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    sub.confirm(1);
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(host.statusPaneMode, HDStatusPaneMode.overview);

    // 새 맵 이동 시에도 건강 상태표가 기본으로 복귀.
    host.showStatusPane(HDStatusPaneMode.health);
    session.setNewMap(MapModel()..init(20, 20));
    await Future<void>.delayed(Duration.zero);

    expect(host.statusPaneMode, HDStatusPaneMode.overview);
  });

  test('원작 단축키(P/I/V/Q)와 F1~F4가 토글·순환으로 동작한다', () {
    game.party.world = LoreWorld(
      episode: Episode.ep3,
      seats: [
        Member(
          name: '슴갈',
          family: Family.fighter,
          classId: 2,
          level: 5,
          abilities: const [12, 10, 10, 12, 10, 12, 12, 10],
          hp: 100,
        ),
        Member(
          name: '카노푸스',
          family: Family.mage,
          classId: 1,
          level: 6,
          abilities: const [10, 15, 14, 10, 12, 10, 10, 10],
          hp: 90,
          mp: 60,
        ),
        null,
        null,
        null,
        null,
      ],
    );
    final dispatcher = HDInputDispatcher();

    // F2 / I: 가진 물품 열기 → 재입력 시 물품 ↔ 크리스탈 토글.
    expect(dispatcher.process(LogicalKeyboardKey.f2), isTrue);
    expect(host.infoPaneMode, HDInfoPaneMode.inventory);
    expect(host.inventoryTab, HDInventoryTab.items);

    expect(dispatcher.process(LogicalKeyboardKey.f2), isTrue);
    expect(host.inventoryTab, HDInventoryTab.crystals);

    expect(dispatcher.process(LogicalKeyboardKey.keyI), isTrue);
    expect(host.inventoryTab, HDInventoryTab.items);

    // F3 / V: 개인 상황 열기 → 재입력 시 동료 순환 (0 → 1 → 0).
    expect(dispatcher.process(LogicalKeyboardKey.f3), isTrue);
    expect(host.infoPaneMode, HDInfoPaneMode.characterStatus);
    expect(host.infoPaneSeat, 0);

    expect(dispatcher.process(LogicalKeyboardKey.keyV), isTrue);
    expect(host.infoPaneSeat, 1);

    expect(dispatcher.process(LogicalKeyboardKey.f3), isTrue);
    expect(host.infoPaneSeat, 0);

    // F4 / Q: 건강 상태표 토글.
    expect(dispatcher.process(LogicalKeyboardKey.f4), isTrue);
    expect(host.statusPaneMode, HDStatusPaneMode.health);

    expect(dispatcher.process(LogicalKeyboardKey.keyQ), isTrue);
    expect(host.statusPaneMode, HDStatusPaneMode.overview);

    // F1 / P: 일행 상황 + 기본 상태표 복귀.
    host.showStatusPane(HDStatusPaneMode.health);
    expect(dispatcher.process(LogicalKeyboardKey.f1), isTrue);
    expect(host.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(host.statusPaneMode, HDStatusPaneMode.overview);

    host.showInfoPane(HDInfoPaneMode.inventory);
    expect(dispatcher.process(LogicalKeyboardKey.keyP), isTrue);
    expect(host.infoPaneMode, HDInfoPaneMode.partyStatus);
  });
}
