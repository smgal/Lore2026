import 'dart:math';

import '../domain/map/map_model.dart';
import '../domain/map/tile_properties.dart';

typedef ReplayStop = ({Point<int> cell, int facing});
typedef ReplayStep = ({Point<int> from, Point<int> to, int facing, int ms});

/// Zero-based map cells. Facing uses the player sheet order: down, up, right, left.
class TitleReplayScene {
  const TitleReplayScene(this.mapName, this.stops);
  final String mapName;
  final List<ReplayStop> stops;

  static const scenes = [
    TitleReplayScene('E1_CastleLore', [
      (cell: Point(50, 38), facing: 1),
      (cell: Point(48, 34), facing: 3),
      (cell: Point(50, 28), facing: 1),
      (cell: Point(52, 32), facing: 2),
    ]),
    TitleReplayScene('E1_Lore', [
      (cell: Point(19, 11), facing: 1),
      (cell: Point(22, 14), facing: 2),
      (cell: Point(25, 18), facing: 0),
      (cell: Point(19, 19), facing: 0),
      (cell: Point(16, 14), facing: 3),
    ]),
  ];

  static const _directions = [
    Point(0, 1),
    Point(0, -1),
    Point(1, 0),
    Point(-1, 0),
  ];

  List<ReplayStep> plan(MapModel map) {
    bool walkable(Point<int> p) =>
        HDTileProperties.getUnitAction(map.getUnit(p.x, p.y)) ==
        HDTileAction.move;
    int distance(Point<int> a, Point<int> b) =>
        (a.x - b.x).abs() + (a.y - b.y).abs();

    var start = stops.first.cell;
    if (!walkable(start)) {
      final target = start;
      var best = 1 << 30;
      for (var y = 0; y < map.height; y++) {
        for (var x = 0; x < map.width; x++) {
          final p = Point(x, y);
          final d = distance(p, target);
          if (d < best && walkable(p)) {
            start = p;
            best = d;
          }
        }
      }
      if (!walkable(start)) return [];
    }

    var current = start;
    final steps = <ReplayStep>[];
    for (final stop in [
      ...stops.skip(1),
      (cell: start, facing: stops.first.facing),
    ]) {
      // Follow a shortest walkable path. If a map edit blocks a stop,
      // use the closest reachable cell instead.
      final queue = [current];
      final previous = {current: current};
      var closest = current;
      for (var i = 0; i < queue.length; i++) {
        final p = queue[i];
        if (distance(p, stop.cell) < distance(closest, stop.cell)) closest = p;
        if (p == stop.cell) break;
        for (final delta in _directions) {
          final next = p + delta;
          if (!previous.containsKey(next) && walkable(next)) {
            previous[next] = p;
            queue.add(next);
          }
        }
      }
      final reversePath = <Point<int>>[];
      for (var p = closest; p != current; p = previous[p]!) {
        reversePath.add(p);
      }
      for (final p in reversePath.reversed) {
        steps.add((
          from: current,
          to: p,
          facing: _directions.indexOf(p - current),
          ms: 370,
        ));
        current = p;
      }
      steps.add((from: current, to: current, facing: stop.facing, ms: 1500));
    }
    return steps;
  }
}
