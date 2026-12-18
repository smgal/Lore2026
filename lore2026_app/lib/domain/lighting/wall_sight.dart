import 'dart:typed_data';

import '../map/map_model.dart';
import '../map/tile_properties.dart';

/// 일행 중심의 전방위 시야. 밝기와 지형 가림에 같은 픽셀 판정을 쓴다.
/// 화면보다 한 칸 더 계산해 이동 중 먼저 들어오는 가장자리도 가린다.
class HDWallSight {
  HDWallSight({required this.radius, required this.tileSize})
    : assert(radius >= 0),
      assert(tileSize > 0 && tileSize.isEven);

  final int radius;
  final int tileSize;
  late final int _side = radius * 2 + 1;
  late final int _size = _side * tileSize;
  late final _walls = Uint8List(_side * _side);
  late final _area = Uint32List(_side * _side);
  late final _pixels = Uint8List(_size * _size);
  int? _left, _top;
  int _inTileX = 0, _inTileY = 0;
  bool _open = true;

  /// 기존 방식은 한 걸음을 마칠 때까지 출발 타일 중심을 유지한다.
  bool update(MapModel map, int x, int y) => updateAtPixel(
    map,
    x * tileSize + tileSize ~/ 2,
    y * tileSize + tileSize ~/ 2,
  );

  /// 월드 픽셀로 받은 주인공 중심과 주변의 시선 차단 상태가 캐시 기준이다.
  /// CM2가 제자리에서 벽을 바꾸는 경우도 검사한다.
  bool updateAtPixel(MapModel map, int centerX, int centerY) {
    final inX = centerX % tileSize, inY = centerY % tileSize;
    final left = (centerX - inX) ~/ tileSize - radius;
    final top = (centerY - inY) ~/ tileSize - radius;
    var changed =
        _left != left || _top != top || _inTileX != inX || _inTileY != inY;
    var open = true;
    for (var j = 0; j < _side; j++) {
      for (var i = 0; i < _side; i++) {
        final unit = map.getUnit(left + i, top + j);
        final ground = unit == null
            ? 0
            : (map.tileOverrides[unit.ixTile] ?? unit.ixTile);
        final blocked =
            unit != null &&
            (i != radius || j != radius) &&
            !HDTileProperties.isOpening(unit, effectiveGround: ground) &&
            HDTileProperties.blocksSight(ground);
        final k = j * _side + i;
        final value = blocked ? 1 : 0;
        if (_walls[k] != value) changed = true;
        _walls[k] = value;
        if (blocked) open = false;
      }
    }
    if (!changed) return false;
    _left = left;
    _top = top;
    _inTileX = inX;
    _inTileY = inY;
    _open = open;
    if (!open) _cast();
    return true;
  }

  void _cast() {
    final originX = (radius * tileSize + _inTileX) * 2;
    final originY = (radius * tileSize + _inTileY) * 2;
    _area.fillRange(0, _area.length, 0);
    _pixels.fillRange(0, _pixels.length, 1);
    for (var i = 0; i < _walls.length; i++) {
      final x = i % _side, y = i ~/ _side;
      if (!_hasInterveningWall(x, y)) {
        _area[i] = tileSize * tileSize;
        continue;
      }
      // 중심과 픽셀 사이의 좌표를 두 배로 잡아 반 픽셀과 꼭짓점을
      // 정수로 비교한다. DDA가 처음 만난 벽은 칸 전체를 드러낸다.
      final left = x * tileSize, top = y * tileSize;
      for (var py = top; py < top + tileSize; py++) {
        final dy = py * 2 + 1 - originY;
        for (var px = left; px < left + tileSize; px++) {
          if (_reaches(px * 2 + 1 - originX, dy)) {
            _area[i]++;
          } else {
            _pixels[py * _size + px] = 0;
          }
        }
      }
    }
    for (var i = 0; i < _walls.length; i++) {
      if (_walls[i] == 0) continue;
      if (_area[i] == 0) {
        if (!_joinsVisibleWalls(i)) continue;
        _area[i] = tileSize * tileSize;
      }
      final start = (i ~/ _side) * tileSize * _size + (i % _side) * tileSize;
      for (var j = 0; j < tileSize; j++) {
        final offset = start + j * _size;
        _pixels.fillRange(offset, offset + tileSize, 1);
      }
    }
  }

