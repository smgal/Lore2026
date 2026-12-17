import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart' show Matrix4;

/// 초감각이 감지한 칸 안에서만 원래 바닥 무늬가 일렁인다.
/// 정점과 텍스처 버퍼는 여러 타일, 여러 프레임에서 재사용한다.
class ExtrasensoryShimmer {
  ExtrasensoryShimmer(ui.Image sheet)
    : _paint = ui.Paint()
        ..shader = ui.ImageShader(
          sheet,
          ui.TileMode.clamp,
          ui.TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: ui.FilterQuality.low,
        );

  final ui.Paint _paint;
  static const _columns = 5;
  static const _rows = 17;
  static const _count = _columns * _rows;
  final _points = Float32List(_count * 2);
  final _uv = Float32List(_count * 2);
  final _colors = Int32List(_count);
  static final _indices = Uint16List.fromList([
    for (var row = 0; row < _rows - 1; row++)
      for (var i = row * _columns; i < (row + 1) * _columns - 1; i++) ...[
        i,
        i + 1,
        i + _columns,
        i + _columns,
        i + 1,
        i + _columns + 1,
      ],
  ]);

  void render(
    ui.Canvas canvas,
    ui.Rect src,
    int x,
    int y,
    double size,
    double seconds, {
    ui.Paint? objectPaint,
  }) {
    // 월드 좌표로 위상차를 주므로 카메라가 움직여도 파동은 타일을 따라간다.
    final phase = seconds * (2 * math.pi / 2.8);
    final offset = x * 0.83 + y * 0.51;
    for (var row = 0; row < _rows; row++) {
      final v = row / (_rows - 1);
      final wave = v * 3 * math.pi + phase * 2 + offset;
      final drift =
          1.35 * math.sin(wave) + 0.45 * math.sin(phase + v * 5 - offset);
      final fade = 4 * v * (1 - v);
      final crest = 0.5 + 0.5 * math.cos(wave);
      for (var col = 0; col < _columns; col++) {
        final i = row * _columns + col;
        final u = col / (_columns - 1);
        // 가장자리를 고정해 이웃 그림을 끌어오거나 빈틈이 생기지 않게 한다.
        final weight = fade * 4 * u * (1 - u);
        _points[2 * i] = (x + u) * size + weight * drift;
        _points[2 * i + 1] = (y + v) * size;
        _uv[2 * i] = src.left + u * src.width;
        _uv[2 * i + 1] = src.top + v * src.height;
        // 단색 바닥에서도 물결의 마루가 보이도록 푸른 빛을 살짝 더한다.
        final light = (weight * (10 + 58 * crest * crest)).round();
        _colors[i] = objectPaint == null
            ? 0xff000000 |
                  ((light ~/ 3) << 16) |
                  ((light * 4 ~/ 5) << 8) |
                  light
            : 0xffffffff - (light << 16) - ((light ~/ 4) << 8);
      }
    }
    // 바위처럼 위에 얹힌 그림은 투명도와 시야에 따른 원래 밝기를 유지한다.
    _paint.colorFilter = objectPaint?.colorFilter;
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      _points,
      textureCoordinates: _uv,
      colors: _colors,
      indices: _indices,
    );
    canvas.drawVertices(
      mesh,
      objectPaint == null ? ui.BlendMode.screen : ui.BlendMode.modulate,
      _paint,
    );
    mesh.dispose();
  }
}
