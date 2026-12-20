import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/save_manager.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/telekinesis.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/telekinesis.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore_world/lore_world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final telekinesis = HDTelekinesis();
  final party = session.party;
  final engine = HDScriptEngine();
  late ScriptedUi ui;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ui = ScriptedUi((_) => 1);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(party.move),
      assets: DiskAssets(),
    );
    await session.init();
    final dev = HDDevJump();
    await dev.jump((await dev.book(1))!, '1-61');
    await engine.executePendingNavigation();
    expect(session.gameOption.mapName, 'E1_TelekinesisLab');
    expect(telekinesis.objects.length, 6);
  });

  tearDown(HDHosts().reset);

  HDTelekineticObject object(String id) =>
      telekinesis.objects.singleWhere((o) => o.id == id);
  HDTelekinesisPlan plan(String id, HDTelekinesisMotion motion) => telekinesis
      .plans(0)
      .singleWhere((p) => p.object.id == id && p.motion == motion);

  Future<void> trigger(int x, int y) async {
    party.setPosition(x, y);
    await HDTileEventDispatcher().check(
      map: session.map,
      party: party,
      host: ui,
      x: x,
      y: y,
    );
  }

  test('밀기와 당기기 방향표 및 무게·사거리 숙련도 경계', () {
    for (final (x, y) in [(4, -1), (-4, 1), (2, 1), (1, 2)]) {
      for (final motion in HDTelekinesisMotion.values) {
        final target = telekinesisDestination((0, 0), (x, y), motion);
        expect(telekinesisDistance(target, (x, y)), 1);
      }
    }
    expect(telekinesisDestination((0, 0), (4, -1), HDTelekinesisMotion.pull), (
      3,
      -1,
    ));
    expect(telekinesisDestination((0, 0), (2, 1), HDTelekinesisMotion.push), (
      3,
      2,
    ));
    expect(telekinesisRange(49), 2);
    expect(telekinesisRange(50), 4);
    expect(object('a').permits(9, HDTelekinesisMotion.push), isFalse);
    expect(object('a').permits(10, HDTelekinesisMotion.push), isTrue);
    expect(object('a').permits(29, HDTelekinesisMotion.pull), isFalse);
    expect(object('a').permits(30, HDTelekinesisMotion.pull), isTrue);
    expect(object('medium').permits(69, HDTelekinesisMotion.push), isFalse);
    expect(object('medium').permits(70, HDTelekinesisMotion.push), isTrue);
    expect(object('heavy').permits(89, HDTelekinesisMotion.push), isFalse);
    expect(object('heavy').permits(90, HDTelekinesisMotion.push), isTrue);
  });

  test('상자 밀고 원위치 초기화 후 보상을 얻으면 배치가 고정된다', () async {
    final hero = party.world.protagonist!..fieldEspSkill = 10;
    party.setPosition(7, 11);
    final hp = hero.hp;
    final price = party.world.fieldEspCost(hero, FieldEsp.telekinesis).hp;
    final initial = object('crate');
    final source = session.map!.getUnit(8, 11)!;
    final ground = source.ixTile;
    final push = plan('crate', HDTelekinesisMotion.push);
    expect(push.destination, (9, 11));
    expect(telekinesis.cast(0, push)!.ok, isTrue);
    expect(hero.hp, hp - price);
    expect(source.ixTile, ground);
    expect(source.ixObj0, 0);
    expect(HDTileProperties.getUnitAction(source), HDTileAction.move);
    expect(initial.position, (9, 11));
    expect(telekinesis.reset(['crate']), isTrue);
    expect(initial.position, (8, 11));
    expect(hero.hp, hp - price);
    expect(
      telekinesis.cast(0, plan('crate', HDTelekinesisMotion.push))!.ok,
      isTrue,
    );
    final gold = party.world.gold;
    await trigger(8, 8);
    expect(party.world.gold, gold + 500);
    expect(telekinesis.completed(initial), isTrue);
    expect(telekinesis.reset(['crate']), isFalse);
    await trigger(8, 8);
    expect(party.world.gold, gold + 500);
    expect(await HDSaveManager.saveGame(0), isTrue);
    expect(await HDSaveManager.loadGame(0), isTrue);
    expect(object('crate').position, (9, 11));
    expect(telekinesis.completed(object('crate')), isTrue);
    expect(await session.loadMapFromFile('E1_TelekinesisLab'), isTrue);
    await engine.runMapMode(HDScriptMode.map);
    expect(object('crate').position, (9, 11));
    expect(telekinesis.reset(['crate']), isFalse);
  });

  test('철창 너머 열쇠는 세 번 당겨 획득하며 중간 저장과 맵 재입장에도 복원된다', () async {
    party.world.protagonist!.fieldEspSkill = 50;
    party.setPosition(22, 12);
    expect(plan('key', HDTelekinesisMotion.pull).destination, (24, 12));
    expect(
      telekinesis.cast(0, plan('key', HDTelekinesisMotion.pull))!.ok,
      isTrue,
    );
    expect(object('key').position, (24, 12));
    expect(await HDSaveManager.saveGame(0), isTrue);
    expect(await HDSaveManager.loadGame(0), isTrue);
    expect(object('key').position, (24, 12));
    expect(await session.loadMapFromFile('E1_TelekinesisLab'), isTrue);
    await engine.runMapMode(HDScriptMode.map);
    expect(object('key').position, (24, 12));
    expect(
      telekinesis.cast(0, plan('key', HDTelekinesisMotion.pull))!.ok,
      isTrue,
    );
    expect(object('key').position, (23, 12));
    final acquire = plan('key', HDTelekinesisMotion.pull);
    expect(acquire.acquire, isTrue);
    expect(telekinesis.cast(0, acquire)!.ok, isTrue);
    expect(session.gameOption.flag('TK_LAB_KEY'), isTrue);
    expect(session.map!.getUnit(23, 12)!.ixObj0, 0);
    expect(HDTileProperties.isOpening(session.map!.getUnit(23, 12)), isTrue);
    expect(telekinesis.reset(['key']), isFalse);
    final potions = party.world.countOf(ItemKey.mpPotion);
    await trigger(21, 10);
    expect(party.world.countOf(ItemKey.mpPotion), potions + 2);
    await trigger(21, 10);
    expect(party.world.countOf(ItemKey.mpPotion), potions + 2);
    expect(await session.loadMapFromFile('E1_TelekinesisLab'), isTrue);
    await engine.runMapMode(HDScriptMode.map);
    expect(session.map!.getUnit(25, 12)!.ixObj0, 0);
    expect(telekinesis.completed(object('key')), isTrue);
  });

  test('인접한 물체는 충돌을 막고 다른 물체를 움직이지 않으며 함께 초기화할 수 있다', () {
    final hero = party.world.protagonist!..fieldEspSkill = 50;
    party.setPosition(13, 13);
    final possible = telekinesis
        .plans(0)
        .where((p) => ['a', 'b'].contains(p.object.id));
    expect(possible.map((p) => (p.object.id, p.motion)), [
      ('a', HDTelekinesisMotion.pull),
      ('b', HDTelekinesisMotion.push),
    ]);
    final pull = plan('a', HDTelekinesisMotion.pull);
    expect(telekinesis.cast(0, pull)!.ok, isTrue);
    expect(object('a').position, (14, 13));
    expect(object('b').position, (16, 13));
    final hp = hero.hp;
    expect(telekinesis.cast(0, pull), isNull);
    expect(hero.hp, hp);
    expect(
      telekinesis.cast(0, plan('b', HDTelekinesisMotion.pull))!.ok,
      isTrue,
    );
    expect(object('b').position, (15, 13));
    expect(telekinesis.reset(['a', 'b']), isTrue);
    expect(object('a').position, (15, 13));
    expect(object('b').position, (16, 13));
  });

  test('벽 너머와 대각선 모서리, 일반 사건 칸을 가로질러 조작할 수 없다', () {
    final map = MapModel()..init(12, 12);
    for (final unit in map.data) {
      unit.ixTile = 8;
    }
    session.mapRuntime.clear();
    session.setNewMap(map);
    party.world.protagonist!.fieldEspSkill = 100;
    party.setPosition(4, 4);
    map.getUnit(6, 5)!.ixObj0 = 100;
    final testObject = HDTelekineticObject(
      id: 'test',
      label: '상자',
      weight: HDTelekinesisWeight.light,
      key: false,
      canPush: true,
      canPull: true,
      sprite: 100,
      start: (6, 5),
      min: (4, 4),
      max: (8, 8),
      finish: (7, 6),
      completedFlag: 'TEST_TK_DONE',
    );
    expect(telekinesis.register(testObject), isTrue);
    expect(plan('test', HDTelekinesisMotion.push).destination, (7, 6));
    map.setTile(7, 5, 84);
    expect(
      telekinesis.plans(0).any((p) => p.motion == HDTelekinesisMotion.push),
      isFalse,
    );
    map.setTile(7, 5, 8);
    HDTileProperties.setUnitAction(map.getUnit(7, 6)!, HDTileAction.event);
    expect(
      telekinesis.plans(0).any((p) => p.motion == HDTelekinesisMotion.push),
      isFalse,
    );
    for (var y = 0; y < 12; y++) {
      map.setTile(5, y, 84);
    }
    party.world.buffs.clairvoyanceSteps = 50;
    expect(telekinesis.plans(0), isEmpty);
  });
}
