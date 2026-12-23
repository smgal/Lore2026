import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/field_magic.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/application/world_text.dart';
import 'package:lore2026_app/domain/map/map_bundle.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';
import 'package:lore2026_app/presentation/input/input_dispatcher.dart';
import 'package:lore2026_app/presentation/panels/console_panel.dart';
import 'package:lore2026_app/presentation/panels/input_panel.dart';
import 'package:lore2026_app/presentation/panels/map_overview_body.dart';
import 'package:lore2026_app/presentation/panels/map_header_bar.dart';
import 'package:lore2026_app/presentation/panels/moon_phase_icon.dart';
import 'package:lore2026_app/presentation/panels/party_status_icons.dart';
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

  void expectGauge(
    WidgetTester tester,
    String name,
    int filled, {
    required bool active,
  }) {
    final slot = find.byKey(Key('buff_$name'));
    final icon = find.descendant(
      of: slot,
      matching: find.byType(PartyStatusIcon),
    );
    expect(tester.widget<PartyStatusIcon>(icon).active, active);
    final bars = find.descendant(of: slot, matching: find.byType(ColoredBox));
    expect(bars, findsNWidgets(5));
    final iconRect = tester.getRect(icon);
    for (var i = 0; i < 5; i++) {
      final rect = tester.getRect(bars.at(i));
      expect(rect.left, greaterThan(iconRect.right));
      if (i > 0) {
        expect(rect.top, greaterThan(tester.getRect(bars.at(i - 1)).bottom));
      }
      final color = tester.widget<ColoredBox>(bars.at(i)).color;
      expect(color != const Color(0xFF34435C), i >= 5 - filled);
    }
    expect(
      find.descendant(of: slot, matching: find.byType(Text)),
      findsNothing,
    );
  }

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

  testWidgets('좌하단 일행 정보는 지도·좌표 바로 아래 마법 효과 아이콘 7종과 자원 아이콘, 제3부 종족 언어를 표시한다', (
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

    // 자원(황금·식량·화살)은 텍스트 라벨 대신 도트 아이콘 + 수치(16px)로 표시된다.
    expect(find.byKey(const Key('res_gold')), findsOneWidget);
    expect(find.byKey(const Key('res_food')), findsOneWidget);
    expect(find.byKey(const Key('res_arrows')), findsOneWidget);
    expect(tester.widget<Text>(find.text('1240')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('42')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('18')).style?.fontSize, 16.0);
    expect(find.text('황금 1240'), findsNothing);

    // 마법 효과 7종은 지역·좌표 바로 아래(자원보다 위)에 아이콘 슬롯으로 배치된다.
    final locationY = tester.getTopLeft(find.text('로어 대륙')).dy;
    final buffY = tester.getTopLeft(find.byKey(const Key('buff_torch'))).dy;
    final resourceY = tester.getTopLeft(find.byKey(const Key('res_gold'))).dy;
    expect(buffY, greaterThan(locationY));
    expect(resourceY, greaterThan(buffY));

    for (final key in const [
      Key('buff_torch'),
      Key('buff_levitation'),
      Key('buff_water'),
      Key('buff_swamp'),
      Key('buff_mind_read'),
      Key('buff_extrasensory'),
      Key('buff_clairvoyance'),
    ]) {
      expect(find.byKey(key), findsOneWidget);
    }

    // 횃불(세기 1)과 늪 위를 걸음(5)은 켜짐 상태, 나머지는 꺼짐 상태.
    final torchIcon = tester.widget<PartyStatusIcon>(
      find.descendant(
        of: find.byKey(const Key('buff_torch')),
        matching: find.byType(PartyStatusIcon),
      ),
    );
    final levIcon = tester.widget<PartyStatusIcon>(
      find.descendant(
        of: find.byKey(const Key('buff_levitation')),
        matching: find.byType(PartyStatusIcon),
      ),
    );
    expect(torchIcon.active, isTrue);
    expect(levIcon.active, isFalse);
    expectGauge(tester, 'torch', 1, active: true);
    expectGauge(tester, 'swamp', 1, active: true);
    expectGauge(tester, 'mind_read', 0, active: false);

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

  testWidgets('제1·2부 일행 정보 뷰는 마법 효과 아이콘과 게이지와 자원을 표시하고 아래 공간은 비워 둔다', (
    tester,
  ) async {
    game.party.world = LoreWorld(
      episode: Episode.ep1,
      gold: 100260,
      food: 148,
      arrows: 0,
      torch: 4,
      buffs: FieldBuffs(waterWalk: FieldBuffs.full, mindReadSteps: 3),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    await tester.pump();

    expect(find.text('로어 대륙'), findsOneWidget);
    expect(find.text('(82, 48)'), findsOneWidget);
    expect(tester.widget<Text>(find.text('100260')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('148')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('0')).style?.fontSize, 16.0);
    expectGauge(tester, 'torch', 4, active: true);
    expectGauge(tester, 'mind_read', 3, active: true);
    expectGauge(tester, 'swamp', 0, active: false);
    final waterIcon = tester.widget<PartyStatusIcon>(
      find.descendant(
        of: find.byKey(const Key('buff_water')),
        matching: find.byType(PartyStatusIcon),
      ),
    );
    expect(waterIcon.active, isTrue);
    expect(find.text('마법 효과'), findsNothing);
    expect(find.text('종족 언어'), findsNothing);
  });

  testWidgets('필드 이벤트나 Notice가 발생하면 좌하단 전체가 16px 진행 기록으로 전환된다', (tester) async {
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

  testWidgets('독심은 한 걸음, 횃불은 세기 1마다 한 칸씩 채운다', (tester) async {
    final buffs = game.party.world.buffs;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    for (var level = 5; level >= 0; level--) {
      buffs.mindReadSteps = level;
      game.party.world.setTorch(level);
      game.party.notifyListeners();
      await tester.pumpAndSettle();
      expectGauge(tester, 'mind_read', level, active: level > 0);
      expectGauge(tester, 'torch', level, active: level > 0);
      if (level > 0) {
        expect(find.byTooltip('독심 (남은 걸음 $level/5)'), findsOneWidget);
      }
    }
  });

  testWidgets('늪 위를 걸음·초감각·투시는 1~4걸음에도 아이콘이 켜지고 5걸음부터 게이지가 찬다', (tester) async {
    final world = game.party.world;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    final coords = tester.getRect(find.text('(82, 48)'));
    for (final (steps, filled) in [
      (0, 0),
      (1, 0),
      (4, 0),
      (5, 1),
      (14, 1),
      (15, 2),
      (24, 2),
      (25, 3),
      (34, 3),
      (35, 4),
      (44, 4),
      (45, 5),
      (77, 5),
      (100, 5),
      (255, 5),
    ]) {
      world.buffs
        ..swampWalk = steps
        ..extrasensorySteps = steps
        ..clairvoyanceSteps = steps;
      game.party.notifyListeners();
      await tester.pumpAndSettle();
      expectGauge(tester, 'extrasensory', filled, active: steps > 0);
      expectGauge(tester, 'clairvoyance', filled, active: steps > 0);
      expectGauge(tester, 'swamp', filled, active: steps > 0);
      final tooltip = steps > 0 ? '늪 위를 걸음 (남은 걸음 $steps)' : '늪 위를 걸음 (꺼짐)';
      expect(find.byTooltip(tooltip), findsOneWidget);
      expect(tester.getRect(find.text('(82, 48)')), coords);
    }
  });

  testWidgets('기록과 주시자의 눈에도 켜진 시야 능력의 게이지가 표시된다', (tester) async {
    session.setNewMap(MapModel()..init(20, 20));
    game.party.setPosition(8, 8);
    game.party.world.buffs
      ..extrasensorySteps = 77
      ..clairvoyanceSteps = 15;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    await tester.runAsync(() => host.addLog('탐험 기록', isDialogue: false));
    await tester.pumpAndSettle();
    expect(game.infoPaneMode, HDInfoPaneMode.eventLog);
    expectGauge(tester, 'extrasensory', 5, active: true);
    expectGauge(tester, 'clairvoyance', 2, active: true);
    expect(find.text('초감각 77걸음'), findsNothing);
    await HDFieldMagic().perform(
      const MapActionNeeded(MapAction.beholderEye, seat: 1, steps: 5),
    );
    await tester.pump();
    expect(game.infoPaneMode, HDInfoPaneMode.beholderEye);
    expectGauge(tester, 'extrasensory', 5, active: true);
    expectGauge(tester, 'clairvoyance', 2, active: true);
  });

  testWidgets('투시와 초감각의 남은 걸음은 방향 전환을 제외하고 사건 칸도 차감한다', (tester) async {
    session.gameOption.mapType = HDTileProperties.TYPE_TOWN;
    final map = MapModel()..init(20, 20);
    session.setNewMap(map);
    game.party.setPosition(8, 8);
    HDTileProperties.setUnitAction(map.getUnit(9, 8)!, HDTileAction.event);
    final b = game.party.world.buffs
      ..extrasensorySteps = 1
      ..clairvoyanceSteps = 2;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    game.party.setFace(1, 0);
    await tester.pump();
    expectGauge(tester, 'extrasensory', 0, active: true);
    expectGauge(tester, 'clairvoyance', 0, active: true);
    expect((b.extrasensorySteps, b.clairvoyanceSteps), (1, 2));
    game.party.move(1, 0);
    await tester.runAsync(game.completeWalkingStep);
    await tester.pump();
    expect((b.extrasensorySteps, b.clairvoyanceSteps), (0, 1));
    expectGauge(tester, 'clairvoyance', 0, active: true);
    game.party.move(1, 0);
    await tester.runAsync(game.completeWalkingStep);
    await tester.pump();
    expect(b.hasSightPower, isFalse);
    expectGauge(tester, 'clairvoyance', 0, active: false);
  });

  testWidgets('주시자의 눈은 걸음에 따라 갱신되고 만료·맵 전환·기록 열기에 종료된다', (tester) async {
    // 로어성처럼 town으로 분류된 작은 맵도 일행을 따라가야 한다.
    session.gameOption.mapType = HDTileProperties.TYPE_TOWN;
    session.setNewMap(MapModel()..init(20, 20));
    game.party.setPosition(8, 8);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    const eye = MapActionNeeded(MapAction.beholderEye, seat: 1, steps: 5);
    await HDFieldMagic().perform(eye);
    await tester.pump();
    expect(find.text('남은 5걸음'), findsOneWidget);
    expect(HDWindowManager().windows, isEmpty);

    game.party.setFace(1, 0);
    await tester.pump();
    expect(game.beholderEyeSteps, 5);
    await tester.runAsync(() => host.addLog('탐험 기록', isDialogue: false));
    await tester.pump();
    expect(game.beholderEyeSteps, 5);
    expect(game.progressLogs, contains('탐험 기록'));

    for (var i = 1; i <= 5; i++) {
      game.party.move(1, 0);
      await tester.runAsync(game.completeWalkingStep);
      await tester.pump();
      expect(game.beholderEyeSteps, 5 - i);
      if (i < 5) {
        final map = tester.widget<HDBeholderEyeMap>(
          find.byType(HDBeholderEyeMap),
        );
        expect(map.partyX, 8 + i);
        expect(map.visibleArea.left, 8 + i - 20);
        expect(map.visibleArea.width, 41);
        expect(map.visibleArea.height, 31);
      }
    }
    expect(game.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(find.byType(HDBeholderEyeMap), findsNothing);

    await HDFieldMagic().perform(eye);
    await tester.pump();
    await tester.tap(find.text('기록'));
    await tester.pumpAndSettle();
    expect(game.infoPaneMode, HDInfoPaneMode.eventLog);
    expect(game.beholderEyeSteps, 0);
    expect(find.text('탐험 기록'), findsOneWidget);

    await HDFieldMagic().perform(eye);
    session.setNewMap(MapModel()..init(20, 20));
    await tester.pump();
    expect(game.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(game.beholderEyeSteps, 0);
  });

  testWidgets('우하단(512x160) 상태표는 방어·HP/MP 그래프·2글자 상태를 16px로 표시한다', (
    tester,
  ) async {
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
          armour: 'armour.plate',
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
        Member(
          name: '머린',
          family: Family.mage,
          classId: 1,
          level: 5,
          abilities: const [10, 15, 14, 10, 12, 10, 10, 10],
          hp: 0,
          mp: 40,
          unconscious: 2,
        ),
        Member(
          name: '타이탄',
          family: Family.fighter,
          classId: 2,
          level: 5,
          abilities: const [14, 10, 10, 14, 10, 12, 12, 10],
          hp: 0,
          dead: 1,
        ),
        null,
        null,
      ],
    );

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

    expect(find.text('계급'), findsNothing);
    expect(find.text('방어'), findsOneWidget);
    expect(find.text('레벨'), findsOneWidget);
    // 컬럼 순서: 이름 → 생명력 → 마력 → 방어 → 레벨 → 상태
    final nameX = tester.getTopLeft(find.text('이름')).dx;
    final hpX = tester.getTopLeft(find.text('생명력')).dx;
    final mpX = tester.getTopLeft(find.text('마력')).dx;
    final acX = tester.getTopLeft(find.text('방어')).dx;
    final lvX = tester.getTopLeft(find.text('레벨')).dx;
    final stX = tester.getTopLeft(find.text('상태')).dx;
    expect(nameX, lessThan(hpX));
    expect(hpX, lessThan(mpX));
    expect(mpX, lessThan(acX));
    expect(acX, lessThan(lvX));
    expect(lvX, lessThan(stX));

    expect(tester.widget<Text>(find.text('슴갈')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('카노푸스')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('${m0.ac}')).style?.fontSize, 16.0);
    expect(
      tester.widget<Text>(find.text('${m0.level}').first).style?.fontSize,
      16.0,
    );

    // 상태 4종 모두 2글자.
    expect(tester.widget<Text>(find.text('좋음')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('중독')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('기절')).style?.fontSize, 16.0);
    expect(tester.widget<Text>(find.text('죽음')).style?.fontSize, 16.0);

    // 생명력·마력은 숫자 없이 그래프로만 표시하고, 마력이 없는 전투사는 마력 그래프 생략.
    expect(find.byKey(const Key('hp_bar_0')), findsOneWidget);
    expect(find.byKey(const Key('hp_bar_1')), findsOneWidget);
    expect(find.byKey(const Key('mp_bar_0')), findsNothing);
    expect(find.byKey(const Key('mp_bar_1')), findsOneWidget);
    expect(find.text('${m0.hp}/${m0.maxHp}', findRichText: true), findsNothing);
    expect(find.text('${m1.mp}/${m1.maxMp}', findRichText: true), findsNothing);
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

  test('타이틀 화면에서는 필드 단축키(원작 10키 · F1~F4)를 소비하지 않는다', () {
    expect(game.screenMode, HDScreenMode.title);
    final dispatcher = HDInputDispatcher();
    for (final key in const [
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyV,
      LogicalKeyboardKey.keyI,
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyC,
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.keyW,
      LogicalKeyboardKey.keyR,
      LogicalKeyboardKey.keyU,
      LogicalKeyboardKey.keyG,
      LogicalKeyboardKey.f1,
      LogicalKeyboardKey.f2,
      LogicalKeyboardKey.f3,
      LogicalKeyboardKey.f4,
    ]) {
      expect(dispatcher.process(key), isFalse);
    }
  });

  testWidgets('우하단 캐릭터 행 클릭으로 개인 상황과 콘솔 능력치를 전환한다', (tester) async {
    game.party.world = LoreWorld(
      episode: Episode.ep3,
      seats: [
        Member(
          name: '슴갈',
          family: Family.fighter,
          classId: 2,
          level: 14,
          exp: 248300,
          abilities: const [19, 12, 13, 19, 15, 16, 18, 14],
          skills: const [90, 60, 75, 45, 85, 30],
          hp: 200,
          weapon: 'weapon.flame_sword',
          shield: 'shield.large_steel',
          armour: 'armour.chromatic',
        ),
        Member(
          name: '카노푸스',
          family: Family.mage,
          classId: 6,
          demigodOrigin: TraitOrigin.acquired,
          level: 12,
          exp: 124500,
          abilities: const [10, 19, 18, 11, 17, 13, 14, 12],
          skills: const [85, 70, 75, 60, 55, 45],
          hp: 150,
          mp: 90,
          weapon: 'weapon.dagger',
          armour: 'armour.leather',
        ),
        null,
        null,
        null,
        Member(
          name: '실피드',
          gender: Gender.neutral,
          family: Family.elemental,
          level: 9,
          abilities: const [11, 16, 14, 10, 16, 18, 15, 15],
          hp: 120,
          naturalWeapon: 'natural.storm',
        ),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                HDDialogPanel(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [HDDescriptionPanel(), HDStatusPanel()],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(game.infoPaneMode, HDInfoPaneMode.partyStatus);

    // 장비와 HP/MP/EXP는 좌하단, 능력치와 기술치는 콘솔에서 확인한다.
    await tester.tap(find.byKey(const Key('status_row_0')));
    await tester.pumpAndSettle();

    expect(game.infoPaneMode, HDInfoPaneMode.characterStatus);
    expect(game.infoPaneSeat, 0);
    expect(find.byKey(const Key('character_status_view')), findsOneWidget);
    final details = host.consoleLog.characterDetails!;
    expect(details.abilities['체력'], 19);
    expect(details.abilities['저항'], 15);
    final console = find.byKey(const Key('console_character_details'));
    Finder consoleText(String text) => find.descendant(
      of: console,
      matching: find.text(text),
    );
    expect(consoleText('체력'), findsOneWidget);
    expect(consoleText('베는 무기'), findsOneWidget);
    final characterPane = find.byKey(const Key('character_status_view'));
    for (final text in [details.name, details.role]) {
      final leftText = find.descendant(
        of: characterPane,
        matching: find.text(text),
      );
      expect(tester.widget<Text>(consoleText(text)).style?.color,
          tester.widget<Text>(leftText).style?.color);
    }
    expect(details.role, endsWith('(남)'));
    for (final title in ['능력치', '기술치']) {
      expect(tester.widget<Text>(consoleText(title)).style?.color,
          const Color(0xFF36C8C8));
    }
    expect(tester.getTopLeft(consoleText('능력치')).dy,
        tester.getTopLeft(consoleText('기술치')).dy);
    final left = tester.getTopLeft(consoleText('능력치')).dx;
    final right = tester.getTopLeft(consoleText('기술치')).dx;
    expect(left, tester.getTopLeft(console).dx);
    expect(right - left, closeTo(tester.getSize(console).width * 0.4, 0.1));
    expect(tester.getTopLeft(consoleText('체력')).dx, left);
    expect(tester.getTopLeft(consoleText('민첩')).dx, left);
    expect(tester.getTopLeft(consoleText('베는 무기')).dx, right);
    expect(tester.getTopLeft(consoleText('90')).dx -
        tester.getTopRight(consoleText('베는 무기')).dx, 16);
    expect(tester.getTopRight(consoleText('90')).dx,
        tester.getTopRight(consoleText('60')).dx);
    // 방어는 우하단 상태표 컬럼으로 이동했으므로 좌하단 개인 상황에는 없다.
    expect(
      find.descendant(
        of: find.byKey(const Key('character_status_view')),
        matching: find.text('방어'),
      ),
      findsNothing,
    );
    expect(details.skills['베는 무기'], 90);
    expect(details.skills['맨손'], 30);
    expect(tester.widget<Text>(find.text('화염검')).style?.fontSize, 16.0);
    expect(find.text('대형 강철 방패'), findsOneWidget);
    expect(find.text('크로매틱 갑옷'), findsOneWidget);
    expect(find.text('HP'), findsOneWidget);
    expect(find.text('MP'), findsNothing);
    expect(find.text('EXP'), findsOneWidget);

    // 2. 마법사(seat 1) 행 클릭 → 즉시 카노푸스로 전환(MP 포함).
    await tester.tap(find.byKey(const Key('status_row_1')));
    await tester.pumpAndSettle();

    expect(game.infoPaneSeat, 1);
    expect(host.consoleLog.characterDetails?.name, '카노푸스');
    expect(host.consoleLog.characterDetails?.role, '대마법사 · 반신반인(남)');
    expect(find.text('대마법사 · 반신반인(남)'), findsNWidgets(2));
    expect(host.consoleLog.characterDetails?.skills.length, 6);
    expect(host.consoleLog.characterDetails?.skills['공격 마법'], 85);
    expect(host.consoleLog.characterDetails?.skills['소환 마법'], 45);
    expect(find.text('가죽 갑옷'), findsOneWidget);
    expect(find.text('MP'), findsOneWidget);

    // 3. 보조 일원은 능력치와 타고난 무기 표시.
    await tester.tap(find.byKey(const Key('status_row_5')));
    await tester.pumpAndSettle();

    expect(game.infoPaneSeat, 5);
    expect(find.textContaining('보조'), findsNothing);
    expect(find.byKey(const Key('char_status_close')), findsNothing);
    expect(find.text('폭풍'), findsOneWidget);
    expect(host.consoleLog.characterDetails?.name, '실피드');
    expect(host.consoleLog.characterDetails?.skills, isEmpty);

    // 4. 같은 행 다시 클릭 → 일행의 상황으로 복귀.
    await tester.tap(find.byKey(const Key('status_row_5')));
    await tester.pumpAndSettle();

    expect(game.infoPaneMode, HDInfoPaneMode.partyStatus);
    expect(find.byKey(const Key('character_status_view')), findsNothing);
    expect(consoleText('실피드'), findsOneWidget);
  });

  testWidgets('좌하단 가진 물품 뷰는 소모품 10종과 크리스탈 9종을 16px 2열×5행으로 전환 표시한다', (
    tester,
  ) async {
    game.party.world = LoreWorld(
      episode: Episode.ep3,
      consumables: const {ItemKey.hpPotion: 7, ItemKey.warpOrb: 2},
      crystals: const {CrystalKey.flame: 3, CrystalKey.ball: 1},
    );
    host.showInfoPane(HDInfoPaneMode.inventory);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('inventory_view')), findsOneWidget);
    for (final tab in ['물품', '크리스탈']) {
      final label = find.text(tab);
      expect(tester.getSize(label).height, greaterThanOrEqualTo(13));
    }
    expect(tester.widget<Text>(find.text('체력 회복약')).style?.fontSize, 16.0);
    expect(find.text('이동 구슬'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    // 크리스탈 탭으로 전환.
    await tester.tap(find.byKey(const Key('inv_tab_crystals')));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text('화염')).style?.fontSize, 16.0);
    expect(find.text('크리스탈 볼'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('개인 메뉴에서 해제한 장비는 물품 탭에서 확인 후 버릴 수 있다', (tester) async {
    final world = game.party.world;
    final weapon = weaponTable.first.key;
    final wornShield = shieldTable.first.key;
    world.protagonist!
      ..weapon = weapon
      ..shield = wornShield;
    world.give(ItemKey.hpPotion);
    session.setNewMap(MapModel()..init(20, 20));

    HDSelectionWindow menu() =>
        HDWindowManager().windows.single as HDSelectionWindow;
    Future<void> pick(int choice) async {
      menu().confirm(choice);
      await tester.pump();
    }

    final flow = game.showMainMenu();
    await tester.pump();
    await pick(menu().choices.indexOf('개인의 상태와 장비'));
    await pick(menu().choices.indexOf('무기 장착 및 해제'));
    await pick(1); // 주인공
    await pick(1); // 무기
    await pick(1); // 해제한다
    expect(world.protagonist!.weapon, isNull);
    expect(world.countOf(weapon), 1);
    menu().cancel();
    await flow;

    game.openOrToggleInventory();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDDescriptionPanel())),
      ),
    );
    final discard = find.text('장비 버리기');
    await tester.tap(discard);
    await tester.pump();
    expect(menu().choices.skip(1), ['${itemName(weapon)}  x1']);
    await pick(1);
    await pick(1); // 아니오
    expect(world.countOf(weapon), 1);

    await tester.tap(discard);
    await tester.pump();
    await pick(1);
    await pick(2); // 예
    await tester.pumpAndSettle();
    expect(world.countOf(weapon), 0);
    expect(world.countOf(ItemKey.hpPotion), 1);
    expect(world.protagonist!.shield, wornShield);
    expect(discard, findsNothing);
  });

  testWidgets('우하단 상태 헤더 클릭으로 기본 상태표와 건강 상태표(중독·기절·죽음)를 토글한다', (tester) async {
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
          poison: 4,
          unconscious: 12,
          dead: 0,
        ),
        null,
        null,
        null,
        null,
        null,
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: HDStatusPanel())),
      ),
    );
    await tester.pump();

    expect(game.statusPaneMode, HDStatusPaneMode.overview);
    expect(find.text('방어'), findsOneWidget);
    expect(find.text('레벨'), findsOneWidget);
    expect(find.text('중독'), findsNothing);
    expect(tester.widget<Text>(find.text('상태')).style?.color,
        const Color(0xFFFF9E55));

    await tester.tap(find.byKey(const Key('status_header_toggle')));
    await tester.pumpAndSettle();

    expect(game.statusPaneMode, HDStatusPaneMode.health);
    expect(tester.widget<Text>(find.text('상태')).style?.color,
        const Color(0xFFFF9E55));
    expect(find.text('중독'), findsOneWidget);
    expect(find.text('죽음'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('방어'), findsNothing);

    await tester.tap(find.byKey(const Key('status_header_toggle')));
    await tester.pumpAndSettle();

    expect(game.statusPaneMode, HDStatusPaneMode.overview);
    expect(find.text('방어'), findsOneWidget);
  });
}
