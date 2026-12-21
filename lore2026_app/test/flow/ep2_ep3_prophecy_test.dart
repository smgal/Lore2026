import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/field_magic.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/field_rules.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final engine = HDScriptEngine();
  late ScriptedUi ui;
  late int reunionChoice;

  setUp(() async {
    reunionChoice = 1;
    ui = ScriptedUi((items) => items.contains('쾌히 승낙하겠네') ? reunionChoice : 1);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await session.init();
  });

  tearDown(HDHosts().reset);

  Future<void> jump(String id) async {
    final dev = HDDevJump();
    final book = await dev.book(int.parse(id.split('-').first));
    await dev.jump(book!, id);
    await engine.executePendingNavigation();
    expect(session.gameOption.mapName, book.byId(id)!.map);
  }

  // 동료 이탈 중에도 주인공은 숙련도 0에서 무료로 예언한다.
  Future<void> expectProphecy(String line) async {
    ui.lines.clear();
    final pending = session.timer;
    final world = session.party.world;
    final hero = world.protagonist!..fieldEspSkill = 0;
    final before = (hero.hp, hero.mp);
    final outcome = world.castFieldEsp(0, FieldEsp.prophecy);
    expect(outcome.ok, isTrue);
    await HDFieldMagic().perform(outcome.mapAction!);
    expect((hero.hp, hero.mp), before);
    expect(ui.plainLines, [line]);
    expect(session.timer, same(pending));
  }

  const siege = '당신은 로드안이 이끄는 로어성의 군대와 맞서 싸울 것이다';
  const returnToLord = '당신은 라스트디치의 성주에게 돌아갈 것이다';
  const returnToSurface = '당신은 에인션트 이블의 도움을 받은 뒤 다시 로어 대륙으로 나갈 것이다';
  const scenes = {
    '2-13': returnToLord,
    '2-14': '당신은 피라미드 속의 두 동굴에서 두 개의 석판을 찾을 것이다',
    '2-15': '당신은 흉성의 단서에서 나머지 석판을 찾을 것이다',
    '2-16': '당신은 두 석판을 가지고 라스트디치의 성주에게 돌아갈 것이다',
    '2-17': '당신은 다시 로드안에게 갈 것이다',
    '2-25': '당신은 지하 세계 중앙의 통로를 통해 지상으로 갈 것이다',
    '2-32': '당신은 몰록의 동굴에서 결전을 벌일 것이다',
    '2-33': '당신은 지하 세계 북서쪽의 통로를 통해 지상으로 갈 것이다',
    '2-40': '당신은 어떤 힘에 의해 예언을 방해받고 있다',
    '3-26': '당신은 코볼트성에서 코볼트킹을 찾을 것이다',
    '3-27': '당신은 코볼트성에서 코볼트킹을 찾을 것이다',
    '3-28': '당신은 코볼트성 서쪽 출구로 탈출할 것이다',
    '3-29': '당신은 가이아 테라로 돌아갈 것이다',
    '3-31': '당신은 드라코니안성을 점령할 것이다',
    '3-32': '당신은 드라코니안 마을에서 드라코니안킹과 결전을 벌일 것이다',
    '3-33': '당신은 드라코니안 마을에서 드라코니안킹과 결전을 벌일 것이다',
    '3-34': '당신은 대륙의 서쪽에 있는 임페리엄 마이너성에서 에인션트 이블을 만날 것이다',
    '3-50': returnToSurface,
    '3-51': '당신은 헤어졌던 동료를 만날 것이다',
    '3-52': siege,
    '3-54': '당신은 로어성에서 로드안과 최후의 결전을 벌일 것이다',
  };
  for (final scene in scenes.entries) {
    test('${scene.key} 예언', () async {
      await jump(scene.key);
      await expectProphecy(scene.value);
    });
  }

  test('흉성의 단서에서 먼저 석판을 얻으면 흉성의 증거를 안내한다', () async {
    await jump('2-14');
    session.gameOption.flags['TABLET_CLUE'] = true;
    await expectProphecy('당신은 흉성의 증거에서 나머지 석판을 찾을 것이다');
  });

  test('라스트디치 의뢰 단계가 4인 저장 상태에서도 성주에게 안내한다', () async {
    await jump('2-16');
    session.gameOption.variables['LASTDITCH_QUEST'] = 4;
    await expectProphecy(returnToLord);
  });

  test('3-49 크리스탈 사용 후 도시 건설과 주민 이주를 차례로 예언한다', () async {
    await jump('3-49');
    session.party.setPosition(45, 47); // 대본 좌표 (46,48)
    engine.usedItemKey = 'crystal.chromatic';
    try {
      await engine.runMapMode(HDScriptMode.item);
    } finally {
      engine.usedItemKey = '';
    }
    await engine.executePendingNavigation();
    expect(session.gameOption.mapName, 'E3_Dome');
    expect(session.timer?.id, 2);
    await expectProphecy('당신은 에인션트 이블이 도시를 완성할 때까지 기다릴 것이다');

    session.party.world.calendar.advance(minutes: 20);
    await HDFieldRules().checkTimer();
    await engine.executePendingNavigation();
    expect(session.timer?.id, 3);
    await expectProphecy('당신은 배리언트 피플즈의 주민들이 이주해 오기를 기다릴 것이다');

    session.party.world.calendar.advance(minutes: 30);
    await HDFieldRules().checkTimer();
    await engine.executePendingNavigation();
    expect(session.gameOption.flag('REFUGE_BUILT'), isTrue);
    await expectProphecy(returnToSurface);
  });

  for (final accept in [true, false]) {
    test('3-51 재회 ${accept ? "수락" : "거절"} 후에는 포위를 예언한다', () async {
      await jump('3-51');
      reunionChoice = accept ? 1 : 2;
      expect(session.timer?.id, 4);
      session.party.world.calendar.advance(minutes: 1);
      await HDFieldRules().checkTimer();
      expect(session.gameOption.flag('COMPANIONS_REUNITED'), accept);
      expect(session.timer?.id, 5);
      await expectProphecy(siege);
    });
  }
}
