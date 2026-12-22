import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scripting/text_template.dart' show ScriptLanguage;

/// 게임 전체에서 선택할 표시 언어. 저장에는 순번 대신 고정 ID를 사용한다.
enum HDLanguage {
  korean('ko', '한국어'),
  english('en', 'English'),
  japanese('ja', '日本語'),
  simplifiedChinese('zh-Hans', '简体中文'),
  traditionalChinese('zh-Hant', '繁體中文'),
  orc('orc', '오크', script: ScriptLanguage.orc, scriptName: 'Orc'),
  troll('troll', '트롤', script: ScriptLanguage.troll, scriptName: 'Troll'),
  kobold('kobold', '코볼트', script: ScriptLanguage.kobold, scriptName: 'Kobold'),
  draconian(
    'draconian',
    '드라코니안',
    script: ScriptLanguage.draconian,
    scriptName: 'Draconian',
  );

  const HDLanguage(this.id, this.displayName, {this.script, this.scriptName});

  final String id;
  final String displayName;
  final ScriptLanguage? script;
  final String? scriptName;

  bool get isScriptMode => script != null;
  HDLanguage get resourceLanguage => isScriptMode ? korean : this;

  /// 전체 게임의 표시 리소스 또는 문자 변환이 완성된 상태.
  bool get isImplemented => this == korean;

  String get choiceLabel =>
      scriptName == null ? displayName : '$displayName ($scriptName)';

  static HDLanguage fromId(String? id) =>
      values.firstWhere((language) => language.id == id, orElse: () => korean);
}

/// 세이브 슬롯과 별개인 사용자 환경설정 및 표시 문자열 조회 진입점.
class HDLanguageSettings extends ChangeNotifier {
  static final HDLanguageSettings _instance = HDLanguageSettings._internal();
  factory HDLanguageSettings() => _instance;
  HDLanguageSettings._internal();

  static const preferenceKey = 'lore2026_language';
  static const menuHeading = 'Language:';

  HDLanguage _selected = HDLanguage.korean;
  HDLanguage get selected => _selected;

  // 언어 선택 메뉴 자체는 모든 모드에서 읽을 수 있는 원문을 사용한다.
  String get menuLabel => '$menuHeading ${selected.displayName}';

  Future<void> init() async {
    var language = HDLanguage.korean;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final value = prefs.get(preferenceKey);
      language = HDLanguage.fromId(value is String ? value : null);
    } catch (e) {
      debugPrint('[language] preferences unavailable: $e');
    }
    _update(language);
  }

  Future<bool> select(HDLanguage language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(preferenceKey, language.id)) return false;
      _update(language);
      return true;
    } catch (e) {
      debugPrint('[language] could not save the selection: $e');
      return false;
    }
  }

  void _update(HDLanguage language) {
    if (_selected == language) return;
    _selected = language;
    notifyListeners();
  }

  /// 안정적인 리소스 ID로 번역을 찾는다. 누락된 항목은 한국어로 표시한다.
  String text(
    String id,
    String korean, {
    Map<HDLanguage, Map<String, String>> resources = const {},
  }) => displayText(
    resources[selected.resourceLanguage]?[id] ??
        resources[HDLanguage.korean]?[id] ??
        korean,
  );

  /// 리소스 조회 후 표시 직전에 적용하는 문자 변환 경로.
  /// 전체 게임의 종족 문자 변환은 다음 단계에서 연결한다.
  String displayText(String text) => text;
}
