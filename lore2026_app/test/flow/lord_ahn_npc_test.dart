import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/language_settings.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/save_manager.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_hosts.dart';

class _RecordingUi extends ScriptedUi {
  _RecordingUi([int Function(List<String>)? choice])
      : super(choice ?? ((_) => 1));

  final acknowledgments = <List<String>>[];

  @override
  Future<void> waitForAnyKey() async =>
      acknowledgments.add(List.of(plainLines));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final engine = HDScriptEngine();
  late _RecordingUi ui;

  Future<void> jump(String id) async {
    final dev = HDDevJump();
    await dev.jump((await dev.book(int.parse(id.split('-').first)))!, id);
    await engine.executePendingNavigation();
    ui.lines.clear();
    ui.acknowledgments.clear();
  }

  Future<void> interact(HDTileAction action, int x, int y) async {
    engine.setScriptMode(action.scriptMode);
    engine.setTargetPos(x - 1, y - 1);
    await engine.run();
  }

  Future<void> audience() => interact(HDTileAction.talk, 51, 28);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ui = _RecordingUi();
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await session.init();
    await jump('1-01');
  });
  tearDown(HDHosts().reset);

  test('첫 알현은 자기소개와 이름 공개 사이에 확인 키를 기다린다', () async {
    for (var ep = 1; ep <= 3; ep++) {
      final npcPath = 'assets/ep$ep/npcs/lord_ahn';
      final profile = jsonDecode(await rootBundle.loadString('$npcPath/profile.json'));
      expect(profile['id'], 'lord_ahn');
      expect(await rootBundle.loadString('$npcPath/dialog.cm2'), contains('NPC::Say'));
    }
    expect(session.gameOption.knownNpcIds, isEmpty);
    await audience();
    expect(ui.lines.first, '@B성의 군주@@: 나는 @B로드안@@이오.');
    expect(ui.acknowledgments, [
      ['성의 군주: 나는 로드안이오.'],
    ]);
    expect(ui.plainLines.last, startsWith('로드안: 이제부터'));
    expect(session.gameOption.knownNpcIds, {'lord_ahn'});
    expect(session.gameOption.variable('LORD_STAGE'), 1);
    ui.lines.clear();
    await audience();
    expect(ui.plainLines, everyElement(startsWith('로드안: ')));
    expect(ui.plainLines.join('\n'), contains("'네크로만서'라고 불리는"));
    expect(ui.plainLines.join('\n'), isNot(contains('Necromancer')));
    expect(session.gameOption.variable('LORD_STAGE'), 2);
    ui.lines.clear();
    await interact(HDTileAction.talk, 48, 31);
    expect(ui.plainLines, ['경비: 당신이 성공하기를 빕니다.']);
  });

  test('1부 로드안의 영어 첫 알현에서도 네크로만서 이름을 번역한다', () async {
    final settings = HDLanguageSettings();
    await settings.loadResources();
    expect(await settings.select(HDLanguage.english), isTrue);
    addTearDown(() => settings.select(HDLanguage.korean));

    await audience();
    ui.lines.clear();
    await audience();

    final speech = ui.plainLines.join('\n');
    expect(speech, contains('known as the "Nexomancer,"'));
    expect(speech, isNot(contains('Necromancer')));
  });

  test('성의 푯말에서 먼저 배운 이름은 저장하고 불러와도 유지한다', () async {
    await interact(HDTileAction.sign, 51, 84);
    expect(session.gameOption.knownNpcIds, {'lord_ahn'});
    expect(session.gameOption.variable('LORD_STAGE'), 0);
    expect(await HDSaveManager.saveGame(0), isTrue);
    await jump('1-01');
    expect(session.gameOption.knownNpcIds, isEmpty);
    expect(await HDSaveManager.loadGame(0), isTrue);
    await audience();
    expect(ui.plainLines.first, '로드안: 나는 로드안이오.');
    expect(ui.acknowledgments, isEmpty);
  });

  test('예전 저장과 개발자 중간 장면은 기존 의뢰 단계로 이름을 복원한다', () async {
    await jump('1-02');
    expect(session.gameOption.knownNpcIds, containsAll(['lord_ahn', 'canopus']));
    expect(await HDSaveManager.saveGame(0), isTrue);
    final prefs = await SharedPreferences.getInstance();
    final save = jsonDecode(prefs.getString('lore2026_save_0')!) as Map;
    (save['gameOption'] as Map).remove('knownNpcIds');
    await prefs.setString('lore2026_save_0', jsonEncode(save));
    await jump('1-01');
    expect(await HDSaveManager.loadGame(0), isTrue);
    expect(session.gameOption.knownNpcIds, containsAll(['lord_ahn', 'canopus']));
    await audience();
    expect(ui.plainLines, ['로드안: 대륙의 남서쪽에 있는 \'메너스\'를 탐사해 주시오.']);
  });

  test('탐사 완료 보고 보상은 한 번만 받고 기존 의뢰 단계가 이어진다', () async {
    await jump('1-08');
    final hero = session.party.world.member(0)!;
    final before = hero.exp;
    await audience();
    expect(hero.exp, before + 1000);
    expect(ui.plainLines, contains('[ EXP + 1000 ]'));
    expect(session.gameOption.variable('LORD_STAGE'), 5);
    ui.lines.clear();
    await audience();
    expect(session.gameOption.variable('LORD_STAGE'), 6);
    expect(ui.plainLines.last, contains('라스트디치'));
    await audience();
    expect(hero.exp, before + 1000);
    expect(ui.plainLines.last, '로드안: 당신은 이제 스스로 행동해 나가시오.');
  });

  test('스왐프 게이트와 라바 게이트는 각각 다른 대사를 호출하고 이동한다', () async {
    await jump('1-38');
    await interact(HDTileAction.event, 26, 5);
    expect(ui.plainLines, contains('로드안: 나는 로어성의 성주 로드안이오.'));
    expect(ui.plainLines.last, '로드안: 그때까지 건투를 비는 바이오.');
    expect(ui.acknowledgments.last.last, ui.plainLines.last);
    expect(session.gameOption.flag('SWAMP_GATE_VOICE'), isTrue);
    expect(engine.pendingNavigation?.path, 'E1_SwampGate');
    await jump('1-46');
    session.gameOption.flags['LAVAGATE_GUARDS_DONE'] = true;
    await interact(HDTileAction.enter, 25, 19);
    expect(
      ui.plainLines.last,
      '로드안: 그러면, 나는 당신이 네크로만서와 상대하게 될 때 다시 에인션트 이블과 같이 나타나겠소.',
    );
    expect(ui.acknowledgments.last.last, ui.plainLines.last);
    expect(session.gameOption.flag('LAVAGATE_LORDAHN'), isTrue);
    expect(engine.pendingNavigation?.path, 'E1_Imperium');
  });

  test('2부는 재회 대사와 보상을 낸 뒤 그 편의 월식 변수를 처리한다', () async {
    await jump('2-02');
    expect(session.gameOption.knownNpcIds, containsAll(['lord_ahn', 'albireo']));
    final hero = session.party.world.member(0)!;
    final before = hero.exp;
    final gold = session.party.world.gold;
    await audience();
    expect(ui.plainLines.first, '로드안: 슴갈.');
    expect(hero.exp, before + 10000);
    expect(session.party.world.gold, gold + 1000);
    expect(session.gameOption.variable('LORD_STAGE'), 1);

    await jump('2-17');
    await audience();
    expect(ui.plainLines, contains('아침이 밝았다.'));
    expect((session.party.x, session.party.y), (11, 48));
    expect(session.party.world.calendar.hour, 9);
    expect(session.gameOption.variable('LORD_STAGE'), 7);
    ui.lines.clear();
    await audience();
    final option = session.gameOption;
    expect(option.variable('LORD_STAGE'), 8);
    final date = '${option.variable('ECLIPSE_YEAR')}년 ${option.variable('ECLIPSE_MONTH')}월 ${option.variable('ECLIPSE_DATE')}일';
    expect(ui.plainLines.any((line) => line.contains(date)), isTrue);
  });

  test('3부의 원정과 배신 대사는 맵 연출 및 진행과 연결된다', () async {
    await jump('3-01');
    expect(session.gameOption.knownNpcIds, {'albireo'});
    await jump('3-04');
    expect(session.gameOption.knownNpcIds, containsAll(['lord_ahn', 'albireo', 'canopus']));
    final gold = session.party.world.gold;
    await audience();
    expect(ui.plainLines.first, startsWith('로드안: 나는 베스퍼성 원정'));
    expect(session.party.world.gold, gold + 5000);
    expect(session.gameOption.variable('MAIN_STAGE'), 3);

    await jump('3-46');
    await audience();
    expect(ui.plainLines.any((line) => line.startsWith('로드안: 오, 슴갈 공작!')), isTrue);
    expect(ui.plainLines, contains('로드안: 그럼... 안녕, 네크로만서.'));
    expect(engine.pendingNavigation?.path, 'E3_UnderGrd');
    expect(session.party.hidden, isTrue);
  });

  test('3부 코볼트성 봉인은 도착 후 표시할 NPC 대사로 예약한다', () async {
    await jump('3-28');
    await engine.loadFromString('NPC::Talk("lord_ahn", "kobold_seal_arrival")');
    await engine.run();
    expect(ui.plainLines, isEmpty);
    expect(engine.arrivalLines, hasLength(1));
    final line = engine.arrivalLines.single.text;
    expect(line, startsWith('@B로드안@@: 당신은 빨리 이곳을 나가시오.'));
    session.gameOption.flags['KOBOLD_SEALED'] = true;
    engine.pendingNavigation = (path: 'E3_Ground4', hasExplicit: true, nx: 81, ny: 16);
    session.clearCurrentMap();
    await engine.executePendingNavigation();
    expect(ui.lines.where((text) => text == line), hasLength(1));
    expect(engine.arrivalLines, isEmpty);
  });

  test('스피카의 자기소개와 이전 저장의 교육 상태에서 이름을 복원한다', () async {
    await jump('1-35');
    expect(engine.evaluateOnMap('NPC::KnowsName("spica")'), 0);
    await interact(HDTileAction.event, 37, 31);
    expect(ui.plainLines.any((line) => line.startsWith('수도하는 여자: 나는 이곳')), isTrue);
    expect(ui.plainLines.any((line) => line.startsWith('스피카: 이것으로')), isTrue);
    expect(engine.evaluateOnMap('NPC::KnowsName("spica")'), 1);
    expect(session.gameOption.flag('SPICA_TAUGHT'), isTrue);
    expect(await HDSaveManager.saveGame(0), isTrue);
    final prefs = await SharedPreferences.getInstance();
    final save = jsonDecode(prefs.getString('lore2026_save_0')!) as Map;
    (save['gameOption'] as Map)['knownNpcIds'] = ['lord_ahn'];
    await prefs.setString('lore2026_save_0', jsonEncode(save));
    await jump('1-35');
    expect(await HDSaveManager.loadGame(0), isTrue);
    expect(engine.evaluateOnMap('NPC::KnowsName("spica")'), 1);
  });

  test('네크로만서와 사칭자는 독립된 ID로 기억하며 3부에는 카노푸스로 등장한다', () async {
    await jump('1-02');
    expect(engine.evaluateOnMap('NPC::KnowsName("canopus")'), 1);
    expect(engine.evaluateOnMap('NPC::KnowsName("false_necromancer")'), 0);
    await engine.loadFromString('NPC::Talk("false_necromancer", "before_illusion")');
    await engine.run();
    expect(ui.plainLines.first, startsWith('정체불명의 남자: '));
    expect(engine.evaluateOnMap('NPC::KnowsName("false_necromancer")'), 1);
    await jump('3-03');
    final profile = jsonDecode(await rootBundle.loadString('assets/ep3/npcs/canopus/profile.json'));
    expect(profile['name'], '카노푸스');
    expect(engine.evaluateOnMap('NPC::KnowsName("canopus")'), 1);
    expect(engine.evaluateOnMap('NPC::KnowsName("false_necromancer")'), 0);
  });

  test('리겔의 이름과 치료 선택, 보상과 재접촉 조건을 유지한다', () async {
    ui = _RecordingUi((_) => 2);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await jump('1-20');
    final food = session.party.world.food;
    final hero = session.party.world.member(0)!;
    await interact(HDTileAction.event, 12, 48);
    expect(ui.plainLines.any((line) => line.startsWith('부상당한 용사: 나는')), isTrue);
    expect(ui.plainLines, contains('리겔: 나를 도와주시오.'));
    expect(engine.evaluateOnMap('NPC::KnowsName("rigel")'), 1);
    expect(session.gameOption.flag('RIGEL_MET'), isTrue);
    expect(session.party.world.food, food - 5);
    expect(hero.mp, 0);
    ui.lines.clear();
    await interact(HDTileAction.event, 12, 48);
    expect(ui.lines, isEmpty);
    expect(session.party.world.food, food - 5);
  });

  test('Flutter NPC 프로필의 대화 유무가 선언과 일치한다', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets().toSet();
    final profiles = assets.where((path) => path.contains('/npcs/') &&
        path.endsWith('/profile.json'));
    for (final path in profiles) {
      final profile = jsonDecode(await rootBundle.loadString(path));
      expect(profile['id'], path.split('/')[3]);
      expect(profile['name'], isNotEmpty);
      expect(profile['unknownName'], isNotEmpty);
      expect(
        assets.contains(path.replaceFirst('profile.json', 'dialog.cm2')),
        profile['hasDialogue'] != false,
      );
    }
    for (var ep = 1; ep <= 3; ep++) {
      expect(profiles.where((path) => path.startsWith('assets/ep$ep/')), isNotEmpty);
    }
  });
}
