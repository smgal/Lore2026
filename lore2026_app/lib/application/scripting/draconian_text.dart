import 'hangul_script.dart';

// LoreDraconian.ttf U+E770부터의 순서. CM2 색상 태그는 보존한다.
const _marks = r"""!?.,:;~()[]{}-+=/\#*&%$<>"'`^_|@…·“”‘’「」『』—。、！？""";
final _tokens = RegExp(
  [cm2ColorToken, ..._marks.split('').map(RegExp.escape)].join('|'),
);

/// rlig가 초성에 모음을 얹고 받침을 풀어 앞뒤를 잇는다.
String encodeDraconian(String text) =>
    encodeHangulScript(text, 0xe700).replaceAllMapped(_tokens, (match) {
      final token = match[0]!;
      if (token.length > 1) return token;
      return String.fromCharCode(0xe770 + _marks.indexOf(token));
    });
