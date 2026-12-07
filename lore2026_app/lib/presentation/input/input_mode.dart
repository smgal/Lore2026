import 'package:flutter/services.dart';

enum HDInputMode { map, dialogue, menu, window }

bool isModifierKey(LogicalKeyboardKey key) => const [
  LogicalKeyboardKey.shiftLeft,
  LogicalKeyboardKey.shiftRight,
  LogicalKeyboardKey.controlLeft,
  LogicalKeyboardKey.controlRight,
  LogicalKeyboardKey.altLeft,
  LogicalKeyboardKey.altRight,
  LogicalKeyboardKey.metaLeft,
  LogicalKeyboardKey.metaRight,
].contains(key);
