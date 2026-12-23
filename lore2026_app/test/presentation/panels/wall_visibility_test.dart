import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/domain/lighting/wall_sight.dart';
import 'package:lore2026_app/domain/map/actor.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/domain/map/tile_table.dart';
import 'package:lore2026_app/hd_config.dart';
import 'package:lore2026_app/presentation/panels/map_tile_sprites.dart';
import 'package:lore2026_app/presentation/panels/world_map_renderer.dart';

import '../../flow/fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final host = ScriptedUi((_) => 1);
  late MapTileSprites tiles;
  late MapModel map;
  late HDWorldMap renderer;

  setUpAll(() async {
    tiles = await MapTileSprites.load();
    session.tileTable = TileTable.fromJson(
      jsonDecode(File('assets/maps/tiletable.json').readAsStringSync()),
    );
  });
  setUp(() {
    HDHosts().bind(
      ui: host,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    map = MapModel()..init(9, 9);
    for (final unit in map.data) {
      unit.ixTile = 132;
    }
    for (var y = 0; y < 9; y++) {
      if (y != 3) map.setTile(6, y, 201);
    }
    session.setNewMap(map);
    session.party.setPosition(4, 4);
    renderer = HDWorldMap(map);
  });
  tearDown(() {
    session.actors.clear();
    session.mapRuntime.clear();
    session.party.world.buffs.clearSightPowers();
    session.map = null;
    HDHosts().reset();
  });

  Future<Uint8List> paint({ui.Offset? playerCenter, double seconds = 0}) async {
    final recorder = ui.PictureRecorder();
    final observation = session.farSight;
    final left = (observation?.x ?? session.party.x) - 4;
    final top = (observation?.y ?? session.party.y) - 4;
    final canvas = ui.Canvas(recorder)..translate(-left * 32.0, -top * 32.0);
    renderer.renderRegion(
      canvas,
      tiles,
      left,
      top,
      left + 8,
      top + 8,
      playerCenter: playerCenter,
      elapsedSeconds: seconds,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(288, 288);
    final data = await image.toByteData();
    image.dispose();
    picture.dispose();
    return data!.buffer.asUint8List();
  }

  List<int> cell(Uint8List pixels, int x, int y) => [
    for (var row = 0; row < 32; row++)
      ...pixels.sublist(
        ((y * 32 + row) * 288 + x * 32) * 4,
        ((y * 32 + row) * 288 + x * 32 + 32) * 4,
      ),
  ];
  bool black(List<int> tile) {
    for (var i = 0; i < tile.length; i += 4) {
      if (tile[i] != 0 ||
          tile[i + 1] != 0 ||
          tile[i + 2] != 0 ||
          tile[i + 3] != 255) {
        return false;
      }
    }
    return true;
  }

  test('마을 장애물은 시선을 통과시키고 요새 모서리는 뒤쪽을 가린다', () {
    final sight = HDWallSight(radius: 4, tileSize: 32);
    for (final ground in [82, 83]) {
      map.setTile(6, 4, ground);
      final unit = map.getUnit(6, 4)!;
      expect(HDTileProperties.getUnitAction(unit), HDTileAction.none);
      expect(HDTileProperties.isUnitPassable(unit), isFalse);
      sight.update(map, 4, 4);
      expect(sight.brightness(7, 4), 1);
    }
    for (final ground in [81, 84, 202, 203, 204, 205]) {
      map.setTile(6, 4, ground);
      sight.update(map, 4, 4);
      expect(sight.brightness(6, 4), 1, reason: 'A5 #$ground');
      expect(sight.brightness(7, 4), 0, reason: 'A5 #$ground');
    }
  });

  test('로어성 (18, 50) · 왼쪽 두 모서리는 벽으로 잇고 그 너머는 가린다', () async {
    final castle = await session.mapLoader.loadMap('assets/maps/Map006.json');
    session.setNewMap(castle);
    session.party.setPosition(17, 49);
    renderer = HDWorldMap(castle);
    final pixels = await paint();
    for (final row in [1, 6]) {
      expect(black(cell(pixels, 2, row)), isFalse);
      expect(black(cell(pixels, 1, row)), isTrue);
    }
    expect(black(cell(pixels, 2, 7)), isTrue);
    expect(black(cell(pixels, 2, 4)), isFalse);
  });

  test('로어성 · 창살, 카운터, 창은 뒤쪽 인물을 드러내고 벽과 구별된다', () async {
    await session.loadMapFromFile('E1_CastleLore');
    map = session.map!;
    renderer = HDWorldMap(map);
    for (final (x, y, dx, dy) in [
      (57, 15, 3, 0),
      (10, 27, 3, 0),
      (21, 27, -3, 0),
      (13, 29, 0, -2),
      (18, 29, 0, -2),
      (19, 51, 0, 2),
      (22, 50, 2, 0),
    ]) {
      session.party.setPosition(x - 1, y - 1);
      final pixels = await paint();
      final near = map.getUnit(x - 1 + dx.sign, y - 1 + dy.sign)!;
      final opening = near.ixTile;
      near.ixTile = 84;
      final solid = await paint();
      near.ixTile = opening;
      expect(black(cell(solid, 4 + dx, 4 + dy)), isTrue);
      expect(black(cell(pixels, 4 + dx, 4 + dy)), isFalse);
      final col = 4 + dx.sign, row = 4 + dy.sign;
      expect(cell(pixels, col, row), isNot(equals(cell(solid, col, row))));
    }
  });

  test('창문은 주변 바닥과 무관하게 현재 벽의 가운데 20픽셀만 어둡게 한다', () async {
    await session.loadMapFromFile('E1_CastleLore');
    map = session.map!;
    renderer = HDWorldMap(map);
    Future<List<int>> window(int x, int y, int wx, int wy) async {
      session.party.setPosition(x - 1, y - 1);
      return cell(await paint(), 4 + wx - x, 4 + wy - y);
    }

    final ns = await window(19, 51, 19, 52);
    final ew = await window(22, 50, 23, 50);
    // 인접 벽 그림자가 번지는 가장자리는 제외한다.
    List<int> inset(List<int> tile) => [
      for (var y = 5; y < 27; y++)
        ...tile.sublist((32 * y + 5) * 4, (32 * y + 27) * 4),
    ];
    expect(inset(await window(19, 54, 19, 52)), equals(inset(ns)));
    expect(inset(await window(25, 50, 23, 50)), equals(inset(ew)));
    map.setTile(18, 50, 0);
    map.setTile(18, 52, 132);
    expect(await window(19, 51, 19, 52), equals(ns));

    // 창을 닫으면 주변 그림자도 변하므로 원본과 밝기를 비교할 때만 가림을 끈다.
    session.party.world.buffs.clairvoyanceSteps = 1;
    final nsArt = await window(19, 51, 19, 52);
    final ewArt = await window(22, 50, 23, 50);
    map.setTile(18, 51, 84);
    map.setTile(22, 49, 84);
    final nsWall = await window(19, 51, 19, 52);
    final ewWall = await window(22, 50, 23, 50);
    // 아틀라스에 미리 그린 창문은 색상 채널별로 차이가 있어 밝기를 비교한다.
    int rgb(List<int> pixels, int offset) =>
        pixels[offset] + pixels[offset + 1] + pixels[offset + 2];
    for (var i = 0; i < 32; i++) {
      final middle = i >= 6 && i < 26;
      for (final (art, wall, pixel) in [
        (nsArt, nsWall, 16 * 32 + i),
        (ewArt, ewWall, i * 32 + 16),
      ]) {
        final original = rgb(wall, pixel * 4);
        expect(
          rgb(art, pixel * 4),
          middle
              ? inInclusiveRange(original * .3, original * .5)
              : equals(original),
        );
      }
    }
  });

  test('D안 · 바닥은 부분 노출, 두 물체 층과 분리된 배우는 같은 밝기', () async {
    final unit = map.getUnit(7, 3)!;
    final floor = await paint();
    expect(black(cell(floor, 7, 4)), isTrue);
    expect(black(cell(floor, 7, 3)), isFalse);
    unit.ixObj0 = 7;
    map.getUnit(7, 4)!.ixObj1 = 132;
    final lower = await paint();
    expect(black(cell(lower, 7, 4)), isTrue);
    expect(cell(lower, 7, 3), isNot(equals(cell(floor, 7, 3))));
    unit
      ..ixObj0 = 0
      ..ixObj1 = 7;
    expect(await paint(), equals(lower));
    unit.ixObj1 = 0;
    session.actors['chest'] = HDActor(
      id: 'chest',
      a5: 0,
      sprite: 7,
      x: 7,
      y: 3,
    );
    expect(await paint(), equals(lower));
    session.actors.clear();
    unit.ixTile = 330;
    final baked = await paint();
    session.actors['baked'] = HDActor(
      id: 'baked',
      a5: 330,
      sprite: 0,
      x: 7,
      y: 3,
    );
    unit.ixTile = 132;
    expect(await paint(), equals(baked));
    session.actors.clear();
    map.setTile(6, 3, 232);
    expect(black(cell(await paint(), 7, 3)), isTrue);
  });

  test('이동 중 픽셀 · 타일 · 끄기 전환은 바로 반영하고 투시만으로 사건은 드러나지 않는다', () async {
    expect(HDConfig.pixelLoSEnabled, isTrue);
    expect(HDConfig.gridLoSEnabled, isTrue);
    addTearDown(() {
      HDConfig.pixelLoSEnabled = true;
      HDConfig.gridLoSEnabled = true;
    });
    HDTileProperties.setUnitAction(map.getUnit(3, 3)!, HDTileAction.event);
    map.getUnit(7, 3)!.ixObj0 = 7;
    const moving = ui.Offset(144, 124); // 출발 칸 중심에서 위로 20px
    final start = await paint();
    final pixels = await paint(playerCenter: moving);
    expect(cell(pixels, 7, 3), isNot(equals(cell(start, 7, 3))));
    expect((session.party.x, session.party.y), (4, 4));

    HDConfig.pixelLoSEnabled = false;
    expect(await paint(playerCenter: moving), equals(start));
    HDConfig.gridLoSEnabled = false;
    final off = await paint(playerCenter: moving);
    expect(black(cell(off, 8, 6)), isFalse);
    expect(black(cell(off, 3, 3)), isFalse);
    session.party.world.buffs.clairvoyanceSteps = 1;
    final reveal = await paint(playerCenter: moving);
    expect(reveal, equals(off));
    HDConfig.pixelLoSEnabled = true;
    expect(await paint(playerCenter: moving), equals(reveal));
    session.party.world.buffs.clairvoyanceSteps = 0;
    expect(await paint(playerCenter: moving), equals(pixels));
    expect(await paint(playerCenter: const ui.Offset(144, 144)), equals(start));
  });

  test('초감각과 투시의 네 조합, 위장 통로, 두 가지 만료 순서와 원본 보존', () async {
    map.getUnit(7, 3)!.ixObj0 = 7;
    map.getUnit(7, 4)!.ixObj1 = 132;
    for (final (x, y) in [(3, 3), (8, 6)]) {
      HDTileProperties.setUnitAction(map.getUnit(x, y)!, HDTileAction.event);
    }
    HDTileProperties.setUnitAction(map.getUnit(6, 5)!, HDTileAction.move);
    final before = await paint();
    final data = map.toJson();
    final b = session.party.world.buffs;
    b.clairvoyanceSteps = 1;
    final through = await paint();
    expect(black(cell(through, 7, 4)), isFalse);
    expect(cell(through, 3, 3), equals(cell(before, 3, 3)));
    expect(cell(through, 8, 6), equals(cell(through, 3, 3)));
    final i = ((3 * 32 + 16) * 288 + 7 * 32 + 16) * 4;
    expect(through[i], greaterThan(30));
    for (var c = 0; c < 3; c++) {
      expect(before[i + c], closeTo(through[i + c] * .5, 3));
    }
    b.extrasensorySteps = 2;
    final both = await paint();
    expect(cell(both, 8, 6), isNot(equals(cell(through, 8, 6))));
    expect(cell(both, 3, 3), isNot(equals(cell(through, 3, 3))));
    expect(black(cell(both, 3, 3)), isFalse);
    session.mapRuntime.darkZone = true;
    expect(await paint(), equals(through));
    session.mapRuntime.darkZone = false;
    b.finishWalkingStep();
    final sense = await paint();
    expect(black(cell(sense, 8, 6)), isTrue);
    expect(cell(sense, 3, 3), equals(cell(both, 3, 3)));
    expect(cell(sense, 6, 5), isNot(equals(cell(before, 6, 5))));
    b.clairvoyanceSteps = 2;
    b.finishWalkingStep();
    expect(await paint(), equals(through));
    b.finishWalkingStep();
    expect(await paint(), equals(before));
    expect(map.toJson(), equals(data));
  });

  test('아지랑이는 감지된 칸 내부에서만 움직이고 동작 줄이기에서는 고정된다', () async {
    for (final x in [3, 4, 8]) {
      HDTileProperties.setUnitAction(map.getUnit(x, 6)!, HDTileAction.event);
    }
    final original = await paint();
    session.party.world.buffs.extrasensorySteps = 3;
    final start = await paint();
    final next = await paint(seconds: .35);
    for (var y = 0; y < 9; y++) {
      for (var x = 0; x < 9; x++) {
        if (y == 6 && (x == 3 || x == 4)) {
          expect(cell(next, x, y), isNot(equals(cell(start, x, y))));
        } else {
          expect(cell(next, x, y), equals(cell(original, x, y)));
        }
      }
    }
    expect(cell(next, 3, 6), isNot(equals(cell(next, 4, 6))));
    renderer.reduceMotion = true;
    final still = await paint();
    expect(still, isNot(equals(original)));
    expect(await paint(seconds: 1.25), equals(still));
  });

  test('천리안은 반경 안의 벽 뒤와 인물만 보여 주고 초감각 표시를 따로 적용한다', () async {
    HDTileProperties.setUnitAction(map.getUnit(7, 4)!, HDTileAction.event);
    HDTileProperties.setUnitAction(map.getUnit(8, 4)!, HDTileAction.event);
    map.getUnit(8, 4)!.ixObj0 = 7;
    final before = await paint();
    expect(black(cell(before, 7, 4)), isTrue);
    final observing = session.observeFarSight(3);
    addTearDown(session.closeFarSight);
    final remote = await paint();
    expect(black(cell(remote, 7, 4)), isFalse);
    expect(cell(remote, 8, 4), everyElement(0));
    session.party.world.buffs.extrasensorySteps = 2;
    final sensed = await paint(seconds: .35);
    expect(cell(sensed, 7, 4), isNot(equals(cell(remote, 7, 4))));
    expect(cell(sensed, 8, 4), everyElement(0));
    session.party.world.buffs.extrasensorySteps = 0;
    session.closeFarSight();
    await observing;
    expect(await paint(), equals(before));
  });

  test('천리안 이동 한계에서도 9×9 화면 전체에 관찰 가능한 타일을 그린다', () async {
    map = MapModel()..init(25, 25);
    for (final unit in map.data) {
      unit.ixTile = 132;
    }
    session.setNewMap(map);
    session.party.setPosition(12, 12);
    renderer = HDWorldMap(map);
    final observing = session.observeFarSight(7);
    addTearDown(session.closeFarSight);
    for (final (dx, dy) in [(20, 20), (-20, -20)]) {
      session.moveFarSight(dx, dy);
      final remote = await paint();
      for (var i = 3; i < remote.length; i += 4) {
        expect(remote[i], 255);
      }
    }
    session.closeFarSight();
    await observing;
  });

  test('하데스 테라의 위장 바위도 일렁이고 일반 바위는 그대로다', () async {
    map = await session.mapLoader.loadMap('assets/maps/Map050.json');
    session.setNewMap(map);
    session.party.setPosition(38, 27);
    renderer = HDWorldMap(map);
    expect(map.getUnit(38, 27)!.ixObj0, 109);
    expect(
      HDTileProperties.getUnitAction(map.getUnit(38, 27)),
      HDTileAction.event,
    );
    session.party.world.buffs.extrasensorySteps = 20;
    final first = await paint();
    final second = await paint(seconds: .45);
    expect(cell(first, 4, 4), isNot(equals(cell(second, 4, 4))));
    expect(cell(first, 3, 4), equals(cell(second, 3, 4)));
    expect(map.getUnit(38, 27)!.ixObj0, 109);
  });

  test('코볼트성 3-26 입구, 안쪽 통로와 메너스 금광에서 실제 벽을 확인한다', () async {
    final sight = HDWallSight(radius: 5, tileSize: 32);
    final keep = await session.mapLoader.loadMap('assets/maps/Map061.json');
    sight.update(keep, 5, 29);
    expect(sight.brightness(5, 29), 1);
    sight.update(keep, 65, 28);
    expect(sight.brightness(67, 28), 1);
    expect(sight.brightness(68, 28), 0);
    session.tileTable.entry('E3_Kobold', 43).applyTo(keep.getUnit(67, 28)!);
    expect(sight.update(keep, 65, 28), isTrue);
    expect(sight.brightness(68, 28), 1);
    final mine = await session.mapLoader.loadMap('assets/maps/Map054.json');
    sight.update(mine, 25, 42);
    expect(sight.brightness(22, 40), 1);
    expect(sight.brightness(22, 39), 0);
  });
}
