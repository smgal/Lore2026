import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/game_session_context.dart';
import 'views/title_screen.dart';
import 'views/menu_screen.dart';
import 'game_screen.dart';
import 'views/map_viewport.dart';
import 'view_models/map_view_model.dart';
import 'package:window_manager/window_manager.dart';

enum GameState { title, menu, playing }

class GameStateManager extends StatefulWidget {
  const GameStateManager({super.key});

  @override
  State<GameStateManager> createState() => _GameStateManagerState();
}

class _GameStateManagerState extends State<GameStateManager> {
  GameState _currentState = GameState.title;
  GameSessionContext? _currentSessionContext;

  // ViewModels can be kept alive here or re-created.
  // For 'Quit' and restart, re-creating might be safer to ensure clean state.
  MapViewModel? _mapViewModel;

  void _goToTitle() {
    setState(() {
      _currentState = GameState.title;
      _currentSessionContext = null;
      _mapViewModel = null; // Cleanup
    });
  }

  void _goToMenu() {
    setState(() {
      _currentState = GameState.menu;
    });
  }

  void _startGame(GameSessionContext context) {
    print("Starting Game with Context: $context");
    // Initialize Game ViewModel/State here based on context

    // TODO: use context to load specific data
    _mapViewModel = MapViewModel();

    setState(() {
      _currentSessionContext = context;
      _currentState = GameState.playing;
    });
  }

  void _quitGame() {
    // Logic to save game could go here
    _goToTitle();
  }

  void _exitApp() {
    SystemNavigator.pop(); // Basic Android exit
    // For Windows Integration
    try {
      windowManager.close();
    } catch (e) {
      print("Window Close Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Global background
      body: _buildCurrentScreen(),
    );
  }

  Widget _buildCurrentScreen() {
    switch (_currentState) {
      case GameState.title:
        return TitleScreen(onStart: _goToMenu);
      case GameState.menu:
        return MenuScreen(
          onNewGame: () => _startGame(const GameSessionContext.newGame()),
          onLoadGame: () => _startGame(
            const GameSessionContext.load("slot_1"),
          ), // TODO: Select slot
          onBack: _goToTitle,
          onExit: _exitApp,
        );
      case GameState.playing:
        // Ensure ViewModel exists
        // Should not happen if _startGame logic is correct
        _mapViewModel ??= MapViewModel();

        return GameScreen(
          mapWidget: MapViewport(viewModel: _mapViewModel!),
          sessionContext: _currentSessionContext!,
          onQuit: _quitGame,
        );
    }
  }
}
