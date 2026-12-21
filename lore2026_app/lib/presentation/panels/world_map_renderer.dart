import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';

import '../../application/game_session.dart';
import '../../application/telekinesis.dart';
import '../../domain/lighting/sight_calculator.dart';
import '../../domain/lighting/wall_sight.dart';
import '../../domain/map/actor.dart';
import '../../domain/map/map_model.dart';
import '../../domain/map/tile_properties.dart';
import '../../domain/party/party.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import 'map_tile_sprites.dart';

/// 바닥과 벽 가림 → 분리된 물체와 인물 → 횃불·달빛·암흑 순서로 그린다.
class HDWorldMap extends WorldMap {
  final MapModel mapModel;
  bool reduceMotion = false;
  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  MapTileSprites? _tiles;
  SpriteSheet? _actorSheet; // Lore_C — 바닥을 뺀 원작 사람 그림
  SpriteSheet? _stripSheet; // 3부 스프라이트 띠 — 24px, 타일 표에 없는 그림

  static const double renderTileSize = HDConfig.tileSize;
  static const double srcTileSize = 48.0;

  final _sight = HDWallSight(
    radius: HDConfig.mapViewportWidth ~/ HDConfig.tileSizePx ~/ 2 + 1,
    tileSize: HDConfig.tileSizePx,
  );
  Path? _shadow;
  final _senseOutline = Paint()
    ..color = const Color(0xFFFFD65A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..isAntiAlias = false;
  final _senseBorder = Paint()
    ..color = const Color(0xFF392445)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..isAntiAlias = false;
  final _shadowPaint = Paint()
    ..color = Colors.black
    ..isAntiAlias = false
    ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2);

  // Darkness alpha mask parameters (night / cave / torch).
  static const double _moonlightDarkAlpha = 0.65;
  static const double _pitchDarkAlpha = 0.94;
  static const List<double> _torchFalloffStops = <double>[
    0.0,
    0.35,
    0.55,
    0.72,
    0.85,
    0.95,
    1.0,
  ];
  static const List<Color> _torchFalloffColors = <Color>[
    Color.fromRGBO(0, 0, 0, 1.00),
    Color.fromRGBO(0, 0, 0, 0.98),
    Color.fromRGBO(0, 0, 0, 0.88),
    Color.fromRGBO(0, 0, 0, 0.62),
    Color.fromRGBO(0, 0, 0, 0.28),
    Color.fromRGBO(0, 0, 0, 0.06),
    Color.fromRGBO(0, 0, 0, 0.00),
  ];

  final Paint _darkLayerPaint = Paint();
  final Paint _darkFillPaint = Paint();
  final Paint _torchCutoutPaint = Paint()..blendMode = BlendMode.dstOut;
  final Paint _litTileCutoutPaint = Paint()
    ..blendMode = BlendMode.dstOut
    ..color = Colors.black
    ..maskFilter = const MaskFilter.blur(
      BlurStyle.normal,
      renderTileSize * 0.15,
    );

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
    final player = gameRef.player;
    // The map and player load independently. Reveal them together.
    if (tiles == null || (player != null && !player.isMounted)) return;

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

