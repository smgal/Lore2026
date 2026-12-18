import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/scripting/text_template.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CM2 Talk·Say는 전용 글꼴이 없으면 습득 전후 모두 원문을 표시한다', () async {
    final session = HDGameSession();
    final ui = ScriptedUi((_) => 0);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    addTearDown(HDHosts().reset);
    addTearDown(session.gameOption.reset);
    final engine = HDScriptEngine();
    await engine.loadFromString('''
Talk("경비병이 「{orc:말:멈춰라!}」라고 외쳤다.")
Say("트롤", "{tro:speech:문을 열어라!}")
Talk("{dra:글:동문 12} / {troll:script:서문}")
Flag::Set("ORC_SCRIPT")
Talk("{orc:글:비석} / {orc:말:외침} / {draconian:말:경고}")
''');
    await engine.run();
    expect(ui.plainLines, [
      '경비병이 「멈춰라!」라고 외쳤다.',
      '트롤: 문을 열어라!',
      '동문 12 / 서문',
      '비석 / 외침 / 경고',
    ]);
    expect(session.gameOption.flag('ORC_SCRIPT'), isTrue);
    expect(session.gameOption.flag('ORC_SPEECH'), isFalse);
  });

  for (final (alias, language, prefix) in [
    ('orc', ScriptLanguage.orc, 'ORC'),
    ('tro', ScriptLanguage.troll, 'TROLL'),
    ('troll', ScriptLanguage.troll, 'TROLL'),
    ('dra', ScriptLanguage.draconian, 'DRACO'),
    ('draconian', ScriptLanguage.draconian, 'DRACO'),
  ]) {
    test('$alias 글과 말은 해당 종족의 습득 여부만 따로 확인한다', () {
      for (final read in [false, true]) {
        for (final hear in [false, true]) {
          final flags = {
            if (read) '${prefix}_SCRIPT',
            if (hear) '${prefix}_SPEECH',
          };
          final result = expandTemplate(
            '{$alias:글:{주인공:은/는}} / {$alias:speech:{\$n}명}',
            nameOf: (_) => '강',
            variable: (_) => 3,
            hasFlag: flags.contains,
            encoders: {language: (s) => '<$s>'},
          );
          expect(result, '${read ? "강은" : "<강은>"} / ${hear ? "3명" : "<3명>"}');
        }
      }
    });
  }

  test('알 수 없는 태그와 변수에서 나온 문자열은 재해석하지 않는다', () {
    expect(
      expandTemplate(
        r'{orc:원문} {orc:말:{$name}} {s}',
        nameOf: (_) => '',
        variable: (_) => '{dra:글:이름}',
        hasFlag: (_) => false,
      ),
      '{orc:원문} {dra:글:이름} {s}',
    );
  });
}
