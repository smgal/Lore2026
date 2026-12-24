import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'package:shared_preferences/shared_preferences.dart';

import '../hd_config.dart';
import '../domain/console/localized_message.dart';
import 'scripting/text_template.dart' show ScriptLanguage;
import 'scripting/orc_text.dart';
import 'scripting/troll_text.dart';
import 'scripting/kobold_text.dart';
import 'scripting/draconian_text.dart';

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
  bool get usesKoreanResources => resourceLanguage == korean;
  bool get usesLocalizedLayout => this != korean;
  String? get cjkFont => switch (this) {
    japanese => 'LoreJapanese',
    simplifiedChinese => 'LoreSimplifiedChinese',
    traditionalChinese => 'LoreTraditionalChinese',
    _ => null,
  };

  /// 전체 게임의 표시 리소스 또는 문자 변환이 완성된 상태.
  bool get isImplemented =>
      usesKoreanResources || HDLanguageSettings().hasCompleteCatalog(this);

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
  HDLanguage? _formatLanguage;
  HDLanguage get selected => _formatLanguage ?? _selected;

  /// Capture each resource language synchronously, while the original
  /// message arguments and script state are still available. No settings
  /// notification or preference write occurs during formatting.
  HDLocalizedMessage capture(String Function() format) {
    final previous = _formatLanguage;
    try {
      return HDLocalizedMessage(
        Map.unmodifiable({
          for (final language in HDLanguage.values.where(
            (l) => !l.isScriptMode,
          ))
            language.id: _formatFor(language, format),
        }),
      );
    } finally {
      _formatLanguage = previous;
    }
  }

  String _formatFor(HDLanguage language, String Function() format) {
    _formatLanguage = language;
    return format();
  }

  String resolve(HDLocalizedMessage message) =>
      message.forLanguage(selected.resourceLanguage.id);

  /// Reuse a stable resource ID for static text forwarded to the host in
  /// already translated form. Ambiguous translations are left as supplied.
  HDLocalizedMessage captureStatic(String text) {
    final id =
        _sourceIds[text] ?? _translationIds[selected.resourceLanguage]?[text];
    return capture(() => id == null ? sourceText(text) : source(id, text));
  }

  // Serialize title-menu and shortcut selections so rapid input cannot leave
  // the visible language and the stored preference apart.
  Future<bool>? _pendingSelection;

  Future<void> cycle({bool backwards = false}) async {
    await _enqueueSelection(() {
      final next =
          (_selected.index + (backwards ? -1 : 1)) % HDLanguage.values.length;
      return HDLanguage.values[next];
    });
  }

  Future<bool> _enqueueSelection(HDLanguage Function() language) async {
    final previous = _pendingSelection;
    Future<bool> change() async {
      if (previous != null) await previous;
      return _saveSelection(language());
    }

    final pending = change();
    _pendingSelection = pending;
    try {
      return await pending;
    } finally {
      if (identical(_pendingSelection, pending)) _pendingSelection = null;
    }
  }

  TextStyle localizedStyle(TextStyle style, {bool preferHangul = false}) {
    final font = selected.cjkFont;
    if (font == null && !selected.isScriptMode) return style;
    return style.copyWith(
      fontFamily: preferHangul && font != null
          ? 'DungGeunMo'
          : font ?? style.fontFamily,
      fontFamilyFallback: [
        ...HDConfig.scriptFonts,
        if (preferHangul && font != null) font,
        if (font != null) style.fontFamily ?? 'DungGeunMo',
        ...?style.fontFamilyFallback,
      ],
    );
  }

  // The subset CJK fonts contain a few Hangul glyphs. Keep every Hangul run
  // in the Korean font, including names entered while using CJK languages.
  static final _hangul = RegExp(
    r'[\u1100-\u11FF\u3130-\u318F\uA960-\uA97F\uAC00-\uD7FF]+',
  );

  List<TextSpan> localizedSpans(String text, TextStyle style) {
    final localized = localizedStyle(style);
    if (selected.cjkFont == null || !_hangul.hasMatch(text)) {
      return [TextSpan(text: text, style: localized)];
    }
    final korean = localizedStyle(style, preferHangul: true);
    final spans = <TextSpan>[];
    var offset = 0;
    for (final match in _hangul.allMatches(text)) {
      if (match.start > offset) {
        spans.add(
          TextSpan(text: text.substring(offset, match.start), style: localized),
        );
      }
      spans.add(TextSpan(text: match[0], style: korean));
      offset = match.end;
    }
    if (offset < text.length) {
      spans.add(TextSpan(text: text.substring(offset), style: localized));
    }
    return spans;
  }

  final _catalogs = <HDLanguage, Map<String, String>>{};
  final _sourceIds = <String, String>{};
  final _translationIds = <HDLanguage, Map<String, String>>{};
  Map<String, String> _dialogueNameSources = const {};

  /// The source spelling identifies generic labels across all translations.
  Iterable<MapEntry<String, String>> get dialogueNameSources =>
      _dialogueNameSources.entries;

  bool hasCompleteCatalog(HDLanguage language) {
    final korean = _catalogs[HDLanguage.korean];
    final translated = _catalogs[language];
    return korean != null &&
        translated != null &&
        korean.length == translated.length &&
        korean.entries.every((entry) {
          final value = translated[entry.key];
          return value != null &&
              (entry.value.trim().isEmpty || value.trim().isNotEmpty);
        });
  }

  /// 앱 시작 시 등록된 언어 에셋을 읽는다. 언어 선택 화면에서는 저장과
  /// 화면 갱신만 일어나므로 파일 읽기를 기다릴 필요가 없다.
  Future<void> loadResources() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    for (final language in HDLanguage.values.where((l) => !l.isScriptMode)) {
      if (assets.contains('assets/common/language_${language.id}.json')) {
        await _loadCatalog(language);
      }
    }
  }

  Future<void> _loadCatalog(HDLanguage language) async {
    if (_catalogs.containsKey(language)) return;
    try {
      final content = await rootBundle.loadString(
        'assets/common/language_${language.id}.json',
      );
      final catalog = Map<String, String>.from(jsonDecode(content) as Map);
      _catalogs[language] = catalog;
      if (language == HDLanguage.korean) {
        _dialogueNameSources = Map.fromEntries(
          catalog.entries.where((entry) {
            final id = entry.key;
            return (id.startsWith('map.') && id.endsWith('.title')) ||
                (id.startsWith('npc.') &&
                    (id.endsWith('.name') ||
                        id.endsWith('.fullName') ||
                        id.endsWith('.epithet')));
          }),
        );
        _sourceIds.clear();
        for (final entry in catalog.entries) {
          // Optional NPC forms are selected by ID, since their source text
          // may match the ordinary name but translate differently.
          if (entry.key.startsWith('npc.') &&
              (entry.key.endsWith('.epithet') ||
                  entry.key.endsWith('.fullName'))) {
            continue;
          }
          _sourceIds.putIfAbsent(entry.value, () => entry.key);
        }
      }
      if (language != HDLanguage.korean) {
        final ids = <String, String>{};
        final ambiguous = <String>{};
        final korean = _catalogs[HDLanguage.korean] ?? const <String, String>{};
        for (final entry in catalog.entries) {
          if (entry.value.trim().isEmpty) continue;
          final previous = ids.putIfAbsent(entry.value, () => entry.key);
          if (korean[previous] != korean[entry.key]) ambiguous.add(entry.value);
        }
        for (final value in ambiguous) {
          ids.remove(value);
        }
        _translationIds[language] = ids;
      }
    } catch (error) {
      if (language == HDLanguage.korean) {
        debugPrint('[language] Korean catalog unavailable: $error');
      }
    }
  }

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
    LoreMessages.lookup = (id, korean) => source(id, korean);
    LoreMessages.argumentLookup = (text) => sourceText(text);
    LoreMessages.koreanParticles = () => selected.usesKoreanResources;
    _update(language);
  }

  Future<bool> select(HDLanguage language) => _enqueueSelection(() => language);

  Future<bool> _saveSelection(HDLanguage language) async {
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
  }) => displayText(source(id, korean, resources: resources));

  /// 게임 상태와 메뉴 선택에는 원본 리소스의 문자열을 사용하고, 화면에서
  /// 문자 모드를 적용한다. 번역은 문자열을 조립하기 전에 조회한다.
  String source(
    String id,
    String korean, {
    Map<HDLanguage, Map<String, String>> resources = const {},
  }) =>
      resources[selected.resourceLanguage]?[id] ??
      _catalogs[selected.resourceLanguage]?[id] ??
      resources[HDLanguage.korean]?[id] ??
      _catalogs[HDLanguage.korean]?[id] ??
      korean;

  /// Read a resource in one language without the Korean fallback. Optional
  /// NPC titles can fall back to the localized name instead.
  String? catalogValue(String id, {HDLanguage? language}) =>
      _catalogs[(language ?? selected).resourceLanguage]?[id];

  /// CM2 원문과 기존 한국어 이름표는 콘텐츠 리소스 자체에서 읽는다.
  /// 번역표는 그 원문을 등록한 ID로 찾는다.
  String sourceText(
    String korean, {
    Map<String, Object?> arguments = const {},
  }) {
    final id = _sourceIds[korean];
    var template = id == null ? korean : source(id, korean);
    if (id == null && !selected.usesKoreanResources) {
      template = template.replaceAllMapped(_coloredLabel, (match) {
        final label = match[2]!;
        final labelId = _sourceIds[label];
        return labelId == null
            ? match[0]!
            : '${match[1]}${source(labelId, label)}@@';
      });
    }
    return LoreMessages.format(template, arguments);
  }

  static final _coloredLabel = RegExp(r'(@[0-9A-Ga-g])([^@\n]+)@@');

  /// 리소스 조회 후 표시 직전에 적용한다. CM2에서 이미 해독 여부가
  /// 결정된 종족 문자와 색상 코드는 그대로 보존한다.
  String displayText(String text) {
    text = LoreMessages.revealNames(sourceText(text));
    final encode = switch (selected.script) {
      ScriptLanguage.orc => encodeOrc,
      ScriptLanguage.troll => encodeTroll,
      ScriptLanguage.kobold => encodeKobold,
      ScriptLanguage.draconian => encodeDraconian,
      null => null,
    };
    if (encode == null || text.trim().isEmpty) return text;

    // 트롤의 방향 제어문자는 기존 조판 단위에 포함된다. 같은 문자열을
    // 콘솔 줄 재기와 화면 출력에서 두 번 처리해도 방향이 중첩되지 않는다.
    return text.splitMapJoin(
      _encodedText,
      onMatch: (match) => match[0]!,
      onNonMatch: (part) => part.isEmpty ? part : encode(part),
    );
  }

  static final _encodedText = RegExp(
    r'\u200e[^\u200e]*\u200e|\u200f\u202e\S*?\u202c\u200f|'
    r'[\uE400-\uE79E]+(?:[ A-Za-z0-9@!?.,:;…·「」『』-]*[\uE400-\uE79E]+)*[ !?.,:;…·」』]*',
  );
}
