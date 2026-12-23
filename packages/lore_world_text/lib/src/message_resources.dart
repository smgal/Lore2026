/// 번역 리소스에서 문장 원형을 조회한 다음 동적 인자를 넣는다.
/// 독립적인 콘솔/시뮬레이터는 기본 한국어 원형을 그대로 사용할 수 있다.
abstract final class LoreMessages {
  static String Function(String id, String korean)? lookup;
  static String Function(String text)? argumentLookup;
  static bool Function()? koreanParticles;

  static bool get usesKoreanParticles => koreanParticles?.call() ?? true;

  /// Keep a user-entered name through argument formatting and the final
  /// source-string lookup. CM2 stores the identity even in Korean so later
  /// message captures in other languages preserve the name.
  static String literalName(String name, {bool preserveIdentity = false}) =>
      (!preserveIdentity && usesKoreanParticles) || name.isEmpty
          ? name
          : '\uFDD0$name\uFDD1';

  static String revealNames(String text) =>
      text.replaceAllMapped(_literalName, (match) => match[1]!);

  static final _literalName = RegExp(r'\uFDD0(.*?)\uFDD1', dotAll: true);

  static String argument(Object? value) {
    final text = '$value';
    return argumentLookup?.call(text) ?? text;
  }

  static String text(
    String id,
    String korean, [
    Map<String, Object?> arguments = const {},
  ]) {
    final template = lookup?.call(id, korean) ?? korean;
    return format(template, arguments);
  }

  static String format(
    String template,
    Map<String, Object?> arguments, {
    bool localizeArguments = true,
  }) {
    if (arguments.isEmpty) return template;
    return template.replaceAllMapped(_argument, (match) {
      final key = match[1]!;
      if (!arguments.containsKey(key)) return match[0]!;
      final value = localizeArguments
          ? argument(arguments[key])
          : '${arguments[key]}';
      final form = match[2];
      if (form == 'possessive') {
        final possessive = switch (value) {
          'He' || 'he' => 'his',
          'She' || 'she' => 'her',
          'It' || 'it' => 'its',
          'They' || 'they' => 'their',
          _ => "$value's",
        };
        return match.start == 0 && possessive.isNotEmpty
            ? possessive[0].toUpperCase() + possessive.substring(1)
            : possessive;
      }
      if (form == 'object') {
        return switch (value) {
          'He' || 'he' => 'him',
          'She' || 'she' => 'her',
          'They' || 'they' => 'them',
          'It' || 'it' => 'it',
          _ => value,
        };
      }
      if (form != null && form.startsWith('count:')) {
        final forms = form.split(':');
        final unit = num.tryParse('${arguments[key]}') == 1
            ? forms[1]
            : forms[2];
        return '$value $unit';
      }
      return value;
    });
  }

  static final _argument = RegExp(
    r'\{(arg\d+)(?::(possessive|object|count:[^{}:]+:[^{}:]+))?\}',
  );
}
