/// 시전 위치를 기준으로 제한된 관찰 시점. 일행의 위치와 독립적이다.
class HDFarSightObservation {
  HDFarSightObservation({
    required this.originX,
    required this.originY,
    required this.radius,
    required int mapWidth,
    required int mapHeight,
  }) : minX = (originX - radius).clamp(0, mapWidth - 1),
       maxX = (originX + radius).clamp(0, mapWidth - 1),
       minY = (originY - radius).clamp(0, mapHeight - 1),
       maxY = (originY + radius).clamp(0, mapHeight - 1),
       _x = originX,
       _y = originY;

  final int originX, originY, radius;
  final int minX, maxX, minY, maxY;
  int _x, _y;

  int get x => _x;
  int get y => _y;

  bool move(int dx, int dy) {
    final nextX = (_x + dx).clamp(minX, maxX);
    final nextY = (_y + dy).clamp(minY, maxY);
    if (nextX == _x && nextY == _y) return false;
    _x = nextX;
    _y = nextY;
    return true;
  }
}
