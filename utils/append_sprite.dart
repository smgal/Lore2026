import 'dart:io';
import 'package:image/image.dart';

void main(List<String> args) async {
  if (args.isEmpty) {
    print('Usage: dart utils/append_sprite.dart <new_sprite_24x24_bmp>');
    return;
  }

  final newSpritePath = args[0];
  final mainSheetPath = 'assets/images/lore_sprite.bmp';

  final mainFile = File(mainSheetPath);
  final newFile = File(newSpritePath);

  if (!mainFile.existsSync() || !newFile.existsSync()) {
    print('Files not found.');
    return;
  }

  final mainImage = decodeBmp(await mainFile.readAsBytes());
  final newSprite = decodeBmp(await newFile.readAsBytes());

  if (mainImage == null || newSprite == null) {
    print('Failed to decode images.');
    return;
  }

  // Ensure new sprite is exactly 24x24
  if (newSprite.width != 24 || newSprite.height != 24) {
    print(
      'New sprite must be 24x24. Current: ${newSprite.width}x${newSprite.height}',
    );
    return;
  }

  // Create a new sheet with extended width
  final combined = Image(
    width: mainImage.width + 24,
    height: 24,
    numChannels: 4,
  );

  // 1. Copy old sheet
  compositeImage(combined, mainImage);

  // 2. Copy new sprite at the end
  compositeImage(combined, newSprite, dstX: mainImage.width);

  // Save back to BMP
  await mainFile.writeAsBytes(encodeBmp(combined));

  print('Successfully appended new sprite to $mainSheetPath');
  print('Total sprites: ${combined.width ~/ 24}');
}
