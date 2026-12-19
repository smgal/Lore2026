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

Member _fighter(String name) => Member(
  name: name,
  family: Family.fighter,
  level: 5,
  abilities: List.filled(8, 10),
  hp: 100,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final host = HDFlutterUiHost();
  final session = HDGameSession();

  Future<HDSelectionWindow> nextMenu() async {
    await Future<void>.delayed(Duration.zero);
    return HDWindowManager().windows.single as HDSelectionWindow;
  }

  Future<HDSelectionWindow> openStatusSubmenu([
    String label = '일행의 상태를 본다',
  ]) async {
    final mainMenu = await nextMenu();
    expect(mainMenu.choices, contains(label));
    mainMenu.confirm(mainMenu.choices.indexOf(label));
    return nextMenu();
  }

  setUp(() {
    host.resetForTest();
    HDWindowManager().clear();
    session.clearCurrentMap();
    session.setScreenMode(HDScreenMode.inGame);
    session.setNewMap(MapModel()..init(20, 20));
    game.party.world = LoreWorld.newGame(Episode.ep3, _fighter('주인공'));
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

  test(
    '주 메뉴 → 상태 하위 메뉴의 "개인의 상황을 본다"에서 인물을 고르면 좌하단이 개인 상황으로 즉시 전환된다',
    () async {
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
      final sub = await openStatusSubmenu('개인의 상태와 장비');
      expect(sub.choices, ['개인의 상태와 장비', '개인의 상황을 본다', '무기 장착 및 해제']);
      sub.confirm(1);
      await Future<void>.delayed(Duration.zero);

      final seatMenu = HDWindowManager().windows.last as HDSelectionWindow;
      seatMenu.confirm(2); // 2번: 카노푸스 (seat 1)
      await menuFuture;

      expect(host.infoPaneMode, HDInfoPaneMode.characterStatus);
      expect(host.infoPaneSeat, 1);
      expect(host.isWaitingForKey, isFalse);
      expect(game.currentInputMode, HDInputMode.map);
      expect(host.consoleLog.characterDetails?.name, '카노푸스');
      await host.addLog('새 메시지');
      expect(host.consoleLog.characterDetails, isNull);
      expect(host.consoleLog.events, ['새 메시지']);
    },
  );

  test('일행 메뉴의 물품·건강·기본 화면 전환과 맵 이동이 하단 패널에 반영된다', () async {
    var menuFuture = HDMenuFlows().showMainMenu();
    var sub = await openStatusSubmenu();
    expect(sub.choices[2], '일행이 가진 물품을 확인');
    sub.confirm(2);
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.inventory);
    expect(host.inventoryTab, HDInventoryTab.items);
    expect(host.isWaitingForKey, isFalse);
    expect(host.consoleLog.events, isEmpty);

    // 물품 탭에서 다시 선택하면 크리스탈 탭으로 전환한다.
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    expect(sub.choices[2], '크리스탈을 확인');
    sub.confirm(2);
    await menuFuture;

    expect(host.infoPaneMode, HDInfoPaneMode.inventory);
    expect(host.inventoryTab, HDInventoryTab.crystals);

    // 일행의 건강 상태를 본다 → 우하단 health 전환.
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    expect(sub.choices[3], '일행의 건강 상태를 본다');
    sub.confirm(3);
    await menuFuture;

    expect(host.statusPaneMode, HDStatusPaneMode.health);

    // 다시 열면 복귀 문구로 바뀌어 있고 선택 시 overview로 복귀.
    menuFuture = HDMenuFlows().showMainMenu();
    sub = await openStatusSubmenu();
    expect(sub.choices[3], '일행의 기본 상태표로 돌아간다');
    sub.confirm(3);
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

  test('정렬은 정식 동료끼리만 자리를 바꾼다', () async {
    final first = _fighter('첫 동료');
    final second = _fighter('둘째 동료')..unconscious = 1;
    final world = game.party.world
      ..join(first)
      ..join(second)
      ..join(_fighter('숨은 동료')..hidden = true)
      ..setAssistant(_fighter('보조 일원'));
    final flow = game.showMainMenu();
    final submenu = await openStatusSubmenu();
    expect(submenu.choices.sublist(4), ['일행의 순서를 정렬', '일행에서 제외 시킴']);
    submenu.confirm(4);
    final firstChoice = await nextMenu();
    expect(firstChoice.choices.skip(1), ['첫 동료', '둘째 동료']);
    firstChoice.confirm(1);
    final secondChoice = await nextMenu();
    expect(secondChoice.choices.skip(1), ['둘째 동료']);
    secondChoice.confirm(1);
    await flow.timeout(const Duration(seconds: 2));
    expect(host.isWaitingForKey, isFalse);
    expect(game.eventLogs, isNotEmpty);
    expect(world.member(1), same(second));
    expect(world.member(2), same(first));
  });

  test('제외 후보가 한 명이면 숨기고 보조 일원은 후보에 포함한다', () async {
    final companion = _fighter('동료')..weapon = weaponTable.first.key;
    final world = game.party.world..join(companion);
    var flow = game.showMainMenu();
    var submenu = await openStatusSubmenu();
    expect(submenu.choices, hasLength(4));
    submenu.cancel();
    await flow;

    world.setAssistant(_fighter('보조 일원'));
    flow = game.showMainMenu();
    submenu = await openStatusSubmenu();
    expect(submenu.choices.sublist(4), ['일행에서 제외 시킴']);
    submenu.confirm(4);
    final candidates = await nextMenu();
    expect(candidates.choices.skip(1), ['동료', '보조 일원']);
    candidates.confirm(1);
    final confirmation = await nextMenu();
    expect(confirmation.choices.first, contains('착용 장비를 가지고'));
    confirmation.confirm(2);
    await flow.timeout(const Duration(seconds: 2));
    expect(host.isWaitingForKey, isFalse);
    expect(game.eventLogs, isNotEmpty);
    expect(world.member(1), isNull);
    expect(world.assistant, isNotNull);
    expect(world.backpack, isEmpty);

    flow = game.showMainMenu();
    submenu = await openStatusSubmenu();
    expect(submenu.choices, hasLength(4));
    submenu.cancel();
    await flow;
  });

  test('게임 선택 상황에서 단축키 설명을 콘솔에 표시한다', () async {
    final flow = game.showMainMenu();
    final mainMenu = await nextMenu();
    mainMenu.confirm(mainMenu.choices.indexOf('게임 선택 상황'));
    final options = await nextMenu();
    expect(options.choices, [
      '게임 선택 상황',
      '난이도 조절',
      '이전의 게임을 재개',
      '현재의 게임을 저장',
      '단축키 설명',
      '게임을 마침',
      '자동 전투 중단 설정',
    ]);
    options.confirm(4);
    await flow.timeout(const Duration(seconds: 2));
    final displayed = host.consoleLog.events;
    expect(displayed, contains('P / F1 - 일행의 상황'));
    expect(displayed, contains('Q / F4 - 건강 상태 전환'));
    expect(displayed, contains('G - 게임 선택 상황'));
    expect(host.isWaitingForKey, isFalse);
    expect(game.currentInputMode, HDInputMode.map);

    final shortcutFlow = game.openGameOptionMenu();
    final shortcutOptions = await nextMenu();
    shortcutOptions.confirm(4);
    await shortcutFlow.timeout(const Duration(seconds: 2));
    expect(host.consoleLog.events, contains('G - 게임 선택 상황'));
    expect(host.isWaitingForKey, isFalse);
    expect(game.currentInputMode, HDInputMode.map);
  });

  test('게임 선택 상황에서 자동 전투 HP 중단 기준을 변경하거나 취소한다', () async {
    final flow = game.openGameOptionMenu();
    final options = await nextMenu();
    options.confirm(options.choices.indexOf('자동 전투 중단 설정'));
    final threshold = await nextMenu();
    expect(threshold.choices, [
      '자동 전투를 중단할 생명력 기준',
      'HP 기준 사용 안 함',
      '25% 이하',
      '50% 이하 (기본)',
      '75% 이하',
    ]);
    threshold.confirm(2);
    await flow.timeout(const Duration(seconds: 2));
    expect(session.party.world.options.autoStopHpPercent, 25);
    final cancelFlow = game.openGameOptionMenu();
    (await nextMenu()).confirm(6);
    (await nextMenu()).cancel();
    await cancelFlow.timeout(const Duration(seconds: 2));
    expect(session.party.world.options.autoStopHpPercent, 25);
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
