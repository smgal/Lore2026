import 'hangul_script.dart';

// 콘솔은 공백에서 줄을 잘라 별도로 그린다. 단어마다 방향을 닫고
// 숫자나 영문만 있는 단어도 RLM으로 이웃 트롤어와 같은 방향으로 묶는다.
final _word = RegExp(r'\S+');
final _ltr = RegExp(
  '$cm2ColorToken|'
  r'[A-Za-z0-9]+(?:[.,:/-][A-Za-z0-9]+)*',
);

String encodeTroll(String text) {
  if (text.trim().isEmpty) return text;
  // 두 태그 사이의 구두점이 RTL 영역에 합쳐지지 않도록 경계를 둔다.
  final result = text.replaceAllMapped(_word, (word) {
    final body = word[0]!.splitMapJoin(
      _ltr,
      onMatch: (m) => m[0]!.startsWith('@')
          ? m[0]!
          : '\u202d${encodeHangulScript(m[0]!, 0xe600)}\u202c',
      onNonMatch: (s) => encodeHangulScript(s, 0xe600),
    );
    return '\u200f\u202e$body\u202c\u200f';
  });
  return '\u200e$result\u200e';
}
