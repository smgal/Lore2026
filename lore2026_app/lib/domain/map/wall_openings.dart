import 'map_model.dart';

/// CM2와 같은 1부터 시작하는 좌표. 원본 맵과 세이브 양쪽에 같은 배치를
/// 덧입힌다. 원래 벽 번호를 유지해 Map::GetTile과 통행 판정을 보존한다.
void applyWallOpenings(MapModel map, String mapName) {
  const castles = {'E1_CastleLore', 'E2_CastleLore', 'E3_Lore', 'E3_Dark'};
  if (!castles.contains(mapName)) return;

  void place(WallOpening kind, int ground, int x, int y, {int width = 1}) {
    for (var i = 0; i < width; i++) {
      map.getUnit(x - 1 + i, y - 1)?.opening = (ground: ground, kind: kind);
    }
  }

  // 북쪽 독방은 안쪽 복도에 면한 문 한 칸씩만 창살로 표시한다.
  for (final x in [45, 58]) {
    for (final y in [10, 15]) {
      place(WallOpening.bars, 84, x, y);
    }
  }

  // 주점 카운터 양끝의 세로 패널은 바깥쪽을 향한다.
  place(WallOpening.counter, 82, 12, 28, width: 8);
  for (var y = 27; y <= 29; y++) {
    place(WallOpening.counterLeft, 83, 11, y);
    place(WallOpening.counterRight, 83, 20, y);
  }

  // 벽을 가로질러 시선이 통하는 방향을 지정한다.
  place(WallOpening.windowNS, 84, 19, 52);
  place(WallOpening.windowEW, 84, 23, 50);
  place(WallOpening.windowEW, 84, 23, 54);
}
