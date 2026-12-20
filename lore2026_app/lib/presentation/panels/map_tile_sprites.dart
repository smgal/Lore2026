import 'package:bonfire/bonfire.dart';
import 'package:flutter/widgets.dart';
import '../../domain/map/map_model.dart';
import 'extrasensory_shimmer.dart';

class MapTileSprites {
  MapTileSprites._(this.ground, this.objects);
  final SpriteSheet ground;
  final SpriteSheet objects;
  late final _shimmer = ExtrasensoryShimmer(ground.image);
  late final _objectShimmer = ExtrasensoryShimmer(objects.image);

  static Future<MapTileSprites> load() async {
    Future<SpriteSheet> sheet(String name) async {
      final image = await Flame.images.load(name);
      return SpriteSheet.fromColumnsAndRows(
        image: image,
        columns: image.width ~/ 48,
        rows: image.height ~/ 48,
      );
    }

    return MapTileSprites._(
      await sheet('Lore_A5.png'),
      await sheet('Lore_B.png'),
    );
  }

  Sprite? groundSprite(int id) => id >= 0 && id < ground.columns * ground.rows
      ? ground.getSprite(id ~/ ground.columns, id % ground.columns)
      : null;

  Sprite? objectSprite(int id) {
    if (id <= 0 || id >= 256) return null;
    final row = id % 128 ~/ 8;
    final column = id ~/ 128 * 8 + id % 8;
    if (row >= objects.rows || column >= objects.columns) return null;
    return objects.getSprite(row, column);
  }

  /// 스프라이트의 투명도 마스크만 청록색으로 한 픽셀씩 넓혀 외곽선을 그린다.
  void renderTelekinesisOutline(Canvas canvas, int id, int x, int y, double tileSize) {
    final sprite = objectSprite(id);
    if (sprite == null) return;
    final position = Vector2(x * tileSize, y * tileSize);
    final size = Vector2.all(tileSize);
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..colorFilter = const ColorFilter.mode(Color(0xFF39E4D8), BlendMode.srcIn);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(position.x, position.y, tileSize, tileSize));
    for (final (dx, dy) in const [(1.5, 0.0), (-1.5, 0.0), (0.0, 1.5), (0.0, -1.5)]) {
      sprite.render(canvas, position: position + Vector2(dx, dy), size: size, overridePaint: paint);
    }
    sprite.render(canvas, position: position, size: size, overridePaint: spritePaint(1));
    canvas.restore();
  }

  void renderTelekinesisGhost(Canvas canvas, int id, int x, int y, double tileSize) {
    objectSprite(id)?.render(canvas,
      position: Vector2(x * tileSize, y * tileSize), size: Vector2.all(tileSize),
      overridePaint: Paint()..color = const Color(0x88FFFFFF)..filterQuality = FilterQuality.none,
    );
  }

  void renderCell(Canvas canvas, MapModel map, int x, int y, double tileSize) {
    renderGround(canvas, map, x, y, tileSize);
    renderObjects(canvas, map, x, y, tileSize, 1);
  }

  void renderGround(
    Canvas canvas,
    MapModel map,
    int x,
    int y,
    double tileSize, {
    double? shimmerSeconds,
  }) {
    final unit = map.getUnit(x, y);
    if (unit == null) return;
    final position = Vector2(x * tileSize, y * tileSize);
    final size = Vector2.all(tileSize);
    final groundId = map.tileOverrides[unit.ixTile] ?? unit.ixTile;
    final paint = spritePaint(1);
    final sprite = groundSprite(groundId);
    if (sprite != null && shimmerSeconds != null) {
      _shimmer.render(canvas, sprite.src, x, y, tileSize, shimmerSeconds);
    } else {
      sprite?.render(
        canvas,
        position: position,
        size: size,
        overridePaint: paint,
      );
    }
    objectSprite(
      unit.ixDecor,
    )?.render(canvas, position: position, size: size, overridePaint: paint);
  }

  void renderObjects(
    Canvas canvas,
    MapModel map,
    int x,
    int y,
    double tileSize,
    double brightness, {
    double? shimmerSeconds,
  }) {
    final unit = map.getUnit(x, y);
    if (brightness <= 0 ||
        unit == null ||
        (unit.ixObj0 == 0 && unit.ixObj1 == 0)) {
      return;
    }
    final position = Vector2(x * tileSize, y * tileSize);
    final size = Vector2.all(tileSize);
    final paint = spritePaint(brightness);
    for (var layer = 0; layer < 2; layer++) {
      final id = layer == 0 ? unit.ixObj0 : unit.ixObj1;
      final sprite = objectSprite(id);
      if (sprite == null) continue;
      if (shimmerSeconds != null && id < 128) {
        _objectShimmer.render(
          canvas,
          sprite.src,
          x,
          y,
          tileSize,
          shimmerSeconds,
          objectPaint: paint,
        );
      } else {
        sprite.render(
          canvas,
          position: position,
          size: size,
          overridePaint: paint,
        );
      }
    }
  }

  // RGB만 낮춘다. 반투명으로 그리면 물체 뒤의 바닥이 비친다.
  final _paints = List<Paint?>.filled(256, null);
  Paint spritePaint(double brightness) {
    final level = (brightness * 255).round();
    return _paints[level] ??= Paint()
      ..filterQuality = FilterQuality.low
      ..colorFilter = level == 255
          ? null
          : ColorFilter.mode(
              Color.fromARGB(255, level, level, level),
              BlendMode.modulate,
            );
  }
}