  // 안쪽 모서리는 양옆 벽에 먼저 닿아 시선이 직접 닿지 않는다.
  // 두 벽 사이의 한 칸만 잇는다. 안쪽 대각선이 벽이면 이어 그린
  // 모서리에서 다시 그 뒤쪽 벽으로 번질 수 있으므로 제외한다.
  bool _joinsVisibleWalls(int i) {
    final dx = (radius - i % _side).sign;
    final dy = (radius - i ~/ _side).sign * _side;
    if (dx == 0 || dy == 0) return false;
    final inside = i + dx + dy;
    return _walls[inside] == 0 &&
        _area[inside] > 0 &&
        _walls[i + dx] != 0 &&
        _area[i + dx] > 0 &&
        _walls[i + dy] != 0 &&
        _area[i + dy] > 0;
  }

  // 직선은 시작 칸과 끝 칸을 잇는 사각형을 벗어나지 않는다.
  // 그 안에 다른 벽이 없으면 1,024개 픽셀을 따로 검사할 필요가 없다.
  bool _hasInterveningWall(int x, int y) {
    final left = x < radius ? x : radius, right = x > radius ? x : radius;
    final top = y < radius ? y : radius, bottom = y > radius ? y : radius;
    for (var j = top; j <= bottom; j++) {
      for (var i = left; i <= right; i++) {
        if ((i != x || j != y) && _walls[j * _side + i] != 0) return true;
      }
    }
    return false;
  }

  bool _reaches(int dx, int dy) {
    final sx = dx < 0 ? -1 : 1, sy = dy < 0 ? -_side : _side;
    final ax = dx.abs(), ay = dy.abs();
    // 다음 세로/가로 경계까지의 시간을 공통 분모 ax*ay로 환산한다.
    final end = ax * ay;
    // 첫 경계까지만 칸 안의 실제 위치에 따라 다르다. 경계 위에서는
    // 왼쪽·위쪽으로 향하는 광선이 거리 0에서 바로 옆 칸에 들어간다.
    var tx = (dx < 0 ? _inTileX : tileSize - _inTileX) * 2 * ay;
    var ty = (dy < 0 ? _inTileY : tileSize - _inTileY) * 2 * ax;
    var i = radius * _side + radius;
    while (tx < end || ty < end) {
      if (tx == ty) {
        // 폭이 없는 대각선 틈으로는 통과하지 않는다.
        if (_walls[i + sx] != 0 || _walls[i + sy] != 0) return false;
        i += sx + sy;
        tx += 2 * tileSize * ay;
        ty += 2 * tileSize * ax;
      } else if (tx < ty) {
        i += sx;
        tx += 2 * tileSize * ay;
      } else {
        i += sy;
        ty += 2 * tileSize * ax;
      }
      if (_walls[i] != 0) {
        _area[i] = tileSize * tileSize;
        return false;
      }
    }
    return true;
  }

  /// 한 칸짜리 그림의 노출 비율. 움직이는 배우는 현재 그림의 사각형을 쓴다.
  double brightness(double x, double y) {
    if (_open) return 1;
    final px = ((x - _left!) * tileSize).round();
    final py = ((y - _top!) * tileSize).round();
    if (px < 0 || py < 0 || px + tileSize > _size || py + tileSize > _size) {
      return 0;
    }
    final total = tileSize * tileSize;
    if (px % tileSize == 0 && py % tileSize == 0) {
      return _area[(py ~/ tileSize) * _side + px ~/ tileSize] / total;
    }
    var count = 0;
    for (var j = 0; j < tileSize; j++) {
      final start = (py + j) * _size + px;
      for (var i = start; i < start + tileSize; i++) {
        count += _pixels[i];
      }
    }
    return count / total;
  }

  /// 가려진 구간을 월드 픽셀 좌표로 전달한다. 오른쪽 끝은 포함하지 않는다.
  void forEachShadow(void Function(int left, int top, int right) add) {
    if (_open) return;
    final left = _left! * tileSize, top = _top! * tileSize;
    for (var y = 0; y < _size; y++) {
      final row = y * _size;
      var x = 0;
      while (x < _size) {
        while (x < _size && _pixels[row + x] != 0) {
          x++;
        }
        final start = x;
        while (x < _size && _pixels[row + x] == 0) {
          x++;
        }
        if (x > start) add(left + start, top + y, left + x);
      }
    }
  }
}
