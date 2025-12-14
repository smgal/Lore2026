import 'dart:io';
import 'package:image/image.dart';

void main() async {
  final inputPath = 'assets/images/lore_sprite.bmp';
  final outputPath = 'assets/images/lore_sprite_transparent.png';
  
  var file = File(inputPath);
  if (!file.existsSync()) {
    print('File not found: $inputPath');
    return;
  }

  // Read the image file
  final bytes = await file.readAsBytes();
  final image = decodeImage(bytes);

  if (image == null) {
    print('Failed to decode image: $inputPath');
    return;
  }

  print('Processing ${image.width}x${image.height} image...');

  // Ensure we are working with a consistent format (uint8, 4 channels)
  final rgbaImage = image.convert(format: Format.uint8, numChannels: 4);
  final newImage = Image(width: rgbaImage.width, height: rgbaImage.height, numChannels: 4);

  // Iterate over pixels
  for (var y = 0; y < rgbaImage.height; y++) {
    for (var x = 0; x < rgbaImage.width; x++) {
      final pixel = rgbaImage.getPixel(x, y);
      
      // Strict check for Magenta (R:255, G:0, B:255)
      // Using .r, .g, .b accessors which return num.
      if (pixel.r == 255 && pixel.g == 0 && pixel.b == 255) {
        newImage.setPixel(x, y, newImage.getColor(0, 0, 0, 0)); // Transparent
      } else {
        newImage.setPixel(x, y, pixel);
      }
    }
  }

  // Save as PNG
  final outFile = File(outputPath);
  await outFile.writeAsBytes(encodePng(newImage));
  print('Saved with transparency to $outputPath');
}
