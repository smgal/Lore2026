import 'package:bonfire/bonfire.dart';
import 'package:lore_2026/game_components/party_avatar.dart';

class CameraDebugComponent extends GameComponent {
  final void Function(String) onInfoUpdate;

  CameraDebugComponent({required this.onInfoUpdate});

  @override
  void update(double dt) {
    super.update(dt);
    if (isRemoving) return;

    // BonfireCamera position is the center of the camera.
    final camPos = gameRef.camera.position;

    // Logic to find top-left of the camera VIEWPORT (what is visible)
    // The viewport size is gameRef.size.
    final viewportSize = gameRef.size;
    final topLeftX = camPos.x - (viewportSize.x / 2);
    final topLeftY = camPos.y - (viewportSize.y / 2);

    final player = gameRef.player;
    final double ts = PartyAvatar.tileSize;

    String playerText = 'Player: null';
    if (player is PartyAvatar) {
      final p = player;
      playerText =
          'PC_View(${(p.position.x / ts).toStringAsFixed(1)}, ${(p.position.y / ts).toStringAsFixed(1)})';
    }

    String text =
        'Cam(${(topLeftX / ts).toStringAsFixed(1)}, ${(topLeftY / ts).toStringAsFixed(1)}) '
        '$playerText';

    onInfoUpdate(text);
  }
}
