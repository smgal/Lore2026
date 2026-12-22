import 'package:bonfire/bonfire.dart';
import '../language_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../application/game_session.dart';
import '../../domain/map/map_model.dart';
import '../../domain/party/party.dart';
import '../../hd_config.dart';
import '../../hd_game_main.dart';
import '../host/flutter_ui_host.dart';
import 'battle_overlay.dart';
import 'player_sprite.dart';
import 'world_map_renderer.dart';

class HDMapViewport extends StatefulWidget {
  final MapModel mapModel;
  final HDParty party;

  const HDMapViewport({super.key, required this.mapModel, required this.party});

  @override
  State<HDMapViewport> createState() => _HDMapViewportState();
}

class _HDMapViewportState extends State<HDMapViewport> {
  late HDWorldMap _worldMap;
  late HDPlayerSprite _player;

  @override
  void initState() {
    super.initState();
    _worldMap = HDWorldMap(widget.mapModel);
    _player = HDPlayerSprite(widget.party);
  }

  @override
  void didUpdateWidget(HDMapViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the map object changed, we need a full refresh.
    // However, the ValueKey in main.dart should handle this by creating a new State.
    // If we are here, mapModel is likely the same, but tileOverrides or Party might have changed.
    // The internal Flame loop will pick up these changes automatically.
  }

  @override
  Widget build(BuildContext context) {
    _worldMap.reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Stack(
      children: [
        BonfireWidget(
          map: _worldMap,
          player: _player,
          playerControllers: [
            Keyboard(
              config: KeyboardConfig(
                enableDiagonalInput: false,
                directionalKeys: [KeyboardDirectionalKeys.arrows()],
              ),
            ),
          ],
          cameraConfig: CameraConfig(
            moveOnlyMapArea: false,
            startFollowPlayer: false,
            initPosition: Vector2(
              widget.party.x * HDConfig.tileSize + HDConfig.tileSize / 2,
              widget.party.y * HDConfig.tileSize + HDConfig.tileSize / 2,
            ),
            zoom: 1.0,
            speed: 1000.0,
            angle: 0,
          ),
          autofocus: true,
          backgroundColor: Colors.black,
          onReady: (game) {
            HDFlutterUiHost().attachBonfireGame(game);
          },
        ),
        const HDBattleOverlay(),
        if (HDGameSession().farSight != null)
          Positioned(
            top: 4,
            right: 4,
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: Colors.black87,
                foregroundColor: Colors.white,
              ),
              onPressed: () =>
                  HDGameMain().processKey(LogicalKeyboardKey.escape),
              child: const HDText('천리안 닫기'),
            ),
          ),
      ],
    );
  }
}
