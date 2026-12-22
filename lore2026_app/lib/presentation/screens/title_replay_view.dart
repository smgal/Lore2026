import 'dart:math' as math;
import '../language_text.dart';
import 'dart:ui' as ui;

import 'package:bonfire/bonfire.dart' show Flame;
import 'package:flutter/widgets.dart';

import '../../application/map_navigation.dart';
import '../../application/title_replay.dart';
import '../../domain/map/map_model.dart';
import '../../hd_config.dart';
import '../panels/map_tile_sprites.dart';

const _loopsPerScene = 5;
const _fadeMs = 220;
const _captionMs = 2000;

class TitleReplayView extends StatefulWidget {
  const TitleReplayView({
    super.key,
    this.showLocation = HDConfig.showTitleReplayLocations,
  });

  final bool showLocation;

  @override
  State<TitleReplayView> createState() => _TitleReplayViewState();
}

class _TitleReplayViewState extends State<TitleReplayView>
    with SingleTickerProviderStateMixin {
  final _captionVisible = ValueNotifier(false);
  late final AnimationController _clock;
  _ReplayPainter? _painter;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      animationBehavior: AnimationBehavior.preserve,
    )..addListener(_updateCaptionVisibility);
    _playScenes();
  }

  Future<void> _playScenes() async {
    final rotation = TitleReplayRotation(TitleReplayScene.scenes);
    MapTileSprites? tiles;
    ui.Image? hero;
    try {
      while (mounted) {
        final scene = rotation.pickNext();
        if (scene == null) return;
        final route = await _loadRoute(scene);
        if (!mounted) return;
        if (route == null) {
          rotation.removeUnavailable(scene);
          continue;
        }

        final sceneTiles = tiles ??= await MapTileSprites.load();
        final sceneHero = hero ??= await Flame.images.load(
          'lore_sprite_transparent.png',
        );
        if (!mounted) return;
        final (map, steps) = route;
        final loopMs = steps.fold(0, (ms, step) => ms + step.ms);
        _clock.reset();
        setState(
          () => _painter = _ReplayPainter(
            scene,
            map,
            steps,
            sceneTiles,
            sceneHero,
            _clock,
            loopMs,
          ),
        );
        rotation.recordPlayed(scene);
        _clock.duration = Duration(milliseconds: loopMs * _loopsPerScene);
        await _clock.forward().orCancel;
      }
    } on TickerCanceled {
      // The title screen was closed while the scene was playing.
    } catch (error) {
      debugPrint('Title replay: $error');
    }
  }

  Future<(MapModel, List<ReplayStep>)?> _loadRoute(
    TitleReplayScene scene,
  ) async {
    try {
      final bundle = await HDMapNavigation().loadByName(scene.mapName);
      final map = bundle?.json;
      if (map == null || !mounted) return null;
      final steps = scene.plan(map);
      return steps.isEmpty ? null : (map, steps);
    } catch (error) {
      debugPrint('Title replay ${scene.mapName}: $error');
      return null;
    }
  }

  void _updateCaptionVisibility() {
    final elapsed = _painter?.elapsedMs ?? 0;
    _captionVisible.value =
        elapsed >= _fadeMs && elapsed < _fadeMs + _captionMs;
  }

  @override
  void dispose() {
    _clock.dispose();
    _captionVisible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = _painter;
    return RepaintBoundary(
      child: ClipRect(
        child: ColoredBox(
          color: const Color(0xff000000),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: painter),
              if (widget.showLocation && painter != null)
                ValueListenableBuilder<bool>(
                  valueListenable: _captionVisible,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ColoredBox(
                        color: const Color(0xd9000000),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: HDText(
                            painter.scene.label,
                            style: const TextStyle(
                              fontFamily: 'DungGeunMo',
                              fontSize: 14,
                              color: Color(0xffffffff),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  builder: (_, visible, child) =>
                      visible ? child! : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplayPainter extends CustomPainter {
  _ReplayPainter(
    this.scene,
    this.map,
    this.steps,
    this.tiles,
    this.hero,
    this.clock,
    this.loopMs,
  ) : super(repaint: clock);
  final TitleReplayScene scene;
  final MapModel map;
  final List<ReplayStep> steps;
  final MapTileSprites tiles;
  final ui.Image hero;
  final Animation<double> clock;
  final int loopMs;

  int get totalMs => loopMs * _loopsPerScene;
  int get elapsedMs => (clock.value * totalMs).floor();

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = elapsedMs;
    var ms = math.min(elapsed, totalMs - 1) % loopMs;
    var index = 0;
    while (ms >= steps[index].ms) {
      ms -= steps[index++].ms;
    }
    final step = steps[index];
    final t = ms / step.ms;
    const tile = HDConfig.tileSize;
    final x = (step.from.x + (step.to.x - step.from.x) * t) * tile;
    final y = (step.from.y + (step.to.y - step.from.y) * t) * tile;
    final left = (x + (scene.cameraOffset.x + .5) * tile - size.width / 2)
        .clamp(0.0, math.max(0.0, map.width * tile - size.width))
        .round();
    final top = (y + (scene.cameraOffset.y + .5) * tile - size.height / 2)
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

    final fade = 1 - math.min(elapsed, totalMs - elapsed) / _fadeMs;
    if (fade > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xff000000).withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_ReplayPainter old) => old != this;
}
