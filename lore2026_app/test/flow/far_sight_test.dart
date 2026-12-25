import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/map/far_sight_observation.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/map_runtime.dart';
import 'package:lore2026_app/domain/window/selection_window_data.dart';
import 'package:lore2026_app/hd_game_main.dart';
import 'package:lore2026_app/presentation/host/flutter_ui_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final game = HDGameMain();
  final session = HDGameSession();
  final host = HDFlutterUiHost();
  final windows = HDWindowManager();
  late Member hero;

  Future<void> settle() => Future<void>.delayed(Duration.zero);
  HDSelectionWindow menu() => windows.windows.single as HDSelectionWindow;

  Future<void> choose(int choice) async {
    menu().confirm(choice);
    await settle();
  }

  Future<void> openPowers() async {
    expect(game.processKey(LogicalKeyboardKey.keyE), isTrue);
    await settle();
    await choose(1);
  }

  Future<void> cast() async {
    await openPowers();
    await choose(menu().choices.indexOf('천리안  (HP-25) · 반경 6칸'));
    expect(game.currentInputMode, HDInputMode.farSight);
  }

  setUp(() {
    hero = Member(
      name: '주인공',
      family: Family.fighter,
      classId: ClassId.fighter,
      level: 5,
      abilities: List.filled(8, 10),
    );
    hero.hp = hero.maxHp;
    hero.fieldEspSkill = 60;
    session.party.world = LoreWorld.newGame(Episode.ep3, hero);
    session.party
      ..setPosition(5, 6)
      ..xPrev = 4
      ..yPrev = 6
      ..faced = 2
      ..isMoving = false;
    session.mapRuntime.clear();
    session.setNewMap(MapModel()..init(20, 20));
  });

  tearDown(() async {
    session.closeFarSight();
    await settle();
    windows.clear();
    host.resetForTest();
    session.timer = null;
    session.clearCurrentMap();
  });

  test('관찰 중 일행과 모든 걸음 효과는 멈추고 Esc로 한 번에 복귀한다', () async {
    final world = session.party.world;
    world.buffs
      ..extrasensorySteps = 7
      ..clairvoyanceSteps = 2
      ..mindReadSteps = 3;
    session.timer = HDTimer(3, world.calendar.totalSeconds + 1);
    session.mapRuntime.encounterEnabled = true;
    session.mapRuntime.encounterTable.add(1);
    final hp = hero.hp;
    await cast();
    expect(hero.hp, hp - 25);
    expect(game.isScriptRunning, isTrue);
    expect(host.isWaitingForKey, isFalse);
    final snapshot = session.party.toJson();
    final options = session.gameOption.toJson();
    final timer = session.timer!.toJson();
    final mapVersion = session.mapVersion;
    final observation = session.farSight!;
    for (var i = 0; i < 20; i++) {
      expect(game.processKey(LogicalKeyboardKey.arrowRight), isTrue);
      expect(game.processKey(LogicalKeyboardKey.arrowUp), isTrue);
    }
    // 9×9 화면의 반경은 4칸이다. 반경 6의 천리안은 2칸까지 이동한다.
    // 위쪽은 화면에 맵의 첫 타일이 보이는 위치에서 멈춘다.
    expect((observation.x, observation.y), (7, 4));
    for (var i = 0; i < 20; i++) {
      expect(game.processKey(LogicalKeyboardKey.arrowLeft), isTrue);
      expect(game.processKey(LogicalKeyboardKey.arrowDown), isTrue);
    }
    expect((observation.x, observation.y), (4, 8));
    expect(game.processKey(LogicalKeyboardKey.keyG), isTrue);
    expect(windows.windows, isEmpty);
    expect(session.party.toJson(), equals(snapshot));
    expect(session.gameOption.toJson(), equals(options));
    expect(session.timer!.toJson(), timer);
    expect(session.mapVersion, mapVersion);
    expect(game.processKey(LogicalKeyboardKey.escape), isTrue);
    await settle();
    expect(session.farSight, isNull);
    expect(game.currentInputMode, HDInputMode.map);
    expect(game.isScriptRunning, isFalse);
    expect(host.isWaitingForKey, isFalse);
    expect(session.party.toJson(), equals(snapshot));
  });

  test('관찰 반경 7칸과 화면 반경 5칸이면 중심은 양쪽으로 2칸만 이동한다', () {
    final observation = HDFarSightObservation(
      originX: 12,
      originY: 12,
      radius: 7,
      mapWidth: 30,
      mapHeight: 30,
      viewRadiusX: 5,
      viewRadiusY: 5,
    );
    expect((observation.x, observation.y), (12, 12));
    expect(observation.move(2, -2), isTrue);
    expect(observation.move(1, -1), isFalse);
    expect((observation.x, observation.y), (14, 10));
    expect(observation.move(-10, 10), isTrue);
    expect((observation.x, observation.y), (10, 14));
  });

  test('맵 모서리와 좁은 맵에서 화면에 관찰 가능한 타일을 최대한 채운다', () async {
    session.party.setPosition(0, 0);
    final observing = session.observeFarSight(6);
    final observation = session.farSight!;
    expect((observation.x, observation.y), (2, 2));
    expect(observation.move(1, 1), isFalse);
    expect(observation.move(-1, -1), isFalse);
    expect((observation.x + 4, observation.y + 4), (6, 6));
    session.closeFarSight();
    await observing;

    session.setNewMap(MapModel()..init(5, 7));
    final smallMap = session.observeFarSight(6);
    expect((session.farSight!.x, session.farSight!.y), (2, 2));
    expect(session.farSight!.move(1, 1), isFalse);
    session.closeFarSight();
    await smallMap;
  });

  test('확인과 맵 전환도 관찰을 끝내며 지역 제한과 취소는 비용을 내지 않는다', () async {
    final hp = hero.hp;
    session.mapRuntime.handicaps.add(HDHandicap.clairvoyance);
    await openPowers();
    expect(menu().choices.any((name) => name.startsWith('천리안')), isFalse);
    game.processKey(LogicalKeyboardKey.escape);
    await settle();
    expect(hero.hp, hp);
    session.mapRuntime.handicaps.clear();
    await openPowers();
    game.processKey(LogicalKeyboardKey.escape);
    await settle();
    expect(hero.hp, hp);
    await cast();
    game.processKey(LogicalKeyboardKey.enter);
    await settle();
    expect(session.farSight, isNull);
    expect(game.isScriptRunning, isFalse);
    await cast();
    session.setNewMap(MapModel()..init(20, 20));
    await settle();
    expect(session.farSight, isNull);
    expect(game.currentInputMode, HDInputMode.map);
    expect(game.isScriptRunning, isFalse);
  });
}
