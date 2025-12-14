import 'dart:io';
import 'package:image/image.dart';

void main() async {
  final path = 'assets/images/lore_sprite.bmp';
  var file = File(path);
  if (!file.existsSync()) {
    print('File not found: $path');
    return;
  }

  final bytes = await file.readAsBytes();
  final image = decodeImage(bytes);

  if (image == null) {
    print('Failed to decode image: $path');
    return;
  }

  print('WIDTH:${image.width}');
  print('HEIGHT:${image.height}');
}
