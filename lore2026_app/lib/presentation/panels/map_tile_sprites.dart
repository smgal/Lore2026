import 'package:bonfire/bonfire.dart';
import 'package:flutter/widgets.dart';
import '../../domain/map/map_model.dart';

class MapTileSprites {
  MapTileSprites._(this.ground, this.objects);
  final SpriteSheet ground;
  final SpriteSheet objects;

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
    final unit = map.getUnit(x, y);
    if (unit == null) return;
    final position = Vector2(x * tileSize, y * tileSize);
    final size = Vector2.all(tileSize);
    void draw(Sprite? sprite) {
      if (sprite == null) return;
      sprite.paint.filterQuality = FilterQuality.low;
      sprite.render(canvas, position: position, size: size);
    }

    draw(groundSprite(map.tileOverrides[unit.ixTile] ?? unit.ixTile));
    draw(objectSprite(unit.ixDecor));
    draw(objectSprite(unit.ixObj0));
    draw(objectSprite(unit.ixObj1));
  }
}
