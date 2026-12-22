/// 번역 리소스에서 문장 원형을 조회한 다음 동적 인자를 넣는다.
/// 독립적인 콘솔/시뮬레이터는 기본 한국어 원형을 그대로 사용할 수 있다.
abstract final class LoreMessages {
  static String Function(String id, String korean)? lookup;

  static String text(
    String id,
    String korean, [
    Map<String, Object?> arguments = const {},
  ]) {
    final template = lookup?.call(id, korean) ?? korean;
    return format(template, arguments);
  }

  static String format(String template, Map<String, Object?> arguments) {
    if (arguments.isEmpty) return template;
    return template.replaceAllMapped(_argument, (match) {
      final key = match[1]!;
      return arguments.containsKey(key) ? '${arguments[key]}' : match[0]!;
    });
  }

  static final _argument = RegExp(r'\{(arg\d+)\}');
}
