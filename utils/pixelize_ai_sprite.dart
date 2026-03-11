import 'dart:io';
import 'package:image/image.dart';

void main(List<String> args) async {
  if (args.length < 2) {
    print(
      'Usage: dart utils/pixelize_ai_sprite.dart <input_path> <output_path>',
    );
    return;
  }

  final inputPath = args[0];
  final outputPath = args[1];

  var file = File(inputPath);
  if (!file.existsSync()) {
    print('File not found: $inputPath');
    return;
  }

  // Read the image file (could be PNG, JPG from AI)
  final bytes = await file.readAsBytes();
  final image = decodeImage(bytes);

  if (image == null) {
    print('Failed to decode image: $inputPath');
    return;
  }

  print('Original size: ${image.width}x${image.height}');

  // 1. Resize to target 24x24 using Nearest Neighbor to preserve pixel art
  final resized = copyResize(
    image,
    width: 24,
    height: 24,
    interpolation: Interpolation.nearest,
  );

  // 2. Normalize colors (ensure the background is exactly #FF00FF)
  // We assume the background is roughly magenta or a specific corner pixel
  final normalized = Image(width: 24, height: 24, numChannels: 4);

  // Strategy: Treat the top-left pixel as the background color to replace with Magenta
  final bgPixel = resized.getPixel(0, 0);

  for (var y = 0; y < resized.height; y++) {
    for (var x = 0; x < resized.width; x++) {
      final pixel = resized.getPixel(x, y);

      // If the pixel is very similar to the source background, or if we want to be safe,
      // let's just make sure anything that should be transparent is pure magenta.
      // For AI generated images, we might look for very bright pink-ish colors.
      bool isBackground = (pixel.r > 200 && pixel.g < 50 && pixel.b > 200);

      if (isBackground) {
        normalized.setPixel(x, y, ColorRgba8(255, 0, 255, 255)); // Pure Magenta
      } else {
        normalized.setPixel(x, y, pixel);
      }
    }
  }

  // 3. Save as BMP (to match lore_sprite.bmp format)
  final outFile = File(outputPath);
  await outFile.writeAsBytes(encodeBmp(normalized));

  print('Successfully pixelized and saved to $outputPath');
  print(
    'Now you can run: dart utils/make_transparent.dart to generate the game-ready PNG.',
  );
}