    // 걷는 중에는 논리 좌표가 출발 칸에 남아 있다. 시야와 조명은 같은
    // 스프라이트 중심을 사용하고, 이동·사건 판정 좌표는 건드리지 않는다.
    final position = gameRef.player?.position;
    final session = HDGameSession();
    final party = session.party;
    final observation = session.farSight;
    final center = observation == null
        ? Offset(
            (position?.x ?? party.x * renderTileSize) + renderTileSize / 2,
            (position?.y ?? party.y * renderTileSize) + renderTileSize / 2,
          )
        : Offset(
            (observation.x + 0.5) * renderTileSize,
            (observation.y + 0.5) * renderTileSize,
          );
    renderRegion(
      canvas,
      tiles,
      startX,
      startY,
      endX,
      endY,
      playerCenter: center,
      elapsedSeconds: _elapsed,
    );
    _renderDarknessOverlay(canvas, startX, startY, endX, endY, center);
  }

  /// 카메라와 조명을 제외한 지도 출력. 타이틀 재생·전체 지도는 그대로 둔다.
  void renderRegion(
    Canvas canvas,
    MapTileSprites tiles,
    int startX,
    int startY,
    int endX,
    int endY, {
    Offset? playerCenter,
    double elapsedSeconds = 0,
  }) {
    final session = HDGameSession();
    final party = session.party;
    final buffs = party.world.buffs;
    final observation = identical(session.map, mapModel) ? session.farSight : null;
    final reveal = session.allowsSightPowers &&
        (observation != null || buffs.clairvoyanceSteps > 0);
    final sense =
        session.allowsSightPowers &&
        buffs.extrasensorySteps > 0 &&
        !session.mapRuntime.darkZone;
    final usePixels = HDConfig.pixelLoSEnabled;
    final applySight = !reveal && (usePixels || HDConfig.gridLoSEnabled);
    // 관찰 위치가 반경의 끝에 있더라도 화면 가장자리로 범위 밖의 지형이나
    // 인물이 드러나지 않도록 모든 지도 층에 같은 클립을 적용한다.
    canvas.save();
    if (observation != null) {
      canvas.drawRect(
        Rect.fromLTRB(
          startX * renderTileSize,
          startY * renderTileSize,
          (endX + 1) * renderTileSize,
          (endY + 1) * renderTileSize,
        ),
        Paint()..color = Colors.black,
      );
      canvas.clipRect(
        Rect.fromLTRB(
          observation.minX * renderTileSize,
          observation.minY * renderTileSize,
          (observation.maxX + 1) * renderTileSize,
          (observation.maxY + 1) * renderTileSize,
        ),
        doAntiAlias: false,
      );
    }
    final changed =
        applySight &&
        (usePixels && playerCenter != null
            ? _sight.updateAtPixel(
                mapModel,
                playerCenter.dx.round(),
                playerCenter.dy.round(),
              )
            : _sight.update(mapModel, party.x, party.y));
    if (changed) {
      _shadow = null;
      _sight.forEachShadow((left, top, right) {
        (_shadow ??= Path()).addRect(
          Rect.fromLTRB(
            left.toDouble(),
            top.toDouble(),
            right.toDouble(),
            top + 1.0,
          ),
        );
      });
    }

    for (int y = startY; y <= endY; y++) {
      for (int x = startX; x <= endX; x++) {
        final detected =
            sense &&
            (!applySight ||
                _sight.brightness(x.toDouble(), y.toDouble()) > 0) &&
            _detects(x, y);
        tiles.renderGround(
          canvas,
          mapModel,
          x,
          y,
          renderTileSize,
          shimmerSeconds: detected && !reduceMotion ? elapsedSeconds : null,
        );
        if (detected && reduceMotion) {
          final rect = Rect.fromLTWH(
            x * renderTileSize,
            y * renderTileSize,
            renderTileSize,
            renderTileSize,
          ).deflate(3);
          canvas.drawRect(rect, _senseBorder);
          canvas.drawRect(rect, _senseOutline);
        }
      }
    }
    // 초감각과 바닥 그림에 같은 시야 마스크를 적용한다.
    _renderActors(canvas, tiles, ground: true, applySight: applySight);
    if (applySight && _shadow != null) canvas.drawPath(_shadow!, _shadowPaint);

    for (int y = startY; y <= endY; y++) {
      for (int x = startX; x <= endX; x++) {
        final unit = mapModel.getUnit(x, y);
        if (unit == null) continue;
        if (unit.ixObj0 == 0 && unit.ixObj1 == 0) continue;
        tiles.renderObjects(
          canvas,
          mapModel,
          x,
          y,
          renderTileSize,
          applySight ? _sight.brightness(x.toDouble(), y.toDouble()) : 1,
          shimmerSeconds: sense && !reduceMotion && _detects(x, y)
              ? elapsedSeconds
              : null,
        );
      }
    }
    _renderActors(canvas, tiles, ground: false, applySight: applySight);
    if (identical(session.map, mapModel)) _renderTelekinesis(canvas, tiles);
    canvas.restore();
  }

  void _renderTelekinesis(Canvas canvas, MapTileSprites tiles) {
    final preview = HDTelekinesis().preview;
    if (preview == null) return;
    for (final object in preview.plans.map((p) => p.object).toSet()) {
      final (x, y) = object.position;
      tiles.renderTelekinesisOutline(canvas, object.sprite, x, y, renderTileSize);
    }
    for (final plan in preview.plans.where((p) => p.object == preview.selected)) {
      final (x, y) = plan.object.position;
      final dx = (plan.destination.$1 - x).toDouble();
      final dy = (plan.destination.$2 - y).toDouble();
      final length = Offset(dx, dy).distance;
      if (length == 0) continue;
      final direction = Offset(dx / length, dy / length);
      final center = Offset((x + .5) * renderTileSize, (y + .5) * renderTileSize);
      final end = center + direction * 12;
      final start = center + direction * 4;
      final base = end - direction * 5;
      final across = Offset(-direction.dy, direction.dx) * 3;
      final paint = Paint()..color = const Color(0xFFE5FFFA)..strokeWidth = 2..strokeCap = StrokeCap.round;
      canvas.drawLine(start, end, paint);
      canvas.drawLine(end, base + across, paint);
      canvas.drawLine(end, base - across, paint);
    }
    final chosen = preview.chosen;
    if (chosen != null) {
      tiles.renderTelekinesisGhost(canvas, chosen.object.sprite,
        chosen.destination.$1, chosen.destination.$2, renderTileSize);
    }
  }

  bool _detects(int x, int y) {
    final unit = mapModel.getUnit(x, y);
    if (unit == null) return false;
    final action = HDTileProperties.getUnitAction(unit);
    if (action == HDTileAction.event) return true;
    final ground = mapModel.tileOverrides[unit.ixTile] ?? unit.ixTile;
    return action == HDTileAction.move &&
        !HDTileProperties.isOpening(unit, effectiveGround: ground) &&
        HDTileProperties.blocksSight(ground);
  }

  void _renderActors(
    Canvas canvas,
    MapTileSprites tiles, {
    required bool ground,
    required bool applySight,
  }) {
    final actors = HDGameSession().actors.values;
    if (actors.isEmpty) return;
    final now = HDActorClock.nowMs;
    for (final a in actors) {
      final baked = a.strip < 0 && a.cutout < 0 && a.sprite <= 0;
      if (baked != ground) continue;
      final (ax, ay) = a.positionAt(now);
      final brightness = ground || !applySight
          ? 1.0
          : _sight.brightness(ax, ay);
      if (brightness == 0) continue;
      final sprite = a.strip >= 0
          ? _stripSprite(a.strip)
          : a.cutout >= 0
          ? _actorSprite(a.cutout)
          : (a.sprite > 0
                ? tiles.objectSprite(a.sprite)
                : tiles.groundSprite(a.a5));
      if (sprite == null) continue;
      sprite.render(
        canvas,
        overridePaint: tiles.spritePaint(brightness),
        position: Vector2(
          (ax * renderTileSize).roundToDouble(),
          (ay * renderTileSize).roundToDouble(),
        ),
        size: Vector2(renderTileSize, renderTileSize),
      );
    }
  }

  Sprite? _stripSprite(int id) {
    // 3부 제작자 장면도 맵의 제작자 타일과 같은 외형을 사용한다.
    if (id == 24) return _tiles?.objectSprite(136);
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

  void _renderDarknessOverlay(
    Canvas canvas,
    int startX,
    int startY,
    int endX,
    int endY,
    Offset center,
  ) {
    final HDParty party = HDGameMain().party;
    final session = HDGameSession();
    final mapType = session.gameOption.mapType;
    final darkZone = session.mapRuntime.darkZone;

    final int sightRange = HDSightCalculator.sightRangeFor(
      world: party.world,
      mapType: mapType,
      darkZone: darkZone,
    );

    // Full daylight: no darkness to draw.
    if (sightRange >= HDSightCalculator.fullSight) return;

    final double moonlight = HDSightCalculator.moonlightIntensity(
      world: party.world,
      mapType: mapType,
      darkZone: darkZone,
      mapAllowsMoonlight: session.mapInfo?.allowsMoonlight,
    );

    final Rect darkRect = Rect.fromLTRB(
      startX * renderTileSize,
      startY * renderTileSize,
      (endX + 1) * renderTileSize,
      (endY + 1) * renderTileSize,
    );

    canvas.saveLayer(darkRect, _darkLayerPaint);

    // 1. Base darkness across the visible viewport, interpolated by lunar phase
    //    (0.0 = new moon / indoor / cave → pitch dark, 1.0 = full moon → dim).
    final double darkAlpha =
        _pitchDarkAlpha + (_moonlightDarkAlpha - _pitchDarkAlpha) * moonlight;
    _darkFillPaint.color = Color.fromRGBO(0, 0, 0, darkAlpha);
    canvas.drawRect(darkRect, _darkFillPaint);

    // 2. Preserve statically lit tiles (L5 shadow < 15) and script lightAreas.
    //    Combine all lit rects into a single Path so the blur applies only to
    //    the outer boundary and never leaves dark seams between adjacent tiles.
    final lightAreas = session.lightAreas;
    final double halfTile = renderTileSize * 0.5;
    final Path litPath = Path();
    bool hasLitTiles = false;
    for (int y = startY; y <= endY; y++) {
      for (int x = startX; x <= endX; x++) {
        final unit = mapModel.getUnit(x, y);
        if (unit == null) continue;

        final double tx = x * renderTileSize;
        final double ty = y * renderTileSize;

        if (unit.shadow <= 0 || lightAreas.isLit(x, y)) {
          litPath.addRect(
            Rect.fromLTWH(tx, ty, renderTileSize, renderTileSize).inflate(0.25),
          );
          hasLitTiles = true;
        } else if (unit.shadow < 15) {
          for (int sy = 0; sy < 2; sy++) {
            for (int sx = 0; sx < 2; sx++) {
              final int shift = sx + 2 * sy;
              if ((unit.shadow & (1 << shift)) == 0) {
                litPath.addRect(
                  Rect.fromLTWH(
                    tx + sx * halfTile,
                    ty + sy * halfTile,
                    halfTile,
                    halfTile,
                  ).inflate(0.25),
                );
                hasLitTiles = true;
              }
            }
          }
        }
      }
    }
    if (hasLitTiles) {
      canvas.drawPath(litPath, _litTileCutoutPaint);
    }

    // 3. Smooth circular torch / night vision mask centered on the player's
    //    sub-tile pixel position, with a steep non-linear falloff near the edge.
    if (sightRange > 0) {
      final double radius = (sightRange + 0.75) * renderTileSize;

      _torchCutoutPaint.shader = const RadialGradient(
        colors: _torchFalloffColors,
        stops: _torchFalloffStops,
      ).createShader(Rect.fromCircle(center: center, radius: radius));

      canvas.drawCircle(center, radius, _torchCutoutPaint);
    }

    canvas.restore();
  }
}
