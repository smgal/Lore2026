import 'package:bonfire/bonfire.dart';
import 'package:flutter/widgets.dart';
import '../../domain/map/map_model.dart';
import 'extrasensory_shimmer.dart';
import 'wall_opening_art.dart';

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
    final opening = map.openingFor(unit);
    if (opening != null) {
      WallOpeningArt.render(canvas, opening, position.x, position.y, tileSize);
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
