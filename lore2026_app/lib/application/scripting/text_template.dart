import 'package:cm2_script/cm2_script.dart'
    show cm2TemplateSlot, cm2LanguageTag;
import 'package:lore_world_text/lore_world_text.dart'
    show koreanParticle, LoreMessages;

/// 화자 이름을 하늘색으로 표시하고 바로 뒤에 콜론을 붙인다.
String formatSpeech(String speaker, String text) =>
    speaker.isEmpty ? text : '@B$speaker@@: $text';

enum ScriptLanguage {
  orc('ORC'),
  troll('TROLL'),
  kobold('KOBOLD'),
  draconian('DRACO');

  const ScriptLanguage(this.flagPrefix);
  final String flagPrefix;
}

/// 스크립트 글 안의 `{...}` 를 풀어 쓴다.
///
/// | 쓰기 | 나오는 것 |
/// |---|---|
/// | `{주인공}` · `{1}` | 1번 대원 이름 |
/// | `{3}` | 3번 자리 대원 이름 |
/// | `{주인공:은/는}` | 이름 + 받침에 맞는 조사 |
/// | `{$temp}` · `{$temp:을/를}` | cm2 변수의 값 (+ 조사) |
/// | `{orc:글:비문}` · `{tro:말:대사}` | 습득했거나 전용 글꼴이 없으면 원문 |
///
/// 기획서의 대사 원고가 `{주인공}{은/는}` 으로 적혀 있어서, 옮기는 사람이
/// 문장을 `JoinString` 으로 쪼개지 않아도 되게 한 것이다.
///
/// **모르는 꼴은 그대로 둔다.** `{s}` 처럼 원고에 남아 있던 자리표가 조용히
/// 빈 글자가 되면 빠진 줄을 찾을 수 없다.
String expandTemplate(
  String text, {
  required String Function(int seat) nameOf,
  required Object? Function(String name) variable,
  String Function(Object value, bool original)? variableText,
  required bool Function(String flag) hasFlag,
  Map<ScriptLanguage, String Function(String)> encoders = const {},
  String? originalText,
  bool koreanParticles = true,
  String Function(String)? translate,
  String Function(String)? formatOriginal,
}) {
  if (!text.contains('{')) return text;
  String expandSlots(String part, {bool original = false}) =>
      part.replaceAllMapped(cm2TemplateSlot, (m) {
        final key = m[1]!;
        final particle = m[2];
        String? value;
        if (key == '주인공') {
          value = nameOf(1);
        } else if (key.startsWith(r'$')) {
          final v = variable(key.substring(1));
          if (v != null) {
            value = variableText?.call(v, original) ?? v.toString();
          }
        } else {
          final seat = int.tryParse(key);
          if (seat != null && seat >= 1 && seat <= 6) value = nameOf(seat);
        }
        if (value == null) return m[0]!;
        if (original) value = LoreMessages.revealNames(value);
        if (!original && translate != null) value = translate(value);
        return particle == null || (!koreanParticles && !original)
            ? value
            : '$value${koreanParticle(value, particle)}';
      });

  // The script alphabet encodes the authored Korean pronunciation, even
  // when the player has selected a different display language.
  final remainingTags = cm2LanguageTag
      .allMatches(originalText ?? text)
      .toList();

  // 대본에 적힌 태그만 해석한다. 이름이나 변수 값에 들어 있는 괄호는 데이터다.
  return text.splitMapJoin(
    cm2LanguageTag,
    onNonMatch: (part) => expandSlots(part),
    onMatch: (m) {
      final language = switch (m[1]) {
        'orc' => ScriptLanguage.orc,
        'kob' || 'kobold' => ScriptLanguage.kobold,
        'tro' || 'troll' => ScriptLanguage.troll,
        'dra' || 'draconian' => ScriptLanguage.draconian,
        _ => throw StateError('Unknown language: ${m[1]}'),
      };
      final kind = m[2] == '글' || m[2] == 'script' ? 'SCRIPT' : 'SPEECH';
      final index = remainingTags.indexWhere(
        (tag) => tag[1] == m[1] && tag[2] == m[2],
      );
      final original = index < 0 ? m[3]! : remainingTags.removeAt(index)[3]!;
      final source = expandSlots(m[3]!);
      if (hasFlag('${language.flagPrefix}_$kind')) return source;
      // 전용 글꼴과 함께 등록한 변환기만 사용한다.
      final unread = expandSlots(original, original: true);
      return encoders[language]?.call(formatOriginal?.call(unread) ?? unread) ??
          source;
    },
  );
}
