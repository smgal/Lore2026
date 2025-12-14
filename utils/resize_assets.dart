import 'dart:io';
import 'package:image/image.dart';

void main() async {
  final files = ['assets/images/grass.png', 'assets/images/player.png'];

  for (var path in files) {
    var file = File(path);
    if (!file.existsSync()) {
      print('File not found: $path');
      continue;
    }

    // Read the image file
    final bytes = await file.readAsBytes();
    final image = decodeImage(bytes);

    if (image == null) {
      print('Failed to decode image: $path');
      continue;
    }

    // Resize the image to 32x32
    print('Resizing $path from ${image.width}x${image.height} to 32x32');
    final resized = copyResize(image, width: 32, height: 32, interpolation: Interpolation.nearest);

    // Save the resized image
    await file.writeAsBytes(encodePng(resized));
    print('Saved $path');
  }
}
