import 'hangul_script.dart';

// LoreKobold.ttf의 rlig 합자 순서는 초성 + 중성 (+ 종성).
String encodeKobold(String text) => encodeHangulScript(text, 0xe500);
