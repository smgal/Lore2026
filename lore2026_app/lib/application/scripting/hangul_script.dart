const _initial = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _final = 'ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';
// 호환 자모의 자음 뒤에 모음이 이어지면 다음 음절의 초성으로 남긴다.
final _tokens = RegExp(
  '([$_initial])([ㅏ-ㅣ])([$_final](?![ㅏ-ㅣ]))?'
  r'|@[@0-9A-Ga-g]|[가-힣ㄱ-ㅣᄀ-하-ᅵᆨ-ᇂ0-9]',
);

String encodeHangulScript(String text, int base) => text.replaceAllMapped(
  _tokens,
  (match) {
    final token = match[0]!;
    if (token.startsWith('@')) return token;
    if (match[1] != null) {
      return String.fromCharCodes([
        base + _initial.indexOf(match[1]!),
        base + 0x20 + match[2]!.codeUnitAt(0) - 0x314f,
        if (match[3] != null) base + 0x40 + _final.indexOf(match[3]!),
      ]);
    }
    final code = token.codeUnitAt(0);
    if (code >= 0xac00) {
      final n = code - 0xac00;
      return String.fromCharCodes([
        base + n ~/ 588,
        base + 0x20 + n ~/ 28 % 21,
        if (n % 28 != 0) base + 0x3f + n % 28,
      ]);
    }
    if (code < 0x40) return String.fromCharCode(base + 0x60 + code - 0x30);
    if (code <= 0x1112) return String.fromCharCode(base + code - 0x1100);
    if (code <= 0x1175) return String.fromCharCode(base + 0x20 + code - 0x1161);
    if (code <= 0x11c2) return String.fromCharCode(base + 0x40 + code - 0x11a8);
    if (code >= 0x314f) return String.fromCharCode(base + 0x20 + code - 0x314f);
    final i = _initial.indexOf(token);
    return String.fromCharCode(
      i < 0 ? base + 0x40 + _final.indexOf(token) : base + i,
    );
  },
);
