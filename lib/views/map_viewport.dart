import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'package:lore_2026/game_components/party_avatar.dart';
import 'package:lore_2026/view_models/map_view_model.dart';
import 'package:lore_2026/game_components/camera_debug_component.dart';

class MapViewport extends StatelessWidget {
  final MapViewModel viewModel;
  final ValueNotifier<String> _debugInfoNotifier = ValueNotifier(
    "Initializing...",
  );

  MapViewport({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    // Viewport Size Logic:
    // We use FittedBox to automatically scale the internal 168x168 content
    // to fill the external 336x336 constraints provided by GameScreen.
    // This ensures robust scaling and positioning independence.
    return Stack(
      fit: StackFit.expand, // Force children to fill the 336x336 area
      children: [
        // Layer 1: Scaled Game World
        FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: 168,
            height: 168,
            child: Focus(
              autofocus: true,
              child: BonfireWidget(
                components: [
                  CameraDebugComponent(
                    onInfoUpdate: (info) {
                      _debugInfoNotifier.value = info;
                    },
                  ),
                ],
                playerControllers: [
                  Keyboard(
                    config: KeyboardConfig(
                      enableDiagonalInput: false,
                      directionalKeys: [KeyboardDirectionalKeys.arrows()],
                    ),
                  ),
                ],
                map: WorldMapByTiled(
                  WorldMapReader.fromAsset(viewModel.mapAsset),
                  forceTileSize: viewModel.forceTileSize,
                ),
                player: PartyAvatar(viewModel.party),
                cameraConfig: CameraConfig(
                  zoom: viewModel.cameraZoom,
                  moveOnlyMapArea: true,
                  speed: double.infinity, // Disable smoothing for pixel perfect
                  initPosition: viewModel.cameraInitPosition,
                ),
                backgroundColor: Colors.black,
              ),
            ),
          ),
        ),

        // Layer 2: UI Overlay (Unscaled, crisp text)
        // Positioned at bottom-left of the viewport.
        Positioned(
          bottom: 5,
          left: 5,
          child: ValueListenableBuilder<String>(
            valueListenable: _debugInfoNotifier,
            builder: (context, value, child) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Roboto',
                    fontSize: 14,
                    // Shadow removed as background provides contrast
                    decoration: TextDecoration.none,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
