import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/game_session_context.dart';

class GameScreen extends StatefulWidget {
  final Widget mapWidget;
  final GameSessionContext sessionContext;
  final VoidCallback onQuit;

  const GameScreen({
    super.key,
    required this.mapWidget,
    required this.sessionContext,
    required this.onQuit,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  // Initial viewport position
  double _left = 30.0;
  double _top = 30.0;

  @override
  void initState() {
    super.initState();
    ServicesBinding.instance.keyboard.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    ServicesBinding.instance.keyboard.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      bool handled = true;
      setState(() {
        if (event.logicalKey == LogicalKeyboardKey.numpad8) {
          _top = (_top - 1).roundToDouble();
        } else if (event.logicalKey == LogicalKeyboardKey.numpad2) {
          _top = (_top + 1).roundToDouble();
        } else if (event.logicalKey == LogicalKeyboardKey.numpad4) {
          _left = (_left - 1).roundToDouble();
        } else if (event.logicalKey == LogicalKeyboardKey.numpad6) {
          _left = (_left + 1).roundToDouble();
        } else {
          handled = false;
        }
      });
      return handled;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Role: Background color
      body: Stack(
        children: [
          // Layer 0: Background
          Container(color: Colors.black),

          // Layer 1: Map Viewport (Dynamic Position)
          Positioned(
            left: _left,
            top: _top,
            width: 336, // 7 tiles * 24px * 2.0 zoom
            height: 336,
            child: ClipRect(child: widget.mapWidget),
          ),

          // Layer 2: UI Overlay (Data display & Controls)
          Positioned(
            right: 20,
            top: 20,
            width: 200,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  color: Colors.black54,
                  child: Text(
                    widget.sessionContext.isNewGame
                        ? "MODE: NEW GAME"
                        : "MODE: LOAD GAME",
                    style: const TextStyle(
                      color: Colors.greenAccent,
                      fontFamily: 'Courier',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red[900],
                  ),
                  onPressed: widget.onQuit,
                  child: const Text(
                    "QUIT GAME",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),

          // Layer 3: Debug Info
          Positioned(
            bottom: 10,
            right: 10,
            child: Text(
              'Viewport: (${_left.toStringAsFixed(0)}, ${_top.toStringAsFixed(0)})',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
