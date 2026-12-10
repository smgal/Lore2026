import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';

import '../../application/game_session.dart';
import '../../domain/lighting/sight_calculator.dart';
import '../../domain/map/actor.dart';
import '../../domain/map/map_model.dart';
import '../../domain/party/party.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../host/flutter_ui_host.dart';
import 'map_tile_sprites.dart';

/// Renders the tiled map and the per-tile shadow/visibility overlay.
/// Game rules (sight radius, moonlight, light bit) come from
/// [HDSightCalculator]; this class only loads sprite sheets and paints.
class HDWorldMap extends WorldMap {
  final MapModel mapModel;

  MapTileSprites? _tiles;
  SpriteSheet? _actorSheet; // Lore_C — 바닥을 뺀 원작 사람 그림
  SpriteSheet? _stripSheet; // 3부 스프라이트 띠 — 24px, 타일 표에 없는 그림

  static const double renderTileSize = HDConfig.tileSize;
  static const double srcTileSize = 48.0;

  HDWorldMap(this.mapModel) : super([]);

  @override
  int get priority => -1; // Ensure map is below player

  @override
  Future<void> onLoad() async {
    try {
      _tiles = await MapTileSprites.load();
      final strip = await Flame.images.load('lore_sprite_transparent.png');
      _stripSheet = SpriteSheet.fromColumnsAndRows(
        image: strip,
        columns: strip.width ~/ 24,
        rows: 1,
      );
      final imageC = await Flame.images.load('Lore_C.png');
      _actorSheet = SpriteSheet.fromColumnsAndRows(
        image: imageC,
        columns: (imageC.width / srcTileSize).floor(),
        rows: (imageC.height / srcTileSize).floor(),
      );
    } catch (e) {
      print("Error loading tile sheets: $e");
    }
    return super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    final tiles = _tiles;
    if (tiles == null) return;

    // Viewport Culling for performance
    final camera = gameRef.camera;
    final viewport = camera.viewport.size;

    Vector2 cameraPos = camera.position;
    if (cameraPos.x == 0 &&
        cameraPos.y == 0 &&
        (mapModel.width > 10 || mapModel.height > 10)) {
      cameraPos = Vector2(
        HDGameMain().party.x * renderTileSize,
        HDGameMain().party.y * renderTileSize,
      );
    }

    int startX = ((cameraPos.x - viewport.x / 2) / renderTileSize).floor();
    int startY = ((cameraPos.y - viewport.y / 2) / renderTileSize).floor();
    int endX = ((cameraPos.x + viewport.x / 2) / renderTileSize).ceil();
    int endY = ((cameraPos.y + viewport.y / 2) / renderTileSize).ceil();

    startX = startX.clamp(0, mapModel.width - 1);
    startY = startY.clamp(0, mapModel.height - 1);
    endX = endX.clamp(0, mapModel.width - 1);
    endY = endY.clamp(0, mapModel.height - 1);

    for (int y = startY; y <= endY; y++) {
      for (int x = startX; x <= endX; x++) {
        tiles.renderCell(canvas, mapModel, x, y, renderTileSize);
      }
    }

    // 장면 속 인물 — 칸 위에 겹쳐, 어둠보다 먼저 그린다.
    _renderActors(canvas);

    for (int y = startY; y <= endY; y++) {
      for (int x = startX; x <= endX; x++) {
        final unit = mapModel.getUnit(x, y);
        if (unit == null) continue;
        _renderShadow(canvas, x, y, unit.shadow);
      }
    }
  }

  void _renderActors(Canvas canvas) {
    final actors = HDGameSession().actors.values;
    if (actors.isEmpty) return;
    final now = HDActorClock.nowMs;
    for (final a in actors) {
      final (ax, ay) = a.positionAt(now);
      final sprite = a.strip >= 0
          ? _stripSprite(a.strip)
          : a.cutout >= 0
          ? _actorSprite(a.cutout)
          : (a.sprite > 0
                ? _tiles?.objectSprite(a.sprite)
                : _tiles?.groundSprite(a.a5));
      if (sprite == null) continue;
      sprite.paint.filterQuality = FilterQuality.low;
      sprite.render(
        canvas,
        position: Vector2(
          (ax * renderTileSize).roundToDouble(),
          (ay * renderTileSize).roundToDouble(),
        ),
        size: Vector2(renderTileSize, renderTileSize),
      );
    }
  }

  Sprite? _stripSprite(int id) {
    final sheet = _stripSheet;
    if (sheet == null || id >= sheet.columns) return null;
    return sheet.getSprite(0, id);
  }

  Sprite? _actorSprite(int id) {
    final sheet = _actorSheet;
    if (sheet == null || sheet.columns <= 0) return null;
    final row = id ~/ sheet.columns, col = id % sheet.columns;
    if (row >= sheet.rows) return null;
    return sheet.getSprite(row, col);
  }

  void _renderShadow(Canvas canvas, int x, int y, int shadowVal) {
    if (shadowVal <= 0) return;

    final HDParty party = HDGameMain().party;
    final session = HDGameSession();
    final mapType = session.gameOption.mapType;
    final darkZone = session.mapRuntime.darkZone;

    int sightRange = HDSightCalculator.sightRangeFor(
      world: party.world,
      mapType: mapType,
      darkZone: darkZone,
    );

    // Full daylight: no darkness to draw.
    if (sightRange >= HDSightCalculator.fullSight) return;

    int pX = party.x;
    int pY = party.y;

    final game = HDFlutterUiHost().bonfireGame;
    if (game != null && game.player != null) {
      double valX = game.player!.position.x / renderTileSize;
      double valY = game.player!.position.y / renderTileSize;

      // When moving (+), use ceil to see ahead. When moving (-), use floor —
      // gives instant feedback for direction of movement.
      pX = (valX > party.x) ? valX.ceil() : valX.floor();
      pY = (valY > party.y) ? valY.ceil() : valY.floor();
    }

    bool inMoonlight = HDSightCalculator.isInMoonlight(
      world: party.world,
      mapType: mapType,
      darkZone: darkZone,
    );
    // cm2 `Map::SetLightArea` 로 밝혀 둔 칸은 시야 반경과 무관하게
    // 완전히 밝다 — 원작 `map::setLight` 와 같다.
    int lightBit = HDGameSession().lightAreas.isLit(x, y)
        ? 15
        : HDSightCalculator.lightBitFor(
            mapX: x,
            mapY: y,
            playerX: pX,
            playerY: pY,
            sightRange: sightRange,
          );
    int ix = ((shadowVal ^ 15) | lightBit) ^ 15;

    bool isThisTileBackOut = !inMoonlight && (ix == 15);

    if (ix > 0) {
      int shadowSpriteId = 240 + ix;
      final shadowSprite = _tiles?.objectSprite(shadowSpriteId);
      if (shadowSprite != null) {
        shadowSprite.paint.filterQuality = FilterQuality.low;
        shadowSprite.render(
          canvas,
          position: Vector2(x * renderTileSize, y * renderTileSize),
          size: Vector2(renderTileSize, renderTileSize),
        );

        if (isThisTileBackOut) {
          shadowSprite.render(
            canvas,
            position: Vector2(x * renderTileSize, y * renderTileSize),
            size: Vector2(renderTileSize, renderTileSize),
          );
        }
      }
    }
  }
}
