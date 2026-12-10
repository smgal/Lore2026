/// 한 타일 이동을 정수 픽셀 단위로 나누기 위한 프레임/스텝 계획.
///
/// 타일 크기([tileSizePx])의 약수인 프레임 수([framesPerTile])만 선택하므로
/// 매 프레임 정확히 [pixelsPerFrame] 정수 픽셀씩만 이동한다.
/// 이동 도중 반픽셀 좌표가 발생하지 않고, 마지막 프레임에 잔여 픽셀로
/// 속도가 튀는 현상도 생기지 않는다.
class TileMovePlan {
  const TileMovePlan._({
    required this.tileSizePx,
    required this.framesPerTile,
    required this.pixelsPerFrame,
    required this.refreshRateHz,
  });

  final int tileSizePx;
  final int framesPerTile;
  final int pixelsPerFrame;
  final double refreshRateHz;

  /// 이 계획으로 한 타일을 이동하는 데 걸리는 시간 (ms).
  double get durationMs => framesPerTile * (1000.0 / refreshRateHz);

  /// [tileSizePx] 의 모든 양의 약수(오름차순)를 반환한다.
  static List<int> divisorsOf(int tileSizePx) {
    assert(tileSizePx > 0);
    final result = <int>[];
    for (int f = 1; f <= tileSizePx; f++) {
      if (tileSizePx % f == 0) result.add(f);
    }
    return result;
  }

  /// [refreshRateHz] 에서 `[minMs, maxMs]` 스펙(목표 [targetMs])에 가장 맞는
  /// [tileSizePx] 의 약수 프레임 수를 선택한다.
  ///
  /// 1. `[minMs, maxMs]` 안에 들어오는 약수가 있으면 그중 [targetMs] 에 가장 가까운
  ///    값을 고른다 (동률이면 더 부드러운 큰 프레임 수 우선).
  /// 2. 범위 안에 들어오는 약수가 없으면 전체 약수 중 [targetMs] 에 가장 가까운
  ///    값을 고른다 (동률이면 큰 프레임 수 우선).
  factory TileMovePlan.resolve({
    required int tileSizePx,
    required double refreshRateHz,
    required int minMs,
    required int maxMs,
    int? targetMs,
  }) {
    final safeHz = (refreshRateHz.isFinite && refreshRateHz > 0)
        ? refreshRateHz
        : 60.0;
    final target = (targetMs ?? ((minMs + maxMs) / 2)).toDouble();
    final frameMs = 1000.0 / safeHz;
    final divisors = divisorsOf(tileSizePx);

    final inRange = divisors.where((f) {
      final ms = f * frameMs;
      return ms >= minMs && ms <= maxMs;
    }).toList();

    final candidates = inRange.isNotEmpty ? inRange : divisors;

    int bestFrames = candidates.first;
    double bestDiff = (bestFrames * frameMs - target).abs();

    for (final f in candidates.skip(1)) {
      final diff = (f * frameMs - target).abs();
      if (diff < bestDiff - 1e-9 ||
          ((diff - bestDiff).abs() <= 1e-9 && f > bestFrames)) {
        bestFrames = f;
        bestDiff = diff;
      }
    }

    return TileMovePlan._(
      tileSizePx: tileSizePx,
      framesPerTile: bestFrames,
      pixelsPerFrame: tileSizePx ~/ bestFrames,
      refreshRateHz: safeHz,
    );
  }
}
