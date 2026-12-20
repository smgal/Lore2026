import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_mode.dart';
import 'package:lore2026_app/application/field_rules.dart';
import 'package:lore2026_app/application/game_reload_exception.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/telekinesis.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/application/title_flow.dart';
import 'package:lore2026_app/domain/map/telekinesis.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final party = session.party;
  late ScriptedUi ui;

  setUp(() async {
    ui = ScriptedUi(
      (items) => switch (items.first) {
        // 게임 오버로 제목에 돌아오면 새 판을 시작하지 않고 메뉴를 닫는다.
        HDTitleFlow.trilogyTitle when ui.menus.length > 1 =>
          throw GameReloadException(),
        HDTitleFlow.trilogyTitle => items.indexOf(HDTitleFlow.cellarLabel),
        '어떻게 하시겠습니까?' => 2,
        _ => 1,
      },
    );
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(party.move),
      assets: DiskAssets(),
    );
    await session.init();
    session.resetToTitle();
  });
  tearDown(() {
    HDDevMode().enabled = false;
    HDHosts().reset();
  });

  (int, int) position() => (party.x + 1, party.y + 1);
  HDTileAction action(int x, int y) =>
      HDTileProperties.getUnitAction(session.map!.getUnit(x - 1, y - 1));

  Future<void> trigger(int x, int y, {bool interact = false}) =>
      HDTileEventDispatcher().check(
        map: session.map,
        party: party,
        host: ui,
        x: x - 1,
        y: y - 1,
        isInteraction: interact,
      );

  Future<void> stairs(int x, int y) async {
    expect(action(x, y), HDTileAction.enter);
    party.setFace(x - 1 - party.x, y - 1 - party.y);
    await trigger(x, y, interact: true);
    await HDScriptEngine().executePendingNavigation();
  }

  // CM2 좌표로 꺾이는 지점만 지정하고 그 사이의 모든 칸을 실제로 밟는다.
  Future<void> walk(List<(int, int)> route) async {
    for (final (x, y) in route) {
      expect(party.x + 1 == x || party.y + 1 == y, isTrue);
      while (position() != (x, y)) {
        final dx = (x - 1 - party.x).sign;
        final dy = (y - 1 - party.y).sign;
        final nx = party.x + dx, ny = party.y + dy;
        final unit = session.map!.getUnit(nx, ny);
        expect(
          HDTileProperties.isUnitPassable(unit),
          isTrue,
          reason: '막힌 칸 (${nx + 1}, ${ny + 1})',
        );
        party.move(dx, dy);
        await trigger(nx + 1, ny + 1);
        expect(position(), (nx + 1, ny + 1), reason: ui.lines.lastOrNull);
      }
    }
  }

  for (final dev in [false, true]) {
    test('제목에서 샘플 시작과 계단 왕복 (개발자 모드 $dev)', () async {
      HDDevMode().enabled = dev;
      await HDTitleFlow().run();
      await HDScriptEngine().executePendingNavigation();
      expect(session.mapInfo!.name, 'E1_LoreCellar');
      expect(position(), (25, 43));
      expect(party.world.protagonist!.fieldEspSkill, 100);
      await stairs(25, 44);
      expect(session.mapInfo!.name, 'E1_CastleLore');
      expect(position(), (42, 27));
      expect(action(42, 27), HDTileAction.move);
      expect(session.map!.getUnit(41, 25)!.ixTile, 65);
      expect(action(53, 28), HDTileAction.move);
      await stairs(42, 26);
      expect(session.mapInfo!.name, 'E1_LoreCellar');
      expect(position(), (25, 43));
      await stairs(25, 44);
      expect(session.mapInfo!.name, 'E1_CastleLore');
      expect(position(), (42, 27));
    });
  }

  test('샘플 시작 직후 연습 상자를 움직이고 숨은 발판을 확인한 뒤 실험실로 이동한다', () async {
    await HDTitleFlow().run();
    await HDScriptEngine().executePendingNavigation();
    expect(position(), (25, 43));
    final world = party.world;
    final hero = world.protagonist!;
    final telekinesis = HDTelekinesis();
    final crate = telekinesis.objects.singleWhere((object) => object.id == 'foyer');
    expect(crate.position, (22, 42));
    expect(action(23, 43), HDTileAction.none);
    final available = telekinesis.plans(0);
    expect(available.map((plan) => plan.motion), containsAll(HDTelekinesisMotion.values));
    final push = available.singleWhere((plan) => plan.motion == HDTelekinesisMotion.push);
    expect(push.destination, (21, 42));
    final hp = hero.hp;
    final cost = world.fieldEspCost(hero, FieldEsp.telekinesis).hp;
    expect(telekinesis.cast(0, push)!.ok, isTrue);
    expect(hero.hp, hp - cost);
    expect(action(23, 43), HDTileAction.event);
    expect(world.castFieldEsp(0, FieldEsp.extrasensory).ok, isTrue);
    final potions = world.countOf(ItemKey.hpPotion);
    await walk([(23, 43)]);
    expect(session.gameOption.flag('CELLAR_TK_INTRO_DONE'), isTrue);
    expect(world.countOf(ItemKey.hpPotion), potions + 1);
    expect(telekinesis.reset(['foyer']), isFalse);
    await walk([(29, 43)]);
    await stairs(30, 43);
    expect(session.mapInfo!.name, 'E1_TelekinesisLab');
    expect(world.protagonist!.fieldEspSkill, 100);
    expect(telekinesis.objects.length, 6);
    await walk([(7, 20)]);
    await stairs(6, 20);
    expect(session.mapInfo!.name, 'E1_LoreCellar');
    expect(position(), (29, 43));
    expect(telekinesis.objects.single.position, (21, 42));
    expect(telekinesis.completed(telekinesis.objects.single), isTrue);
  });

  Future<void> scene(int episode, String id) async {
    final jump = HDDevJump();
    await jump.jump((await jump.book(episode))!, id);
    await HDScriptEngine().executePendingNavigation();
  }

  test('본편 이블 실과 흉성의 단서에서 공중 부상이 추락을 막는다', () async {
    for (final (ep, id, x, y) in [(1, '1-19', 25, 61), (2, '2-15', 12, 39)]) {
      await scene(ep, id);
      expect(action(x, y), HDTileAction.event);
      party.setPosition(x - 1, y);
      party.move(0, -1);
      await trigger(x, y);
      expect(position(), (x, y + 1));
      party.world.buffs.grant(FieldBuff.levitation);
      await walk([(x, y)]);
    }
  });

  test('이블 갓의 늪 레버는 늪 위를 걸을 때만 막힌다', () async {
    await scene(1, '1-42');
    party.setPosition(10, 39);
    party.world.buffs
      ..grant(FieldBuff.levitation)
      ..grant(FieldBuff.swampWalk);
    await trigger(11, 40);
    expect(session.gameOption.flag('EVILGOD_LEVER_W'), isFalse);
    party.world.buffs.swampWalk = 0;
    await trigger(11, 40);
    expect(session.gameOption.flag('EVILGOD_LEVER_W'), isTrue);
  });

  test('트롤 마을 계곡에서 공중 부상을 해제하면 추락한다', () async {
    await scene(3, '3-19');
    party.setPosition(25, 30);
    party.world.buffs.grant(FieldBuff.levitation);
    await walk([(26, 30)]);
    party.world.buffs.levitation = 0;
    await trigger(26, 30);
    expect(ui.plainLines, contains('일행은 계곡으로 떨어져 버렸다.'));
    expect(session.map, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(ui.menus.last.first, HDTitleFlow.trilogyTitle);
  });

  test('메이지가 지하 별관을 걸어서 세 봉인을 풀고 왕실 금고를 연다', () async {
    await HDTitleFlow().run();
    await HDScriptEngine().executePendingNavigation();
    final world = party.world;
    final hero = world.protagonist!;
    expect(hero.classId, ClassId.mage);
    expect(hero.skills[MageSkill.change], 30);
    expect(hero.fieldEspSkill, 100);
    expect(world.castChange(0, 4).ok, isFalse);
    expect(action(25, 33), HDTileAction.none);

    await walk([(25, 35), (13, 35)]);
    party.move(-1, 0);
    await trigger(12, 35);
    expect(position(), (13, 35));
    expect(world.castChange(0, 3).ok, isTrue);
    expect(world.castFieldEsp(0, FieldEsp.extrasensory).ok, isTrue);
    await walk([
      (7, 35),
      (7, 33),
      (8, 33),
      (8, 29),
      (6, 29),
      (6, 25),
      (7, 25),
      (14, 25),
      (14, 17),
    ]);
    expect(session.gameOption.flag('CELLAR_WEIGHT_DOWN'), isFalse);
    await walk([(7, 17)]);
    expect(world.buffs.canLevitate, isFalse);
    await walk([(14, 17)]);
    expect(session.gameOption.flag('CELLAR_WEIGHT_DOWN'), isTrue);
    expect(world.castChange(0, 3).ok, isTrue);
    await walk([
      (14, 8),
      (11, 8),
      (14, 8),
      (14, 25),
      (7, 25),
      (6, 25),
      (6, 29),
      (8, 29),
      (8, 35),
      (35, 35),
      (35, 37),
      (34, 37),
      (34, 39),
    ]);
    expect(session.gameOption.flag('CELLAR_SEAL_W'), isTrue);

    expect(action(34, 40), HDTileAction.water);
    await HDFieldRules().refuseWater();
    expect(ui.plainLines.last, contains('수면'));
    await walk([(34, 37), (35, 37), (35, 35), (39, 35), (39, 32)]);
    expect(action(34, 40), HDTileAction.event);
    await walk([
      (39, 33),
      (35, 33),
      (35, 37),
      (34, 37),
      (34, 44),
      (37, 44),
      (34, 44),
      (34, 37),
      (35, 37),
      (35, 33),
      (45, 33),
      (45, 21),
    ]);
    expect(session.gameOption.flag('CELLAR_CANAL_CROSSED'), isTrue);
    expect(world.castFieldEsp(0, FieldEsp.clairvoyance).ok, isTrue);
    expect(world.castFieldEsp(0, FieldEsp.extrasensory).ok, isTrue);
    await walk([
      (43, 21),
      (43, 19),
      (45, 19),
      (45, 13),
      (45, 19),
      (43, 19),
      (43, 21),
      (38, 21),
      (38, 16),
      (38, 21),
      (35, 21),
      (35, 26),
      (41, 26),
    ]);
    expect(session.gameOption.flag('CELLAR_SEAL_E'), isTrue);
    expect(action(25, 33), HDTileAction.none);

    await walk([
      (35, 26),
      (35, 21),
      (45, 21),
      (45, 33),
      (39, 33),
      (39, 35),
      (19, 35),
      (19, 18),
      (23, 18),
      (23, 13),
      (27, 13),
      (27, 6),
      (25, 6),
    ]);
    expect(session.gameOption.flag('CELLAR_SEAL_N'), isTrue);
    expect(action(25, 33), HDTileAction.move);
    final gold = world.gold;
    await walk([
      (25, 18),
      (19, 18),
      (19, 35),
      (25, 35),
      (25, 26),
      (23, 26),
      (27, 26),
    ]);
    expect(world.gold, gold + 3000);
    expect(world.consumables[ItemKey.flyingBoots], 2);
    expect(world.consumables[ItemKey.seeingOrb], 3);
    await walk([(25, 26), (25, 43)]);
    await stairs(25, 44);
    await stairs(42, 26);
    expect(action(25, 33), HDTileAction.move);
    expect(action(34, 40), HDTileAction.event);
  });
}
