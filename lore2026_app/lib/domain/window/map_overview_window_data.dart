import 'dart:async';
import 'dart:math' as math;

import 'package:lore_world/lore_world.dart';

import '../map/map_model.dart';
import '../map/overview_terrain.dart';
import '../map/visited_places.dart';
import 'game_window.dart';

/// 주시자의 눈과 수정 구슬의 지도. 대륙의 위치는 원본 맵 좌표로 보관한다.
class HDMapOverviewWindow extends HDWindow {
  HDMapOverviewWindow._({
    required this.area,
    required this.cells,
    required this.partyX,
    required this.partyY,
    required this.title,
    this.places,
  }) {
    final scale = math.min(560 / columns, 400 / rows);
    w = (columns * scale).round() + 20 + (places == null ? 0 : legendWidth);
    h = (rows * scale).round() + 44;
    x = (800 - w) ~/ 2;
    y = (480 - h) ~/ 2;
    isVisible = true;
  }

  factory HDMapOverviewWindow.continent(
    MapModel map,
    int x,
    int y,
    String title,
    List<VisitedPlace> places,
  ) {
    final width = math.min(41, map.width), height = math.min(31, map.height);
    final area = math.Rectangle(
      (x - width ~/ 2).clamp(0, map.width - width),
      (y - height ~/ 2).clamp(0, map.height - height),
      width,
      height,
    );
    return HDMapOverviewWindow._(
      area: area,
      cells: HDOverviewCell.fromMap(map, kind: MapKind.field, area: area),
      partyX: x,
      partyY: y,
      title: title,
      places: places,
    );
  }

  factory HDMapOverviewWindow.local(
    MapModel map,
    int x,
    int y,
    String title,
    MapKind kind,
  ) => HDMapOverviewWindow._(
    area: math.Rectangle(0, 0, map.width, map.height),
    cells: HDOverviewCell.fromMap(map, kind: kind),
    partyX: x,
    partyY: y,
    title: title,
  );

  static const legendWidth = 170;
  final math.Rectangle<int> area;
  int get columns => area.width;
  int get rows => area.height;
  final List<HDOverviewCell> cells;
  final int partyX;
  final int partyY;
  final String title;
  final List<VisitedPlace>? places;
  int selected = 0;

  void select(int index) {
    if (index < 0 || index >= (places?.length ?? 0) || index == selected) {
      return;
    }
    selected = index;
    notifyListeners();
  }

  String directionTo(VisitedPlace place) {
    final dx = place.x - partyX, dy = place.y - partyY;
    if (dx == 0 && dy == 0) return '현재 위치';
    const compass = ['동', '남동', '남', '남서', '서', '북서', '북', '북동'];
    final sector = (math.atan2(dy, dx) * 4 / math.pi).round() % 8;
    return '${compass[sector]}쪽';
  }

  final Completer<void> _closed = Completer<void>();
  Future<void> waitForClose() => _closed.future;

  void close() {
    if (!_closed.isCompleted) _closed.complete();
    isVisible = false;
    notifyListeners();
  }
}
