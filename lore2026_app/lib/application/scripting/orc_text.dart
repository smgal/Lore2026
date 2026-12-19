import 'hangul_script.dart';

/// LoreOrc.ttf의 낱글자 순서.
const _letters = '$hangulInitialsㅏㅑㅓㅕㅣㅐㅒㅔㅖㅗㅛㅜㅠㅡ';
const _pairs = {
  'ㅘ': 'ㅗㅏ',
  'ㅙ': 'ㅗㅐ',
  'ㅚ': 'ㅗㅣ',
  'ㅝ': 'ㅜㅓ',
  'ㅞ': 'ㅜㅔ',
  'ㅟ': 'ㅜㅣ',
  'ㅢ': 'ㅡㅣ',
  'ㄳ': 'ㄱㅅ',
  'ㄵ': 'ㄴㅈ',
  'ㄶ': 'ㄴㅎ',
  'ㄺ': 'ㄹㄱ',
  'ㄻ': 'ㄹㅁ',
  'ㄼ': 'ㄹㅂ',
  'ㄽ': 'ㄹㅅ',
  'ㄾ': 'ㄹㅌ',
  'ㄿ': 'ㄹㅍ',
  'ㅀ': 'ㄹㅎ',
  'ㅄ': 'ㅂㅅ',
};

String encodeOrc(String text) =>
    encodeHangulScript(text, 0xe400, digitOffset: 0x30, encodeJamo: _letter);

String _letter(String jamo) {
  final pair = _pairs[jamo];
  if (pair != null) return _letter(pair[0]) + _letter(pair[1]);
  return String.fromCharCode(0xe400 + _letters.indexOf(jamo));
}
