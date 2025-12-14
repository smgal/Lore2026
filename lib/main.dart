import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'game_screen.dart';
import 'package:window_manager/window_manager.dart';
import 'view_models/map_view_model.dart';
import 'views/map_viewport.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();

  // Window Manager setup for Windows/Desktop
  try {
    await windowManager.ensureInitialized();
    WindowOptions windowOptions = const WindowOptions(
      size: Size(800, 600), // Fixed client area size (adjustable)
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.normal,
    );

    // Wait for window to be ready, then show and focus
    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
      await windowManager.setResizable(false); // Fix window size
    });
  } catch (e) {
    // Ignore error on non-desktop platforms or if plugin fails
    print("Window manager init failed: $e");
  }

  await Flame.images.loadAll(['lore_sprite_transparent.png', 'lore_tile.bmp']);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Lore 2026',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const Game(),
    );
  }
}

class Game extends StatefulWidget {
  const Game({super.key});

  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  // ViewModel instance could be provided via Provider/Riverpod later
  final MapViewModel _mapViewModel = MapViewModel();

  @override
  Widget build(BuildContext context) {
    return GameScreen(mapWidget: MapViewport(viewModel: _mapViewModel));
  }
}
