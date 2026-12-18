/// LoreOrc.ttf의 낱글자 순서. 받침이 없는 음절은 끝에 아무것도 붙이지 않는다.
const _initial = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _medial = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
const _final = 'ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';
const _letters = '$_initialㅏㅑㅓㅕㅣㅐㅒㅔㅖㅗㅛㅜㅠㅡ';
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

// 색상 표기(@1, @@ 등)의 숫자는 그대로 둔다.
final _tokens = RegExp(r'@[@0-9A-Ga-g]|[가-힣ㄱ-ㅣᄀ-하-ᅵᆨ-ᇂ0-9]');

String encodeOrc(String text) => text.replaceAllMapped(_tokens, (match) {
  final token = match[0]!;
  final code = token.codeUnitAt(0);
  if (token.startsWith('@')) return token;
  if (code >= 0x30 && code <= 0x39) {
    return String.fromCharCode(0xe430 + code - 0x30);
  }
  if (code >= 0xac00) {
    final n = code - 0xac00;
    final tail = n % 28;
    return _letter(_initial[n ~/ 588]) +
        _letter(_medial[n ~/ 28 % 21]) +
        (tail == 0 ? '' : _letter(_final[tail - 1]));
  }
  if (code < 0x1113) return _letter(_initial[code - 0x1100]);
  if (code < 0x1176) return _letter(_medial[code - 0x1161]);
  if (code < 0x11c3) return _letter(_final[code - 0x11a8]);
  return _letter(token);
});

String _letter(String jamo) {
  final pair = _pairs[jamo];
  if (pair != null) return _letter(pair[0]) + _letter(pair[1]);
  return String.fromCharCode(0xe400 + _letters.indexOf(jamo));
}
