import 'package:flutter/material.dart';

class MenuScreen extends StatelessWidget {
  final VoidCallback onNewGame;
  final VoidCallback onLoadGame;
  final VoidCallback onBack;
  final VoidCallback onExit;

  const MenuScreen({
    super.key,
    required this.onNewGame,
    required this.onLoadGame,
    required this.onBack,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white, width: 2),
          color: Colors.black87,
        ),
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "GAME MENU",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontFamily: 'Courier',
              ),
            ),
            const SizedBox(height: 40),
            _MenuButton(label: "NEW GAME", onPressed: onNewGame),
            const SizedBox(height: 20),
            _MenuButton(label: "LOAD GAME", onPressed: onLoadGame),
            const SizedBox(height: 40),
            _MenuButton(label: "EXIT TO DESKTOP", onPressed: onExit),
            const SizedBox(height: 20),
            TextButton(
              onPressed: onBack,
              child: const Text(
                "< BACK TO TITLE",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _MenuButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blueGrey[900],
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 20),
        shape: const RoundedRectangleBorder(), // Retro boxy feel
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: const TextStyle(fontFamily: 'Courier', fontSize: 18),
      ),
    );
  }
}
