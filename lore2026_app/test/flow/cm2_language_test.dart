import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/orc_text.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/scripting/text_template.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('오크 마을 주민은 글만 배웠을 때도 오크 문자로 말하며 문지기는 인간의 말을 쓴다', () async {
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
    expect(await engine.loadScript('assets/ep3/OrcTown.cm2'), isTrue);
    engine.setScriptMode(1); // FLAG_TALK
    engine.setTargetPos(24, 42);
    await engine.run();
    expect(ui.plainLines, contains('오크 문지기: 썩 물러나시오!!'));
    engine.setTargetPos(8, 18);
    session.gameOption.flags['ORC_SCRIPT'] = true;
    ui.lines.clear();
    await engine.run();
    const speaker = '오크 주민: ';
    final unknown = ui.plainLines.singleWhere((s) => s.startsWith(speaker));
    session.gameOption.flags['ORC_SPEECH'] = true;
    ui.lines.clear();
    await engine.run();
    final known = ui.plainLines.singleWhere((s) => s.startsWith(speaker));
    expect(known, startsWith('$speaker우리는 당신네'));
    expect(unknown, '$speaker${encodeOrc(known.substring(speaker.length))}');
  });

  test('CM2는 오크 글·말을 따로 판정하고 다른 종족은 한국어로 표시한다', () async {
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
Talk("{orc:글:감네장}")
Flag::Set("ORC_SCRIPT")
Talk("{orc:글:비석} / {orc:말:외침} / {draconian:말:경고}")
Flag::Set("ORC_SPEECH")
Say("오크", "{orc:speech:외침}")
''');
    await engine.run();
    expect(ui.plainLines, [
      '경비병이 「${encodeOrc("멈춰라!")}」라고 외쳤다.',
      '트롤: 문을 열어라!',
      '동문 12 / 서문',
      '\ue400\ue413\ue406\ue402\ue41a\ue40c\ue413\ue40b',
      '비석 / ${encodeOrc("외침")} / 경고',
      '오크: 외침',
    ]);
    expect(session.gameOption.flag('ORC_SCRIPT'), isTrue);
    expect(session.gameOption.flag('ORC_SPEECH'), isTrue);
  });

  test('오크 문자 변환은 복합 자모와 숫자를 처리하고 색상 코드와 영문을 보존한다', () {
    expect(encodeOrc('과 값'), encodeOrc('ㄱㅗㅏ ㄱㅏㅂㅅ'));
    expect(encodeOrc('감'), encodeOrc('감'));
    expect(encodeOrc('@1Lore 09@@!'), '@1Lore \ue430\ue439@@!');
    expect(
      encodeOrc('0123456789'),
      String.fromCharCodes(List.generate(10, (i) => 0xe430 + i)),
    );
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
