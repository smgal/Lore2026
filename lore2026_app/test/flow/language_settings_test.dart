import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/language_settings.dart';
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

  test('리소스 조회 및 변경 알림, 종족 모드의 한국어 대체 출력', () async {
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
      expect(language.isImplemented, language == HDLanguage.korean);
      expect(
        language.resourceLanguage,
        language.isScriptMode ? HDLanguage.korean : language,
      );
      expect(
        settings.text('test.greeting', '안녕하세요', resources: resources),
        language == HDLanguage.english ? '@EHello@@' : '@E안녕@@',
      );
      expect(settings.text('test.missing', '원문'), '원문');
    }
    expect(notifications, 8);
    await settings.select(HDLanguage.draconian);
    expect(notifications, 8);
  });
}
