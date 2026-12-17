import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/field_magic.dart';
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
import 'package:lore_world/lore_world.dart';

import '../../flow/fake_hosts.dart';

class _InspectUi extends ScriptedUi {
  _InspectUi() : super((_) => 1);
  late Future<void> Function() inspect;
  @override
  Future<void> waitForAnyKey() => inspect();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final host = _InspectUi();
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
    session.map = null;
    HDHosts().reset();
  });

  Future<Uint8List> paint({ui.Offset? playerCenter}) async {
    final recorder = ui.PictureRecorder();
    final left = session.party.x - 4, top = session.party.y - 4;
    final canvas = ui.Canvas(recorder)..translate(-left * 32.0, -top * 32.0);
    renderer.renderRegion(
      canvas,
      tiles,
      left,
      top,
      left + 8,
      top + 8,
      playerCenter: playerCenter,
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
      final opening = near.opening;
      near.opening = null;
      final solid = await paint();
      near.opening = opening;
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
    session.mapRuntime.seeThrough = true;
    final nsArt = await window(19, 51, 19, 52);
    final ewArt = await window(22, 50, 23, 50);
    map.getUnit(18, 51)!.opening = null;
    map.getUnit(22, 49)!.opening = null;
    final nsWall = await window(19, 51, 19, 52);
    final ewWall = await window(22, 50, 23, 50);
    for (var i = 0; i < 32; i++) {
      final ratio = i >= 6 && i < 26 ? .4 : 1.0;
      for (var c = 0; c < 3; c++) {
        final across = (16 * 32 + i) * 4 + c;
        final down = (i * 32 + 16) * 4 + c;
        expect(nsArt[across], closeTo(nsWall[across] * ratio, 1));
        expect(ewArt[down], closeTo(ewWall[down] * ratio, 1));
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

  test('이동 중 픽셀 · 타일 · 끄기 전환은 바로 반영하고 투시 사건은 별도로 유지한다', () async {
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
    session.mapRuntime.seeThrough = true;
    final reveal = await paint(playerCenter: moving);
    expect(black(cell(reveal, 3, 3)), isTrue);
    HDConfig.pixelLoSEnabled = true;
    expect(await paint(playerCenter: moving), equals(reveal));
    session.mapRuntime.seeThrough = false;
    expect(await paint(playerCenter: moving), equals(pixels));
    expect(await paint(playerCenter: const ui.Offset(144, 144)), equals(start));
  });

  test('투시 중에는 벽 너머와 사건을 표시하고 종료하면 원래 가림을 복원한다', () async {
    map.getUnit(7, 3)!.ixObj0 = 7;
    map.getUnit(7, 4)!.ixObj1 = 132;
    HDTileProperties.setUnitAction(map.getUnit(3, 3)!, HDTileAction.event);
    final before = await paint();
    final data = map.toJson();
    host.inspect = () async {
      expect(session.mapRuntime.seeThrough, isTrue);
      expect(map.toJson(), equals(data));
      final through = await paint();
      expect(black(cell(through, 7, 4)), isFalse);
      expect(black(cell(through, 3, 3)), isTrue);
      // 중앙의 불투명한 상자 픽셀은 반 밝기여야 하며 바탕색이 비치지 않는다.
      final i = ((3 * 32 + 16) * 288 + 7 * 32 + 16) * 4;
      expect(through[i], greaterThan(30));
      for (var c = 0; c < 3; c++) {
        expect(before[i + c], closeTo(through[i + c] * .5, 3));
      }
    };
    await HDFieldMagic().perform(const MapActionNeeded(MapAction.revealHidden));
    expect(session.mapRuntime.seeThrough, isFalse);
    expect(await paint(), equals(before));
    host.inspect = () async => throw StateError('입력 중단');
    await expectLater(
      HDFieldMagic().perform(const MapActionNeeded(MapAction.revealHidden)),
      throwsStateError,
    );
    expect(session.mapRuntime.seeThrough, isFalse);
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
