import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/domain/lighting/wall_sight.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/domain/map/tile_move_plan.dart';
import 'package:lore2026_app/hd_config.dart';

void main() {
  late HDWallSight sight;
  late MapModel map;

  setUp(() {
    sight = HDWallSight(radius: 5, tileSize: 32);
    map = MapModel()..init(11, 11);
  });

  test('한 칸 틈과 이동 · 같은 시야가 지형과 물체의 밝기를 결정한다', () {
    for (var y = 0; y < map.height; y++) {
      if (y != 4) map.setTile(7, y, 201);
    }
    expect(sight.update(map, 5, 5), isTrue);
    expect(sight.brightness(7, 5), 1);
    expect(sight.brightness(8, 5), 0);
    expect(sight.brightness(8, 4), closeTo(.50, .01));
    expect(sight.brightness(8, 4.5), lessThan(sight.brightness(8, 4)));
    var shaded = 0;
    sight.forEachShadow((left, y, right) {
      if (y >= 4 * 32 && y < 5 * 32) {
        shaded += right.clamp(256, 288) - left.clamp(256, 288);
      }
    });
    expect(sight.brightness(8, 4), 1 - shaded / 1024);
    expect(sight.update(map, 5, 4), isTrue);
    expect(sight.brightness(8, 4), 1);
    expect(sight.brightness(8, 5), closeTo(.10, .01));
    expect(sight.brightness(8, 4.5), greaterThan(.45));
    map.setTile(7, 4, 232);
    expect(sight.update(map, 5, 4), isTrue);
    expect(sight.brightness(7, 4), 1);
    for (var y = 0; y <= 9; y++) {
      expect(sight.brightness(8, y.toDouble()), 0);
    }
  });

  test('한 걸음에서 타일 시야는 한 번, 픽셀 시야는 이동한 프레임마다 갱신한다', () {
    map.setTile(6, 6, 84);
    for (final (hz, frames) in [(60.0, 8), (120.0, 16)]) {
      final plan = TileMovePlan.resolve(
        tileSizePx: HDConfig.tileSizePx,
        refreshRateHz: hz,
        minMs: HDConfig.tileMoveMinMs,
        maxMs: HDConfig.tileMoveMaxMs,
        targetMs: HDConfig.tileMoveTargetMs,
      );
      final grid = HDWallSight(radius: 5, tileSize: 32);
      grid.update(map, 5, 5);
      sight.update(map, 5, 5);
      var gridUpdates = 0, pixelUpdates = 0;
      for (var step = 1; step <= plan.framesPerTile; step++) {
        final x = 176 + step * plan.pixelsPerFrame;
        if (grid.update(map, step == plan.framesPerTile ? 6 : 5, 5)) {
          gridUpdates++;
        }
        if (sight.updateAtPixel(map, x, 176)) pixelUpdates++;
        expect(sight.updateAtPixel(map, x, 176), isFalse);
      }
      expect(gridUpdates, 1);
      expect(pixelUpdates, frames);
      expect(sight.update(map, 6, 5), isFalse);
      expect(sight.brightness(6, 7), grid.brightness(6, 7));
    }
  });

  test('네 방향 이동 중 틈 너머의 밝기는 한 픽셀씩 변하고 경계에서도 대칭이다', () {
    const center = 5 * 32 + 16;
    List<double>? reference;
    for (final (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      map = MapModel()..init(11, 11);
      for (var i = 0; i < 11; i++) {
        if (i != 5) map.setTile(dx == 0 ? 6 : i, dx == 0 ? i : 6, 84);
      }
      final values = <double>[];
      for (var p = 0; p <= 32; p++) {
        sight.updateAtPixel(map, center + p * dx, center + p * dy);
        values.add(dx == 0 ? sight.brightness(7, 5) : sight.brightness(5, 7));
      }
      if (reference != null) expect(values, equals(reference));
      reference = values;
      expect(values[16], 1);
      expect(values[20], closeTo(.63, .01));
      expect(values[24], closeTo(.25, .01));
      expect(values[28], closeTo(.04, .01));
      expect(values.last, 0);
      expect(values[21], lessThan(values[20]));
    }
  });

  test('네 방향에서 맞닿은 벽의 모서리는 막히고 한쪽이 열리면 보인다', () {
    for (final dx in [-1, 1]) {
      for (final dy in [-1, 1]) {
        map = MapModel()..init(11, 11);
        map.setTile(5 + dx, 5, 105);
        map.setTile(5, 5 + dy, 105);
        sight.update(map, 5, 5);
        final x = 5.0 + dx, y = 5.0 + dy;
        expect(sight.brightness(x, y), 0);
        expect(sight.brightness(5, y), 1);
        // 같은 자리가 바닥이면 가리고, 두 벽을 잇는 벽이면 보여 준다.
        map.setTile(5 + dx, 5 + dy, 105);
        sight.update(map, 5, 5);
        expect(sight.brightness(x, y), 1);
        expect(sight.brightness(x + dx, y + dy), 0);
        map.setTile(5 + dx, 5 + dy, 24);
        map.setTile(5 + dx, 5, 24);
        sight.update(map, 5, 5);
        expect(sight.brightness(x, y), closeTo(.5, .02));
      }
    }
  });

  test('통행과 시야는 독립 · 위장한 벽과 그림 교체, 제자리 갱신', () {
    final unit = map.getUnit(6, 5)!;
    sight.update(map, 5, 5);
    for (final tile in [56, 58, 61, 63, 132, 330]) {
      unit
        ..ixTile = tile
        ..ixObj0 = 11
        ..ixObj1 = 132;
      expect(HDTileProperties.isUnitPassable(unit), isFalse);
      expect(sight.update(map, 5, 5), isFalse);
      expect(sight.brightness(7, 5), 1);
    }
    unit.ixTile = 84;
    HDTileProperties.setUnitAction(unit, HDTileAction.event);
    expect(HDTileProperties.isUnitPassable(unit), isTrue);
    expect(sight.update(map, 5, 5), isTrue);
    expect(sight.brightness(7, 5), 0);
    map.tileOverrides[84] = 8;
    expect(sight.update(map, 5, 5), isTrue);
    expect(sight.brightness(7, 5), 1);
    expect(sight.update(map, 5, 5), isFalse);
  });
}
