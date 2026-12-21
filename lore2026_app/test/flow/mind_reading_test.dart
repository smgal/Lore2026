import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final engine = HDScriptEngine();
  final party = session.party;
  late ScriptedUi ui;
  late int offerChoice;
  late int replacementChoice;

  setUp(() async {
    offerChoice = 1;
    replacementChoice = 1;
    ui = ScriptedUi(
      (items) => switch (items.first) {
        '어떻게 하겠습니까?' => offerChoice,
        '교체 시킬 인물은 누구입니까?' => replacementChoice,
        _ => 1,
      },
    );
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(party.move),
      assets: DiskAssets(),
    );
    await session.init();
  });

  tearDown(HDHosts().reset);

  Future<void> jump(String id) async {
    final dev = HDDevJump();
    final book = (await dev.book(int.parse(id[0])))!;
    await dev.jump(book, id);
    await engine.executePendingNavigation();
    expect(session.gameOption.mapName, book.byId(id)!.map);
    ui.lines.clear();
    ui.menus.clear();
  }

  Future<String> trigger(int x, int y, {bool talk = false}) async {
    ui.lines.clear();
    ui.menus.clear();
    party.setPosition(x - 1, talk ? y : y - 1);
    await HDTileEventDispatcher().check(
      map: session.map,
      party: party,
      host: ui,
      x: x - 1,
      y: y - 1,
      isInteraction: talk,
    );
    return ui.plainLines.join(' ');
  }

  bool offered() => ui.menus.any((items) => items.first == '어떻게 하겠습니까?');

  void leaveOneStep() {
    final w = party.world;
    w.protagonist!.fieldEspSkill = 40;
    expect(w.castFieldEsp(0, FieldEsp.mindReading).ok, isTrue);
    for (var i = 0; i < 4; i++) {
      w.step(
        const StepInput(terrain: Terrain.normal, encounters: false),
        rng: Random(1),
      );
    }
    expect(w.buffs.mindReadSteps, 1);
  }

  test('1-35 스피카는 교육, 독심 활성 상태, 탐험 숙련도와 잠재력을 모두 확인한다', () async {
    await jump('1-35');
    final w = party.world;
    final hero = w.protagonist!;
    expect(hero.family, Family.fighter);
    hero.fieldEspSkill = 40;
    expect(w.castFieldEsp(0, FieldEsp.mindReading).ok, isTrue);
    expect(await trigger(37, 31), contains('초자연력의 존재와 사용법'));
    expect(session.gameOption.flags['SPICA_TAUGHT'], isTrue);
    expect(w.espTrainingUnlocked, isTrue);
    expect(offered(), isFalse);

    w.buffs.mindReadSteps = 0;
    expect(await trigger(37, 31), contains('신속히 행동'));
    expect(offered(), isFalse);

    w.buffs.mindReadSteps = 1;
    hero.skills[FighterSkill.shield] = 100;
    hero.fieldEspSkill = 39;
    expect(await trigger(37, 31), contains('아직 당신의 능력으로는'));
    expect(offered(), isFalse);
    hero.fieldEspSkill = 40;
    hero.espPotentialOrigin = TraitOrigin.none;
    expect(await trigger(37, 31), contains('아직 당신의 능력으로는'));
    expect(offered(), isFalse);

    hero.espPotentialOrigin = TraitOrigin.innate;
    leaveOneStep();
    offerChoice = 2;
    expect(await trigger(37, 31), contains('나도 당신들을 도와'));
    expect(offered(), isTrue);
    expect(w.buffs.mindReadSteps, 1);
    expect(session.gameOption.flags['SPICA_OFFER_DONE'], isTrue);
    expect(w.hasRosterMember('spica'), isFalse);
    await trigger(37, 31);
    expect(offered(), isFalse);
  });

  test('스피카 교체 창을 취소하면 다시 제의하고 승낙 후 합류한다', () async {
    await jump('1-35');
    final w = party.world;
    expect(w.firstFreeCompanionSeat, isNull);
    await trigger(37, 31);
    leaveOneStep();
    replacementChoice = 0;
    expect(await trigger(37, 31), contains('나도 당신들을 도와'));
    expect(ui.menus.any((items) => items.first == '교체 시킬 인물은 누구입니까?'), isTrue);
    expect(w.hasRosterMember('spica'), isFalse);
    expect(session.gameOption.flags['SPICA_OFFER_DONE'], isNot(isTrue));
    replacementChoice = 1;
    await trigger(37, 31);
    expect(w.hasRosterMember('spica'), isTrue);
    expect(session.gameOption.flags['SPICA_OFFER_DONE'], isTrue);
  });

  test('2부 레굴루스는 첫 만남 이후 독심을 유지해야 합류를 제의한다', () async {
    await jump('2-44');
    final w = party.world;
    if (w.firstFreeCompanionSeat == null) w.dismiss(Seat.lastCompanion);
    session.gameOption.variables['REGULUS_RETURN_DAY'] =
        w.calendar.totalSeconds ~/ 86400 - 1;
    await engine.runMapMode(HDScriptMode.map);
    expect(await trigger(40, 13, talk: true), contains('오래간만'));
    expect(session.gameOption.flags['REGULUS_MET'], isTrue);
    expect(await trigger(40, 13, talk: true), contains('약초를 더 원한다면'));
    expect(offered(), isFalse);
    leaveOneStep();
    expect(await trigger(40, 13, talk: true), contains('나를 모험에 참가시켜 주게'));
    expect(w.hasRosterMember('regulus'), isTrue);
    expect(w.buffs.mindReadSteps, 1);
  });

  test('3부 은둔자는 드라콘 글과 독심이 필요하며 마지막 일반 걸음 이후에는 거절한다', () async {
    await jump('3-31');
    final w = party.world;
    leaveOneStep();
    expect(await trigger(8, 8), contains('금빛의 인어'));
    expect(session.gameOption.flags['DRACO_SPEECH'], isNot(isTrue));
    session.gameOption.flags['DRACO_SCRIPT'] = true;
    w.step(
      const StepInput(terrain: Terrain.normal, encounters: false),
      rng: Random(1),
    );
    expect(w.isMindReading, isFalse);
    expect(await trigger(8, 8), contains('귀찮아서'));
    expect(session.gameOption.flags['DRACO_SPEECH'], isNot(isTrue));
    leaveOneStep();
    expect(await trigger(8, 8), contains('자동 통역기'));
    expect(session.gameOption.flags['DRACO_SPEECH'], isTrue);
    expect(w.buffs.mindReadSteps, 1);
  });
}
