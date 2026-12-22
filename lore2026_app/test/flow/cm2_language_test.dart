import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/draconian_text.dart';
import 'package:lore2026_app/application/scripting/kobold_text.dart';
import 'package:lore2026_app/application/scripting/troll_text.dart';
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

  test('트롤 주민의 발화는 말 습득에 따라 바뀌며 처분 선택은 유지된다', () async {
    final session = HDGameSession();
    final ui = ScriptedUi((items) {
      expect(items.last, '그냥 살려 준다');
      return 2;
    });
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    addTearDown(HDHosts().reset);
    addTearDown(session.gameOption.reset);
    final engine = HDScriptEngine();
    expect(await engine.loadScript('assets/ep3/TrolTown.cm2'), isTrue);
    engine.setScriptMode(1); // FLAG_TALK
    engine.setTargetPos(39, 29); // CM2 On(40, 30)
    session.gameOption.flags['TROLL_SCRIPT'] = true;
    await engine.run();
    expect(ui.plainLines, contains('트롤 주민: ${encodeTroll("침략자!!")}'));
    session.gameOption.flags['TROLL_SPEECH'] = true;
    ui.lines.clear();
    await engine.run();
    expect(ui.plainLines, contains('트롤 주민: 침략자!!'));
    expect(ui.menus, hasLength(2));
  });

  test('비석은 글을 알아야 말을 가르치고 한 번 갈라지면 주문을 다시 표시하지 않는다', () async {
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
    expect(await engine.loadScript('assets/ep3/Ground3.cm2'), isTrue);
    engine.setScriptMode(4); // FLAG_ENTER
    engine.setTargetPos(80, 75);
    const spell = '돌에 잠든 목소리여, 내 입을 빌려 말하라.';
    await engine.run();
    expect(ui.plainLines.first, '「${encodeTroll(spell)}」');
    expect(session.gameOption.flag('TROLL_SPEECH'), isFalse);
    session.gameOption.flags['TROLL_SCRIPT'] = true;
    ui.lines.clear();
    await engine.run();
    expect(ui.plainLines.first, '「$spell」');
    expect(session.gameOption.flag('TROLL_SPEECH'), isTrue);
    ui.lines.clear();
    await engine.run();
    expect(ui.plainLines.single, contains('쪼개어진 비석'));
  });

  test('베스퍼성 경비와 암살자, 트롤킹의 첫 대사는 말을 알아야 읽힌다', () async {
    final session = HDGameSession();
    session.party.world = LoreWorld(episode: Episode.ep3);
    final ui = ScriptedUi((_) => 0);
    final assets = DiskAssets();
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: assets,
    );
    addTearDown(HDHosts().reset);
    addTearDown(session.gameOption.reset);
    final engine = HDScriptEngine();
    final lines = [
      for (final scene in ['Vesper', 'TrolTown'])
        for (final line in (await assets.loadString(
          'assets/ep3/$scene.cm2',
        )).split('\n'))
          if (RegExp(r'Say\("트롤( 암살자|킹)?", "\{tro:말:').hasMatch(line))
            line.trim(),
    ];
    final king = (await assets.loadString(
      'assets/ep3/npcs/troll_king/dialog.cm2',
    )).split('\n').firstWhere((line) => line.contains('NPC::Say("{tro:말:'));
    final speeches = [...lines, king.trim().replaceFirst('NPC::Say(', 'Say("트롤킹", ')];
    expect(speeches, hasLength(3));
    await engine.loadFromString([
      ...lines,
      'NPC::Talk("troll_king", "negotiation_offer")',
    ].join('\n'));
    for (final learned in [false, true]) {
      session.gameOption.flags['TROLL_SPEECH'] = learned;
      ui.lines.clear();
      await engine.run();
      expect(ui.plainLines, hasLength(3));
      for (final (i, line) in speeches.indexed) {
        final parts = line.split('"');
        final body = parts[3].substring('{tro:말:'.length, parts[3].length - 1);
        expect(
          ui.plainLines[i],
          '${parts[1]}: ${learned ? body : encodeTroll(body)}',
        );
      }
    }
  });

  test('코볼트성의 용암 푯말과 수비대는 각각 글과 말만 확인한다', () async {
    final session = HDGameSession();
    session.party.world = LoreWorld(episode: Episode.ep3);
    final ui = ScriptedUi((_) => 0);
    final assets = DiskAssets();
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: assets,
    );
    addTearDown(HDHosts().reset);
    addTearDown(session.gameOption.reset);
    const path = 'assets/ep3/Kobold.cm2';
    final engine = HDScriptEngine();
    expect(await engine.loadScript(path), isTrue);
    engine.setScriptMode(2); // FLAG_SIGN
    engine.setTargetPos(53, 62);
    const prompt = '당신 앞의 용암을 건너게 해주겠소';
    for (final read in [false, true]) {
      session.gameOption.flags['KOBOLD_SCRIPT'] = read;
      session.gameOption.flags['KOBOLD_SPEECH'] = !read;
      await engine.run();
      expect(
        ui.plainLines.where((s) => s.isNotEmpty).last,
        read ? '당신이 원한다면' : encodeKobold('당신이 원한다면'),
      );
      expect(ui.menus.last, [
        read ? prompt : encodeKobold(prompt),
        '용암을 건너겠다',
        '건널 필요는 없다',
      ]);
    }
    engine.setTargetPos(8, 29);
    session.gameOption.flags['KOBOLD_SCRIPT'] = false;
    await engine.run();
    expect(ui.plainLines.last, '로드안');

    // 전투를 시작하지 않고 실제 대본의 수비대와 왕 대사만 재생한다.
    final source = await assets.loadString(path);
    final lines = source
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.startsWith('Say("') ||
            s.startsWith('NPC::Talk("kobold_king"'))
        .toList();
    expect(lines, hasLength(8));
    final kingSpeeches = (await assets.loadString(
      'assets/ep3/npcs/kobold_king/dialog.cm2',
    )).split('\n').where((line) => line.contains('NPC::Say(')).iterator;
    final speeches = [
      for (final line in lines)
        if (line.startsWith('NPC::Talk'))
          (kingSpeeches..moveNext()).current.trim()
              .replaceFirst('NPC::Say(', 'Say("코볼트킹", ')
        else
          line,
    ];
    await engine.loadFromString(lines.join('\n'));
    for (final hear in [false, true]) {
      session.gameOption.flags['KOBOLD_SCRIPT'] = !hear;
      session.gameOption.flags['KOBOLD_SPEECH'] = hear;
      ui.lines.clear();
      await engine.run();
      expect(ui.plainLines, hasLength(8));
      for (var i = 0; i < lines.length; i++) {
        final parts = speeches[i].split('"');
        expect(parts[3], startsWith('{kob:말:'));
        final body = parts[3].substring('{kob:말:'.length, parts[3].length - 1);
        expect(
          ui.plainLines[i],
          '${parts[1]}: ${hear ? body : encodeKobold(body)}',
        );
      }
    }
  });

  test('CM2는 네 종족의 글·말을 따로 판정한다', () async {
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
Talk("{kob:글:가감 09}")
Flag::Set("KOBOLD_SCRIPT")
Talk("{kobold:script:비석} / {kob:말:외침}")
Flag::Set("ORC_SCRIPT")
Talk("{orc:글:비석} / {orc:말:외침} / {draconian:말:경고}")
Flag::Set("DRACO_SCRIPT")
Talk("{dra:글:동문} / {dra:말:경고}")
Flag::Set("DRACO_SPEECH")
Talk("{dra:말:경고}")
Flag::Set("ORC_SPEECH")
Say("오크", "{orc:speech:외침}")
''');
    await engine.run();
    expect(ui.plainLines, [
      '경비병이 「${encodeOrc("멈춰라!")}」라고 외쳤다.',
      '트롤: ${encodeTroll("문을 열어라!")}',
      '${encodeDraconian("동문 12")} / ${encodeTroll("서문")}',
      '\ue400\ue413\ue406\ue402\ue41a\ue40c\ue413\ue40b',
      '\ue500\ue520\ue500\ue520\ue54f \ue560\ue569',
      '비석 / ${encodeKobold("외침")}',
      '비석 / ${encodeOrc("외침")} / ${encodeDraconian("경고")}',
      '동문 / ${encodeDraconian("경고")}',
      '경고',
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
    ('kob', ScriptLanguage.kobold, 'KOBOLD'),
    ('kobold', ScriptLanguage.kobold, 'KOBOLD'),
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

  test('이름과 변수로 들어온 오크 태그는 습득 여부와 관계없이 보존한다', () {
    const tag = '{orc:말:가}';
    for (final known in [false, true]) {
      final result = expandTemplate(
        r'{주인공} / {$name} / {orc:말:가} / {orc:말:{2:으로/로}}',
        nameOf: (seat) => seat == 1 ? tag : '알골',
        variable: (_) => tag,
        hasFlag: (flag) => known && flag == 'ORC_SPEECH',
        encoders: const {ScriptLanguage.orc: encodeOrc},
      );
      expect(
        result,
        [
          tag,
          tag,
          known ? '가' : encodeOrc('가'),
          known ? '알골로' : encodeOrc('알골로'),
        ].join(' / '),
      );
    }
  });

  test('번역 언어에서도 습득 전에는 한국어 원문의 종족 문자를 사용한다', () {
    const original = '{orc:말:{주인공:은/는} 돌아가라!}';
    const english = '{orc:말:Go back, {주인공:은/는}!}';
    String read(bool learned) => expandTemplate(
      english,
      originalText: original,
      koreanParticles: false,
      nameOf: (_) => '강',
      variable: (_) => null,
      hasFlag: (flag) => learned && flag == 'ORC_SPEECH',
      encoders: const {ScriptLanguage.orc: encodeOrc},
    );
    expect(read(false), encodeOrc('강은 돌아가라!'));
    expect(read(true), 'Go back, 강!');
    expect(
      expandTemplate(
        '{orc:말:Bring 3 companions}',
        originalText: '{orc:말:동료 {arg0}명을 데려와라}',
        koreanParticles: false,
        formatOriginal: (body) => body.replaceAll('{arg0}', '3'),
        nameOf: (_) => '',
        variable: (_) => null,
        hasFlag: (_) => false,
        encoders: const {ScriptLanguage.orc: encodeOrc},
      ),
      encodeOrc('동료 3명을 데려와라'),
    );
  });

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
