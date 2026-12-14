import 'dart:math';

import 'package:lore_world/lore_world.dart';

import 'map_model.dart';
import 'tile_properties.dart';

/// 지도 전용 고정 팔레트. 지형·표식 23색에 일행의 노란색을 더한다.
enum HDOverviewCell {
  path(0xff222327),
  earth(0xff403327),
  grass(0xff273c30),
  paving(0xff363943),
  wood(0xff44312b),
  carpet(0xff462b39),
  shore(0xff30434a),
  caveFloor(0xff302933),
  fortressFloor(0xff292f39),
  wall(0xff9a8c78),
  masonry(0xff878a99),
  caveWall(0xff81737e),
  mountain(0xff8d8173),
  tree(0xff608565),
  furniture(0xffa48262),
  water(0xff63bedd),
  deepWater(0xff337daf),
  veryDeepWater(0xff1b426e),
  swamp(0xff315951),
  lava(0xff874536),
  entrance(0xffabd68c),
  sign(0xffe1bd86),
  person(0xffcb95aa),
  outside(0xff0b101d);

  const HDOverviewCell(this.argb);
  final int argb;
  static const partyColor = 0xffffd66b;
  static const _nearbyWidth = 41;
  static const _nearbyHeight = 31;

  static Rectangle<int> centeredArea(int x, int y) => Rectangle(
    x - _nearbyWidth ~/ 2,
    y - _nearbyHeight ~/ 2,
    _nearbyWidth,
    _nearbyHeight,
  );

  static Rectangle<int> continentArea(MapModel map, int x, int y) {
    final width = min(_nearbyWidth, map.width);
    final height = min(_nearbyHeight, map.height);
    return Rectangle(
      (x - width ~/ 2).clamp(0, map.width - width),
      (y - height ~/ 2).clamp(0, map.height - height),
      width,
      height,
    );
  }

  static List<HDOverviewCell> fromMap(
    MapModel map, {
    required MapKind kind,
    Rectangle<int>? area,
  }) {
    final bounds = area ?? Rectangle(0, 0, map.width, map.height);
    return [
      for (var y = bounds.top; y < bounds.bottom; y++)
        for (var x = bounds.left; x < bounds.right; x++) _cell(map, x, y, kind),
    ];
  }

  static HDOverviewCell _cell(MapModel map, int x, int y, MapKind kind) {
    final unit = map.getUnit(x, y);
    if (unit == null) return outside;
    final action = HDTileProperties.getUnitAction(unit);
    final object = unit.ixObj1 != 0 ? unit.ixObj1 : unit.ixObj0;
    final tile = unit.ixTile;
    if ((action == HDTileAction.none || action == HDTileAction.water) &&
        object == 0) {
      if (tile == 57) return deepWater;
      if (tile == 58) {
        // 잘린 지도 밖 이웃도 검사해 같은 해역의 색을 일정하게 유지한다.
        bool ordinaryWater(int nx, int ny) {
          final u = map.getUnit(nx, ny);
          return u != null &&
              u.ixTile != 57 &&
              u.ixTile != 58 &&
              HDTileProperties.getUnitAction(u) == HDTileAction.water;
        }

        return ordinaryWater(x - 1, y) ||
                ordinaryWater(x + 1, y) ||
                ordinaryWater(x, y - 1) ||
                ordinaryWater(x, y + 1)
            ? deepWater
            : veryDeepWater;
      }
    }
    return switch (action) {
      HDTileAction.enter => entrance,
      HDTileAction.sign => sign,
      HDTileAction.talk => person,
      HDTileAction.water => water,
      HDTileAction.swamp => swamp,
      HDTileAction.lava => lava,
      // 절벽 띠도 실제 이동 규칙에서는 걸을 수 있다.
      HDTileAction.move ||
      HDTileAction.event ||
      HDTileAction.cliff => _floor(tile, kind),
      HDTileAction.none when object >= 106 && object <= 111 => mountain,
      HDTileAction.none when object == 10 => tree,
      HDTileAction.none when object != 0 => furniture,
      HDTileAction.none => switch (kind) {
        MapKind.field => wall,
        MapKind.cave => caveWall,
        MapKind.fortress => masonry,
        MapKind.town => wall,
      },
    };
  }

  // Lore_A5 실물 시트의 바닥 재질. 숨은 이벤트도 같은 그림의 통행 칸과 같다.
  static HDOverviewCell _floor(int tile, MapKind kind) => switch (tile) {
    >= 48 && <= 55 => shore,
    >= 1 && <= 4 || 18 || >= 24 && <= 26 || 129 || 133 || 140 => grass,
    0 ||
    19 ||
    27 ||
    28 ||
    132 ||
    136 => kind == MapKind.cave ? caveFloor : earth,
    10 || 11 => wood,
    12 || 20 => carpet,
    >= 39 && <= 47 || 137 || 138 => paving,
    >= 5 && <= 9 ||
    >= 13 && <= 17 ||
    >= 21 && <= 23 ||
    130 ||
    131 ||
    134 ||
    135 ||
    139 => switch (kind) {
      MapKind.cave => caveFloor,
      MapKind.fortress => fortressFloor,
      _ => paving,
    },
    _ => switch (kind) {
      MapKind.cave => caveFloor,
      MapKind.fortress => fortressFloor,
      MapKind.field => earth,
      MapKind.town => path,
    },
  };
}
