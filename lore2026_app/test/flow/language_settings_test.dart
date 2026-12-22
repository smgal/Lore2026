import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore_world_text/lore_world_text.dart' show LoreMessages, josa;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = HDLanguageSettings();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.init();
  });

  test('언어 설정은 고정 ID로 저장하고 앱 초기화에서 복원한다', () async {
    final expectedIds = [
      'ko',
      'en',
      'ja',
      'zh-Hans',
      'zh-Hant',
      'orc',
      'troll',
      'kobold',
      'draconian',
    ];
    expect(HDLanguage.values.map((l) => l.id), expectedIds);
    expect(settings.menuLabel, 'Language: 한국어');
    for (final language in HDLanguage.values) {
      expect(await settings.select(language), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(HDLanguageSettings.preferenceKey), language.id);
      // 저장된 환경설정만 가진 새 SharedPreferences 인스턴스로 복원한다.
      SharedPreferences.setMockInitialValues({
        HDLanguageSettings.preferenceKey: language.id,
      });
      await settings.init();
      expect(settings.selected, language);
      expect(settings.menuLabel, 'Language: ${language.displayName}');
    }
    for (final value in [null, 'future-language', 3]) {
      SharedPreferences.setMockInitialValues({
        HDLanguageSettings.preferenceKey: ?value,
      });
      await settings.init();
      expect(settings.selected, HDLanguage.korean);
    }
  });

  test('한국어 카탈로그에서 고정 ID로 맵·인물·타이틀을 조회한다', () async {
    await settings.loadResources();
    expect(settings.source('map.E1_CastleLore.title', '미등록'), '로어성');
    expect(settings.source('npc.ep1.lord_ahn.name', '미등록'), '로드안');
    expect(settings.source('title.trilogy', '미등록'), '또 다른 지식의 성전 3부작');
    await settings.select(HDLanguage.korean);
  });

  test('정식 번역은 맵, NPC, 동적 전투 문장과 언어별 어순을 지원한다', () async {
    await settings.loadResources();
    for (final language in HDLanguage.values.where((l) => !l.usesKoreanResources)) {
      await settings.select(language);
      expect(settings.source('map.E1_CastleLore.title', '로어성'), isNot('로어성'));
      expect(settings.source('npc.ep1.lord_ahn.name', '로드안'), isNot('로드안'));
      expect(settings.menuLabel, 'Language: ${language.displayName}');
      expect(josa('Hero', '은/는'), 'Hero');
      final line = LoreMessages.text(
        'battle.attack.declared',
        '{arg0}{arg1} {arg2}{arg3} {arg4}{arg5} {arg6}',
        {'arg0': 'Hero', 'arg1': '', 'arg2': '장검', 'arg3': '', 'arg4': '오크', 'arg5': '', 'arg6': '공격했다'},
      );
      expect(line, contains('Hero'));
      expect(line, isNot(matches(RegExp(r'[가-힣]|\{arg\d+\}'))));
    }
    await settings.select(HDLanguage.korean);
    expect(josa('Hero', '은/는'), 'Hero는');
  });

  test('리소스 조회 및 변경 알림, 종족 모드의 한국어 대체 출력', () async {
    await settings.loadResources();
    const resources = {
      HDLanguage.korean: {'test.greeting': '@E안녕@@'},
      HDLanguage.english: {'test.greeting': '@EHello@@'},
    };
    var notifications = 0;
    void onChange() => notifications++;
    settings.addListener(onChange);
    addTearDown(() => settings.removeListener(onChange));

    for (final language in HDLanguage.values) {
      await settings.select(language);
      expect(language.isScriptMode, language.index >= 5);
      expect(language.isImplemented, isTrue);
      expect(
        language.resourceLanguage,
        language.isScriptMode ? HDLanguage.korean : language,
      );
      expect(
        settings.text('test.greeting', '안녕하세요', resources: resources),
        settings.displayText(
          language == HDLanguage.english ? '@EHello@@' : '@E안녕@@',
        ),
      );
      expect(settings.text('test.missing', '원문'), settings.displayText('원문'));
    }
    expect(notifications, 8);
    await settings.select(HDLanguage.draconian);
    expect(notifications, 8);
  });
}
