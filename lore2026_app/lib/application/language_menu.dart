import 'language_settings.dart';
import 'ports/ui_host.dart';

/// Language selection shared by the title and the field main menu.
Future<void> showLanguageMenu(UiHost ui) async {
  final settings = HDLanguageSettings();
  final choice = await ui.showWindowMenu(
    [
      HDLanguageSettings.menuHeading,
      for (final language in HDLanguage.values) language.choiceLabel,
    ],
    initialChoice: settings.selected.index + 1,
    maxVisibleItems: HDLanguage.values.length,
    centered: true,
  );
  if (choice <= 0) return;
  if (!await settings.select(HDLanguage.values[choice - 1])) {
    await ui.showMessageWindow('언어 설정을 저장하지 못했습니다.');
  }
}
