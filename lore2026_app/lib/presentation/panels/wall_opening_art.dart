import 'dart:math' show pi;
import 'dart:ui';

import '../../domain/map/map_unit.dart';

/// 16×16 도트. 원본 타일 시트는 임포터가 재생성하므로 따로 그린다.
/// 빈 자리는 원래 벽을 남기고, 가림·조명은 바닥과 함께 적용한다.
class WallOpeningArt {
  static final _pictures = <WallOpening, Picture>{};

  static void render(
    Canvas canvas,
    WallOpening kind,
    double x,
    double y,
    double size,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(size / 16);
    canvas.drawPicture(_pictures.putIfAbsent(kind, () => _record(kind)));
    canvas.restore();
  }

  static Picture _record(WallOpening kind) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    void box(int x, int y, int w, int h, int rgb) {
      paint.color = Color(0xff000000 | rgb);
      canvas.drawRect(
        Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
        paint,
      );
    }

    switch (kind) {
      case WallOpening.bars:
        box(0, 0, 16, 16, 0x151421);
        box(0, 2, 16, 11, 0x302d3a);
        for (var x = 1; x < 16; x += 4) {
          box(x, 0, 3, 16, 0x100e16);
          box(x, 0, 2, 16, 0x585568);
          box(x, 1, 1, 13, 0xaaa8b1);
          box(x, 2, 1, 2, 0xe7e1d9);
        }
        for (final y in [0, 13]) {
          box(0, y, 16, 3, 0x17141f);
          box(0, y, 16, 2, 0x504c59);
          box(0, y, 16, 1, 0x96909a);
          for (var x = 1; x < 16; x += 4) {
            box(x, y + 1, 1, 1, 0xdad5cc);
          }
        }
      case WallOpening.counter:
      case WallOpening.counterLeft:
      case WallOpening.counterRight:
        // 같은 무늬를 세워 양끝의 상판이 안쪽을 향하도록 맞춘다.
        if (kind != WallOpening.counter) {
          if (kind == WallOpening.counterLeft) {
            canvas.translate(16, 0);
          } else {
            canvas.scale(-1, 1);
          }
          canvas.rotate(pi / 2);
        }
        box(0, 0, 16, 16, 0x391b14);
        box(0, 1, 16, 7, 0xb2632b);
        box(0, 1, 16, 1, 0xf6c16a);
        box(0, 4, 16, 1, 0x84401e);
        box(0, 5, 16, 1, 0xd6883d);
        box(0, 7, 16, 1, 0xffd77a);
        box(0, 8, 16, 1, 0x91451d);
        box(2, 3, 5, 1, 0xd6883d);
        box(9, 2, 3, 1, 0xd6883d);
        box(0, 10, 16, 5, 0x784022);
        box(1, 10, 14, 4, 0x492215);
        box(2, 11, 12, 3, 0x9f5023);
        box(2, 11, 12, 1, 0xd28239);
        box(0, 10, 1, 5, 0xe5a252);
        box(0, 14, 16, 1, 0xbd692e);
      case WallOpening.windowNS:
      case WallOpening.windowEW:
        if (kind == WallOpening.windowEW) {
          canvas.translate(16, 0);
          canvas.rotate(pi / 2);
        }
        // 양옆 3도트는 원래 벽으로 두고 가운데 10도트의 벽 무늬만 40% 밝기로 낮춘다.
        canvas.drawRect(
          const Rect.fromLTWH(3, 0, 10, 16),
          paint..color = const Color(0x99000000),
        );
    }
    return recorder.endRecording();
  }
}
