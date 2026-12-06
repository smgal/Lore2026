import 'dart:async';
import 'dart:typed_data';

import '../map/map_model.dart';
import '../map/tile_properties.dart';
import 'game_window.dart';

/// 지도 한 장 — 주시자의 눈 · 수정 구슬이 보여 주는 것 (제13장 13.4).
///
/// 칸마다 종류 하나를 색으로 칠한다. 일행의 자리는 깜빡인다. 아무 키나
/// 누르면 닫힌다.
class HDMapOverviewWindow extends HDWindow {
  HDMapOverviewWindow({
    required this.columns,
    required this.rows,
    required this.cells,
    required this.partyX,
    required this.partyY,
    this.title = '',
  }) {
    // 화면(800×480) 가운데에, 맵 비율을 지키며 최대한 크게.
    const maxW = 560, maxH = 400;
    final scale = (maxW / columns < maxH / rows) ? maxW / columns : maxH / rows;
    w = (columns * scale).round() + 20;
    h = (rows * scale).round() + 44;
    x = (800 - w) ~/ 2;
    y = (480 - h) ~/ 2;
    isVisible = true;
  }

  final int columns;
  final int rows;

  /// 칸마다 [HDOverviewCell] 의 번호. 행 우선.
  final Uint8List cells;
  final int partyX;
  final int partyY;
  final String title;

  final Completer<void> _closed = Completer<void>();

  Future<void> waitForClose() => _closed.future;

  void close() {
    if (!_closed.isCompleted) _closed.complete();
    isVisible = false;
    notifyListeners();
  }
}

/// 전체 지도에서 구별하는 지형과 표식.
abstract final class HDOverviewCell {
  static const int path = 0;
  static const int wall = 1;
  static const int entrance = 2;
  static const int sign = 3;
  static const int water = 4;
  static const int swamp = 5;
  static const int lava = 6;
  static const int person = 7;
  static const int deepWater = 8;
  static const int veryDeepWater = 9;
  static const int mountain = 10;

  static Uint8List fromMap(MapModel map) {
    final cells = Uint8List(map.width * map.height);
    for (var i = 0; i < cells.length; i++) {
      final unit = map.data[i];
      final object = unit.ixObj1 != 0 ? unit.ixObj1 : unit.ixObj0;
      cells[i] = switch (HDTileProperties.getUnitAction(unit)) {
        HDTileAction.none when object >= 106 && object <= 111 => mountain,
        // Lore_A5 첫 쪽의 수심 타일. 원작 맵에서는 먼바다가 통행 불가다.
        HDTileAction.none || HDTileAction.water
            when object == 0 && unit.ixTile == 57 => deepWater,
        HDTileAction.none || HDTileAction.water
            when object == 0 && unit.ixTile == 58 => veryDeepWater,
        HDTileAction.none || HDTileAction.cliff => wall,
        HDTileAction.enter => entrance,
        HDTileAction.sign => sign,
        HDTileAction.water => water,
        HDTileAction.swamp => swamp,
        HDTileAction.lava => lava,
        HDTileAction.talk => person,
        HDTileAction.move || HDTileAction.event => path,
      };
    }

    // 일반 물과 먼바다가 바로 맞닿은 원작 지도에는 중간 수심 타일이 없다.
    // 그 경계의 바다 한 칸을 깊은 물 색으로 칠한다.
    final width = map.width;
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != veryDeepWater) continue;
      final x = i % width;
      if ((x > 0 && cells[i - 1] == water) ||
          (x + 1 < width && cells[i + 1] == water) ||
          (i >= width && cells[i - width] == water) ||
          (i + width < cells.length && cells[i + width] == water)) {
        cells[i] = deepWater;
      }
    }
    return cells;
  }
}
