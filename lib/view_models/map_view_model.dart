import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'package:lore_2026/data/player_party.dart';
import 'package:lore_2026/data/types.dart';

class MapViewModel extends ChangeNotifier {
  // Configuration Data
  // Configuration Data
  final String mapAsset = 'map.json';
  final Vector2 forceTileSize = Vector2(24, 24);

  // Data Model
  final PlayerParty party = PlayerParty(pos: Pos(10, 10));

  final double cameraZoom = 1.0;

  // Calculated Properties
  Vector2 get playerStartPixelPosition =>
      Vector2(party.pos.x * forceTileSize.x, party.pos.y * forceTileSize.y);

  Vector2 get cameraInitPosition => Vector2(
    playerStartPixelPosition.x + forceTileSize.x / 2, // Center X
    playerStartPixelPosition.y + forceTileSize.y / 2, // Center Y
  );

  // Future state logic (loading maps, switching levels) can go here
}
