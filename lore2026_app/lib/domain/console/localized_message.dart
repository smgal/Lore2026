/// Display-only text whose arguments have already been resolved at the time
/// the message was produced. Keys are stable language resource IDs.
class HDLocalizedMessage {
  const HDLocalizedMessage(this.translations);

  final Map<String, String> translations;

  String forLanguage(String id) => translations[id] ?? translations['ko']!;
}
