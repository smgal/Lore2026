import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/map/map_bundle.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';
import 'package:lore2026_app/presentation/panels/input_panel.dart';
import 'package:lore2026_app/presentation/panels/map_header_bar.dart';
import 'package:lore2026_app/presentation/panels/moon_phase_icon.dart';
import 'package:lore2026_app/presentation/panels/status_panel.dart';
import 'package:lore_world/lore_world.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final host = HDFlutterUiHost();
  final session = HDGameSession();

  setUp(() {
    host.resetForTest();
    HDWindowManager().clear();
    session.clearCurrentMap();
    session.setScreenMode(HDScreenMode.title);
    session.mapInfo = const LoreMapInfo(
      id: 1,
      name: 'E3_Ground1',
      episode: 3,
      key: 'Ground1',
      title: '로어 대륙',
      type: HDTileProperties.TYPE_GROUND,
      defaultTile: 41,
    );
    session.gameOption.mapName = '로어 대륙';
    session.gameOption.mapType = HDTileProperties.TYPE_GROUND;
    session.gameOption.flags = {
      'ORC_SCRIPT': true,
      'ORC_SPEECH': true,
      'KOBOLD_SCRIPT': true,
    };
    game.party.x = 81;
    game.party.y = 47;
    game.party.isMoving = false;
    game.party.world = LoreWorld(
      episode: Episode.ep3,
      seats: [
        Member(
          name: '슴갈',
          family: Family.fighter,
          classId: 2,
          level: 5,
          abilities: const [12, 10, 10, 12, 10, 12, 12, 10],
          hp: 180,
        ),
        Member(
          name: '카노푸스',
          family: Family.mage,
          classId: 1,
          level: 5,
          abilities: const [10, 15, 14, 10, 12, 10, 10, 10],
          hp: 150,
          mp: 90,
          poison: 1,
        ),
        null,
        null,
        null,
        null,
      ],
      gold: 1240,
      food: 42,
      arrows: 18,
      torch: 1,
      calendar: LoreCalendar(
        year: 673,
        month: 11,
        day: 15,
        hour: 21,
        minute: 44,
        second: 50,
      ),
      buffs: FieldBuffs(swampWalk: 5),
    );
  });

  tearDown(() {
    host.resetForTest();
    HDWindowManager().clear();
    session.clearCurrentMap();
    session.setScreenMode(HDScreenMode.title);
    game.party.isMoving = false;
  });

  testWidgets('맵 상단 32px 바에 날짜·달 아이콘·시각만 16px로 그려진다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDMapHeaderBar())),
      ),
    );
    await tester.pump();

    expect(
      HDConfig.mapHeaderHeight + HDConfig.mapAreaHeight,
      HDConfig.consoleHeight,
    );
    final dateText = tester.widget<Text>(find.text('673년 11월 15일'));
    final clockText = tester.widget<Text>(find.text('21:44:50'));
    expect(dateText.style?.fontSize, 16.0);
    expect(clockText.style?.fontSize, 16.0);
    expect(find.byType(MoonPhaseIcon), findsOneWidget);
    // 지도 이름과 좌표는 좌하단 일행 정보로 이동했다.
    expect(find.text('로어 대륙'), findsNothing);
    expect(find.text('(82, 48)'), findsNothing);
  });

  testWidgets('좌하단 일행 정보 최상단에 지도 이름과 실시간 좌표가 16px로 표시·갱신된다', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    await tester.pump();

    expect(HDConfig.inputPanelWidth, 288.0);
    expect(game.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(tester.widget<Text>(find.text('로어 대륙')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('(82, 48)')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('황금 1240')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('횃불')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('오크')).style?.fontSize, 16.0);
    expect(find.text('종족 언어'), findsOneWidget);
    for (final race in ['오크', '트롤', '코볼트', '드라콘']) {
      expect(find.text(race), findsOneWidget);
    }

    // 이동하면 좌하단 좌표가 즉시 실시간 갱신된다.
    game.party.move(1, -1);
    await tester.pumpAndSettle();
    expect(find.text('(83, 47)'), findsOneWidget);
  });

  testWidgets('제1·2부 일행 정보 뷰는 지도·좌표·자원 아래 마법 효과 5종을 16px로 보여준다', (
    tester,
  ) async {
    game.party.world = LoreWorld(
      episode: Episode.ep1,
      gold: 500,
      food: 20,
      arrows: 10,
      torch: 1,
      buffs: FieldBuffs(waterWalk: 1),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    await tester.pump();

    expect(find.text('로어 대륙'), findsOneWidget);
    expect(find.text('(82, 48)'), findsOneWidget);
    expect(tester.widget<Text>(find.text('황금 500')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('마법의 횃불')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('물 위를 걸음')).style?.fontSize, 16.0);
    expect(find.text('종족 언어'), findsNothing);
  });

  testWidgets('필드 이벤트나 Notice가 발생하면 좌하단 전체가 16px 진행 기록으로 전환된다', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    await tester.pump();

    await tester.runAsync(() async {
      await host.addLog('@C일행은 독이 있는 늪에 들어갔다!!!@@', isDialogue: false);
      await host.addLog('@B[ 황금 + 35 ]@@', isDialogue: true);
    });
    await tester.pumpAndSettle();

    expect(game.infoPaneMode, HDInfoPaneMode.eventLog);
    expect(find.text('진행 기록'), findsOneWidget);
    expect(find.text('종족 언어'), findsNothing);

    final logWidget = tester.widget<RichText>(
      find.text('일행은 독이 있는 늪에 들어갔다!!!', findRichText: true),
    );
    logWidget.text.visitChildren((span) {
      if (span is TextSpan && (span.text?.isNotEmpty ?? false)) {
        expect(span.style?.fontSize, 16.0);
      }
      return true;
    });
    expect(find.text('[ 황금 + 35 ]'), findsOneWidget);

    host.showInfoPane(HDInfoPaneMode.partyStatus);
    await tester.pumpAndSettle();
    expect(find.text('종족 언어'), findsOneWidget);
  });

  testWidgets('우하단(512x160) 확장 상태표의 모든 본문 폰트가 16px이다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDStatusPanel())),
      ),
    );
    await tester.pump();

    final m0 = game.party.world.member(0)!;
    final m1 = game.party.world.member(1)!;
    expect(HDConfig.statusPanelWidth, 512.0);
    expect(HDConfig.statusFontSize, 16.0);

    expect(tester.widget<Text>(find.text('슴갈')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('카노푸스')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('좋음')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('중독')).style?.fontSize, 16.0);

    final hpWidget = tester.widget<RichText>(
      find.text('${m0.hp}/${m0.maxHp}', findRichText: true),
    );
    hpWidget.text.visitChildren((span) {
      if (span is TextSpan && (span.text?.isNotEmpty ?? false)) {
        expect(span.style?.fontSize, 16.0);
      }
      return true;
    });

    final mpWidget = tester.widget<RichText>(
      find.text('${m1.mp}/${m1.maxMp}', findRichText: true),
    );
    mpWidget.text.visitChildren((span) {
      if (span is TextSpan && (span.text?.isNotEmpty ?? false)) {
        expect(span.style?.fontSize, 16.0);
      }
      return true;
    });
  });

  test('달 위상 이름과 밤하늘 달빛 활성화(isMoonlightActive) 판정이 일치한다', () {
    expect(moonPhaseLabel(1), '그믐달');
    expect(moonPhaseLabel(4), '초승달');
    expect(moonPhaseLabel(8), '상현달');
    expect(moonPhaseLabel(15), '보름달');
    expect(moonPhaseLabel(23), '하현달');
    expect(moonPhaseLabel(28), '그믐달');

    final w = game.party.world;
    w.calendar
      ..day = 15
      ..hour = 22;
    expect(
      isMoonlightActive(world: w, mapType: HDTileProperties.TYPE_GROUND),
      isTrue,
    );

    w.calendar.hour = 12;
    expect(
      isMoonlightActive(world: w, mapType: HDTileProperties.TYPE_GROUND),
      isFalse,
    );

    w.calendar.hour = 22;
    expect(
      isMoonlightActive(world: w, mapType: HDTileProperties.TYPE_DEN),
      isFalse,
    );
    expect(
      isMoonlightActive(
        world: w,
        mapType: HDTileProperties.TYPE_GROUND,
        darkZone: true,
      ),
      isFalse,
    );
    w.calendar.day = 1;
    expect(
      isMoonlightActive(world: w, mapType: HDTileProperties.TYPE_GROUND),
      isFalse,
    );
  });

  test('타이틀 화면에서는 필드 단축키(M/P/I/R)를 소비하지 않는다', () {
    expect(game.screenMode, HDScreenMode.title);
    final dispatcher = HDInputDispatcher();
    expect(dispatcher.process(LogicalKeyboardKey.keyM), isFalse);
    expect(dispatcher.process(LogicalKeyboardKey.keyP), isFalse);
    expect(dispatcher.process(LogicalKeyboardKey.keyI), isFalse);
    expect(dispatcher.process(LogicalKeyboardKey.keyR), isFalse);
  });
}
