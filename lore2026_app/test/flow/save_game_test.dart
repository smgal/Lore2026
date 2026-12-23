import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/save_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The plugin's platform interface lets the test simulate a rejected disk write.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _RejectingStore extends InMemorySharedPreferencesStore {
  _RejectingStore() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saveGame propagates a rejected write as failure', () async {
    final oldStore = SharedPreferencesStorePlatform.instance;
    SharedPreferences.setMockInitialValues({});
    addTearDown(() {
      SharedPreferences.setMockInitialValues({});
      SharedPreferencesStorePlatform.instance = oldStore;
    });
    SharedPreferencesStorePlatform.instance = _RejectingStore();

    expect(await HDSaveManager.saveGame(0), isFalse);
  });

  test('구형 직업 9 저장은 변경 없이 불러오기를 거절한다', () async {
    SharedPreferences.setMockInitialValues({
      'lore2026_save_0': jsonEncode({
        'version': 100,
        'party': {
          'world': {
            'seats': [
              {'class': 9},
            ],
          },
        },
      }),
    });
    expect(await HDSaveManager.summary(0), isNull);
    expect(await HDSaveManager.loadGame(0), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('lore2026_save_0'), isNotEmpty);
  });

  test('언어 설정 저장이 거절되면 선택과 재초기화 모두 기본값을 유지한다', () async {
    final oldStore = SharedPreferencesStorePlatform.instance;
    SharedPreferences.setMockInitialValues({});
    addTearDown(() {
      SharedPreferences.setMockInitialValues({});
      SharedPreferencesStorePlatform.instance = oldStore;
    });
    SharedPreferencesStorePlatform.instance = _RejectingStore();
    final settings = HDLanguageSettings();
    await settings.init();
    expect(await settings.select(HDLanguage.english), isFalse);
    expect(settings.selected, HDLanguage.korean);
    await settings.init();
    expect(settings.selected, HDLanguage.korean);
  });
}
