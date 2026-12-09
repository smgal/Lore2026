import 'dart:math';

import '../domain/map/map_model.dart';
import '../domain/map/tile_properties.dart';

typedef ReplayStep = ({Point<int> from, Point<int> to, int facing, int ms});

class ReplayStop {
  const ReplayStop(this.cell, this.facing, {this.ms = 1500});
  final Point<int> cell;
  final int facing;
  final int ms;
}

class TitleReplayRotation {
  TitleReplayRotation(Iterable<TitleReplayScene> scenes, {Random? random})
    : _scenes = scenes.toList(),
      _random = random ?? Random();

  static const _historySize = 5;
  final List<TitleReplayScene> _scenes;
  final Random _random;
  final _recent = <TitleReplayScene>[];
  final _round = <TitleReplayScene>[];

  TitleReplayScene? pickNext() {
    if (_scenes.isEmpty) return null;
    if (_scenes.length > _historySize) {
      final eligible = _scenes
          .where((scene) => !_recent.contains(scene))
          .toList();
      return eligible[_random.nextInt(eligible.length)];
    }

    if (_round.isEmpty) {
      _round.addAll(_scenes);
      _round.shuffle(_random);
      // Avoid showing the same scene on both sides of a round boundary.
      if (_round.length > 1 &&
          _recent.isNotEmpty &&
          _round.last == _recent.last) {
        final index = _random.nextInt(_round.length - 1);
        final first = _round[index];
        _round[index] = _round.last;
        _round.last = first;
      }
    }
    return _round.last;
  }

  void recordPlayed(TitleReplayScene scene) {
    _round.remove(scene);
    _recent.add(scene);
    if (_recent.length > _historySize) _recent.removeAt(0);
  }

  void removeUnavailable(TitleReplayScene scene) {
    _scenes.remove(scene);
    _round.remove(scene);
  }
}

/// Zero-based map cells. Facing uses the player sheet order: down, up, right, left.
class TitleReplayScene {
  const TitleReplayScene(
    this.mapName,
    this.label,
    this.stops, {
    this.cameraOffset = const Point(0, 0),
  });
  final String mapName;
  final String label;
  final List<ReplayStop> stops;

  /// Camera center offset from the character, in tiles.
  final Point<int> cameraOffset;

  static const scenes = [
    TitleReplayScene('E1_CastleLore', '로어성 · 알현실', [
      ReplayStop(Point(50, 38), 1),
      ReplayStop(Point(48, 34), 3),
      ReplayStop(Point(50, 28), 1),
      ReplayStop(Point(52, 32), 2),
    ], cameraOffset: Point(0, -1)),
    TitleReplayScene('E1_CastleLore', '로어성 · 주점', [
      ReplayStop(Point(24, 30), 3, ms: 2400),
      ReplayStop(Point(27, 29), 2),
      ReplayStop(Point(27, 33), 0),
      ReplayStop(Point(24, 33), 1),
    ], cameraOffset: Point(-1, 0)),
    TitleReplayScene('E1_CastleLore', '로어성 · 왕립 죄수 수용소', [
      ReplayStop(Point(49, 18), 1),
      ReplayStop(Point(49, 15), 1),
      ReplayStop(Point(51, 14), 1),
      ReplayStop(Point(52, 16), 2),
    ], cameraOffset: Point(0, -1)),
    TitleReplayScene('E1_CastleLore', '로어성 · 용사의 묘지', [
      ReplayStop(Point(62, 74), 1),
      ReplayStop(Point(65, 74), 0),
      ReplayStop(Point(65, 76), 3),
      ReplayStop(Point(62, 76), 1, ms: 2800),
    ], cameraOffset: Point(1, 0)),
    TitleReplayScene('E1_Lore', '로어 대륙 · 로어성 앞', [
      ReplayStop(Point(19, 11), 1),
      ReplayStop(Point(22, 14), 2),
      ReplayStop(Point(25, 18), 0),
      ReplayStop(Point(19, 19), 0),
      ReplayStop(Point(16, 14), 3),
    ], cameraOffset: Point(0, -1)),
    TitleReplayScene('E1_Lore', '로어 대륙 · 라스트디치성 주변', [
      ReplayStop(Point(73, 53), 1),
      ReplayStop(Point(77, 53), 0),
      ReplayStop(Point(79, 56), 2),
      ReplayStop(Point(77, 59), 0),
    ]),
    TitleReplayScene('E1_Lore', '로어 대륙 · 메너스 인근 해안', [
      ReplayStop(Point(11, 91), 1),
      ReplayStop(Point(13, 92), 0, ms: 2300),
      ReplayStop(Point(10, 89), 2),
      ReplayStop(Point(10, 86), 1),
    ], cameraOffset: Point(0, 2)),
    TitleReplayScene('E1_Lore', '로어 대륙 · 메너스 동쪽', [
      ReplayStop(Point(38, 82), 2),
      ReplayStop(Point(42, 81), 1),
      ReplayStop(Point(44, 83), 3),
      ReplayStop(Point(41, 85), 1),
    ]),
    TitleReplayScene('E1_Valiant', '배리언트 피플즈성 · 남문', [
      ReplayStop(Point(37, 69), 1),
      ReplayStop(Point(37, 66), 2),
      ReplayStop(Point(39, 65), 1),
      ReplayStop(Point(36, 65), 3),
    ], cameraOffset: Point(0, 2)),
    TitleReplayScene('E1_Valiant', '배리언트 피플즈성 · 중앙 폐허', [
      ReplayStop(Point(38, 31), 2),
      ReplayStop(Point(41, 32), 0),
      ReplayStop(Point(43, 33), 2),
      ReplayStop(Point(40, 33), 3),
    ], cameraOffset: Point(1, 0)),
    TitleReplayScene('E1_Valiant', '배리언트 피플즈성 · 그라운드 게이트', [
      ReplayStop(Point(50, 9), 3),
      ReplayStop(Point(52, 9), 1),
      ReplayStop(Point(52, 7), 3),
      ReplayStop(Point(51, 8), 0),
    ], cameraOffset: Point(-1, 0)),
    TitleReplayScene('E1_Gaia', '가이아 테라 · 와이번 산기슭', [
      ReplayStop(Point(47, 7), 1),
      ReplayStop(Point(49, 7), 1),
      ReplayStop(Point(51, 8), 2),
      ReplayStop(Point(50, 9), 0),
    ], cameraOffset: Point(0, -1)),
    TitleReplayScene('E1_Gaia', '가이아 테라 · 가이아 테라성 주변', [
      ReplayStop(Point(31, 81), 3),
      ReplayStop(Point(32, 78), 1),
      ReplayStop(Point(34, 81), 2),
      ReplayStop(Point(31, 84), 1),
    ], cameraOffset: Point(-1, 0)),
    TitleReplayScene('E1_Gaia', '가이아 테라 · 퀘이크 화산', [
      ReplayStop(Point(81, 47), 1),
      ReplayStop(Point(81, 50), 1, ms: 2600),
      ReplayStop(Point(79, 52), 3),
      ReplayStop(Point(83, 52), 1),
    ], cameraOffset: Point(0, -2)),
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
      ReplayStop(start, stops.first.facing, ms: stops.first.ms),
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
      steps.add((from: current, to: current, facing: stop.facing, ms: stop.ms));
    }
    return steps;
  }
}
