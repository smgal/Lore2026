const hangulInitials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _medials = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
const _finals = 'ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';
const cm2ColorToken = r'@[@0-9A-Ga-g]';

// 호환 자모 뒤에 모음이 이어지면 그 자음은 다음 음절의 초성이다.
final _tokens = RegExp(
  '([$hangulInitials])([ㅏ-ㅣ])([$_finals](?![ㅏ-ㅣ]))?'
  '|$cm2ColorToken|[가-힣ㄱ-ㅣᄀ-하-ᅵᆨ-ᇂ0-9]',
);

/// 기본 글꼴은 초성·중성·종성별 영역을 사용한다.
/// 오크는 같은 자음을 초성과 종성에 함께 쓰고 복합 자모를 풀어 쓴다.
String encodeHangulScript(
  String text,
  int base, {
  int digitOffset = 0x60,
  String Function(String)? encodeJamo,
}) {
  String letter(String table, int offset, int index) =>
      encodeJamo?.call(table[index]) ??
      String.fromCharCode(base + offset + index);
  String initial(int i) => letter(hangulInitials, 0, i);
  String medial(int i) => letter(_medials, 0x20, i);
  String tail(int i) => letter(_finals, 0x40, i);
  String syllable(int first, int vowel, int last) =>
      initial(first) + medial(vowel) + (last < 0 ? '' : tail(last));

  return text.replaceAllMapped(_tokens, (match) {
    final token = match[0]!;
    if (token.startsWith('@')) return token;
    if (match[1] != null) {
      return syllable(
        hangulInitials.indexOf(match[1]!),
        _medials.indexOf(match[2]!),
        match[3] == null ? -1 : _finals.indexOf(match[3]!),
      );
    }
    final code = token.codeUnitAt(0);
    if (code >= 0xac00) {
      final n = code - 0xac00;
      return syllable(n ~/ 588, n ~/ 28 % 21, n % 28 - 1);
    }
    if (code <= 0x39) {
      return String.fromCharCode(base + digitOffset + code - 0x30);
    }
    if (code <= 0x1112) return initial(code - 0x1100);
    if (code <= 0x1175) return medial(code - 0x1161);
    if (code <= 0x11c2) return tail(code - 0x11a8);
    if (code >= 0x314f) return medial(code - 0x314f);
    final i = hangulInitials.indexOf(token);
    return i < 0 ? tail(_finals.indexOf(token)) : initial(i);
  });
}
