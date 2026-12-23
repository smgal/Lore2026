import 'dart:math' as math;

/// 시전 위치를 기준으로 제한된 관찰 시점. 일행의 위치와 독립적이다.
class HDFarSightObservation {
  HDFarSightObservation({
    required this.originX,
    required this.originY,
    required this.radius,
    required int mapWidth,
    required int mapHeight,
    required int viewRadiusX,
    required int viewRadiusY,
  }) : minX = (originX - radius).clamp(0, mapWidth - 1),
       maxX = (originX + radius).clamp(0, mapWidth - 1),
       minY = (originY - radius).clamp(0, mapHeight - 1),
       maxY = (originY + radius).clamp(0, mapHeight - 1),
       _cameraX = _cameraRange(originX, radius, mapWidth, viewRadiusX),
       _cameraY = _cameraRange(originY, radius, mapHeight, viewRadiusY),
       _x = originX,
       _y = originY {
    _x = _x.clamp(_cameraX.min, _cameraX.max);
    _y = _y.clamp(_cameraY.min, _cameraY.max);
  }

  final int originX, originY, radius;
  final int minX, maxX, minY, maxY;
  final ({int min, int max}) _cameraX, _cameraY;
  int _x, _y;

  int get x => _x;
  int get y => _y;

  bool move(int dx, int dy) {
    final nextX = (_x + dx).clamp(_cameraX.min, _cameraX.max);
    final nextY = (_y + dy).clamp(_cameraY.min, _cameraY.max);
    if (nextX == _x && nextY == _y) return false;
    _x = nextX;
    _y = nextY;
    return true;
  }

  /// 화면 끝이 관찰 반경 안에 머물도록 중심의 이동 범위를 줄인다.
  /// 맵 끝에서는 관찰 가능한 타일이 최대한 화면을 채우는 시점을 사용한다.
  static ({int min, int max}) _cameraRange(
    int origin,
    int radius,
    int mapSize,
    int viewRadius,
  ) {
    final travel = math.max(0, radius - viewRadius);
    final min = origin - travel;
    final max = origin + travel;
    final mapMin = viewRadius;
    final mapMax = mapSize - 1 - viewRadius;
    if (mapMin > mapMax) {
      final center = ((mapSize - 1) ~/ 2).clamp(min, max);
      return (min: center, max: center);
    }
    return (min: mapMin.clamp(min, max), max: mapMax.clamp(min, max));
  }
}
