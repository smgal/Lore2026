import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:bonfire/bonfire.dart' show Flame;
import 'package:flutter/widgets.dart';

import '../../application/map_navigation.dart';
import '../../application/title_replay.dart';
import '../../domain/map/map_model.dart';
import '../../hd_config.dart';
import '../panels/map_tile_sprites.dart';

class TitleReplayView extends StatefulWidget {
  const TitleReplayView({super.key});

  @override
  State<TitleReplayView> createState() => _TitleReplayViewState();
}

class _TitleReplayViewState extends State<TitleReplayView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this);
  _ReplayPainter? _painter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final scenes = [...TitleReplayScene.scenes]..shuffle();
    for (final scene in scenes) {
      try {
        final bundle = await HDMapNavigation().loadByName(scene.mapName);
        if (!mounted) return;
        final map = bundle?.json;
        if (map == null) continue;
        final steps = scene.plan(map);
        if (steps.isEmpty) continue;
        final tiles = await MapTileSprites.load();
        final hero = await Flame.images.load('lore_sprite_transparent.png');
        if (!mounted) return;
        final duration = steps.fold(0, (ms, step) => ms + step.ms);
        _clock.repeat(period: Duration(milliseconds: duration));
        setState(
          () => _painter = _ReplayPainter(
            map,
            steps,
            tiles,
            hero,
            _clock,
            duration,
          ),
        );
        return;
      } catch (error) {
        debugPrint('Title replay ${scene.mapName}: $error');
        if (!mounted) return;
      }
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: ColoredBox(
        color: const Color(0xff000000),
        child: CustomPaint(painter: _painter),
      ),
    ),
  );
}

class _ReplayPainter extends CustomPainter {
  _ReplayPainter(
    this.map,
    this.steps,
    this.tiles,
    this.hero,
    this.clock,
    this.duration,
  ) : super(repaint: clock);
  final MapModel map;
  final List<ReplayStep> steps;
  final MapTileSprites tiles;
  final ui.Image hero;
  final Animation<double> clock;
  final int duration;

  @override
  void paint(Canvas canvas, Size size) {
    var ms = (clock.value * duration).floor() % duration;
    var index = 0;
    while (ms >= steps[index].ms) {
      ms -= steps[index++].ms;
    }
    final step = steps[index];
    final t = ms / step.ms;
    const tile = HDConfig.tileSize;
    final x = (step.from.x + (step.to.x - step.from.x) * t) * tile;
    final y = (step.from.y + (step.to.y - step.from.y) * t) * tile;
    final left = (x + tile / 2 - size.width / 2)
        .clamp(0.0, math.max(0.0, map.width * tile - size.width))
        .round();
    final top = (y + tile / 2 - size.height / 2)
        .clamp(0.0, math.max(0.0, map.height * tile - size.height))
        .round();
    canvas.save();
    canvas.translate(-left.toDouble(), -top.toDouble());
    for (var row = top ~/ tile; row < (top + size.height) / tile; row++) {
      for (var col = left ~/ tile; col < (left + size.width) / tile; col++) {
        tiles.renderCell(canvas, map, col, row, tile);
      }
    }
    canvas.drawImageRect(
      hero,
      Rect.fromLTWH(step.facing * 24.0, 0, 24, 24),
      Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), tile, tile),
      Paint()..filterQuality = FilterQuality.none,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ReplayPainter old) => old != this;
}
