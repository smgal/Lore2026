import 'dart:io';
import 'package:image/image.dart';

void main() async {
  final path = 'assets/images/lore_sprite_32.bmp';
  final file = File(path);
  
  if (!file.existsSync()) {
    print("File not found");
    return;
  }

  final image = decodeImage(await file.readAsBytes())!;
  print("Image size: ${image.width}x${image.height}");
  
  int magentaCount = 0;
  int nearMagentaCount = 0;
  int otherCount = 0;

  for (final pixel in image) {
    final r = pixel.r;
    final g = pixel.g;
    final b = pixel.b;

    if (r == 255 && g == 0 && b == 255) {
      magentaCount++;
    } else if (r > 200 && b > 200 && g < 50) {
      // Check for fuzzy magenta
      nearMagentaCount++;
      // Print sample of fuzzy color
      if (nearMagentaCount < 5) {
        print("Found near-magenta: $r, $g, $b");
      }
    } else {
      otherCount++;
    }
  }

  print("Pure Magenta (255,0,255): $magentaCount");
  print("Near Magenta: $nearMagentaCount");
  print("Other Colors: $otherCount");
}
