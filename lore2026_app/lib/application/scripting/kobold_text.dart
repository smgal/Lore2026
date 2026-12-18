// LoreKobold.ttf의 rlig 합자 순서는 초성 + 중성 (+ 종성).
const _initial = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _final = 'ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';
// 호환 자모의 자음 뒤에 모음이 이어지면 다음 음절의 초성으로 남긴다.
final _tokens = RegExp(
  '([$_initial])([ㅏ-ㅣ])([$_final](?![ㅏ-ㅣ]))?'
  r'|@[@0-9A-Ga-g]|[가-힣ㄱ-ㅣᄀ-하-ᅵᆨ-ᇂ0-9]',
);

String encodeKobold(String text) => text.replaceAllMapped(_tokens, (match) {
  final token = match[0]!;
  if (token.startsWith('@')) return token;
  if (match[1] != null) {
    return String.fromCharCodes([
      0xe500 + _initial.indexOf(match[1]!),
      0xe520 + match[2]!.codeUnitAt(0) - 0x314f,
      if (match[3] != null) 0xe540 + _final.indexOf(match[3]!),
    ]);
  }
  final code = token.codeUnitAt(0);
  if (code >= 0xac00) {
    final n = code - 0xac00;
    return String.fromCharCodes([
      0xe500 + n ~/ 588,
      0xe520 + n ~/ 28 % 21,
      if (n % 28 != 0) 0xe53f + n % 28,
    ]);
  }
  if (code < 0x40) return String.fromCharCode(0xe560 + code - 0x30);
  if (code <= 0x1112) return String.fromCharCode(0xe500 + code - 0x1100);
  if (code <= 0x1175) return String.fromCharCode(0xe520 + code - 0x1161);
  if (code <= 0x11c2) return String.fromCharCode(0xe540 + code - 0x11a8);
  if (code >= 0x314f) return String.fromCharCode(0xe520 + code - 0x314f);
  final i = _initial.indexOf(token);
  return String.fromCharCode(
    i < 0 ? 0xe540 + _final.indexOf(token) : 0xe500 + i,
  );
});
