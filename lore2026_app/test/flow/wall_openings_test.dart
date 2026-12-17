import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/tile_event_dispatcher.dart';
import 'package:lore2026_app/domain/lighting/wall_sight.dart';
import 'package:lore2026_app/domain/map/map_model.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';

import 'fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final session = HDGameSession();
  final party = session.party;
  late ScriptedUi ui;

  setUp(() async {
    ui = ScriptedUi((_) => 1);
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(party.move),
      assets: DiskAssets(),
    );
    await session.init();
    final dev = HDDevJump();
    await dev.jump((await dev.book(1))!, '1-01');
    await HDScriptEngine().executePendingNavigation();
  });
  tearDown(HDHosts().reset);

  Future<String> interact(int x, int y, int dx, int dy) async {
    ui.lines.clear();
    party
      ..setPosition(x - 1, y - 1)
      ..setFace(dx, dy);
    final before = party.world.calendar.totalSeconds;
    await HDTileEventDispatcher().check(
      map: session.map,
      party: party,
      host: ui,
      x: party.x + dx,
      y: party.y + dy,
      isInteraction: true,
    );
    expect((party.x + 1, party.y + 1), (x, y));
    expect(party.world.calendar.totalSeconds, before);
    return ui.plainLines.join(' ');
  }

  test('카운터 양쪽 주인과 창 건너 주민의 CM2 대화가 실제 인물 좌표에서 열린다', () async {
    for (final x in [13, 18]) {
      expect(await interact(x, 29, 0, -1), contains('LORE 주점'));
    }
    expect(await interact(14, 29, 0, -1), isEmpty);
    expect(await interact(19, 51, 0, 1), contains('창시자'));
    expect(await interact(22, 50, 1, 0), contains('힘내게'));
    expect(await interact(22, 54, 1, 0), contains('자랑스럽게'));
    expect(await interact(40, 19, 0, -1), isEmpty);
  });

  test('일반 벽, 비스듬한 접근, 연속 창살, 대화 이외의 사건은 넘지 않는다', () async {
    final map = session.map!;
    final wall = map.getUnit(12, 27)!;
    final npc = map.getUnit(12, 26)!;
    wall.opening = null;
    session.party.world.buffs.clairvoyanceSteps = 1;
    expect(await interact(13, 29, 0, -1), isEmpty);
    session.party.world.buffs.clairvoyanceSteps = 0;
    wall.opening = (ground: 82, kind: WallOpening.bars);
    expect(await interact(13, 29, 0, -1), contains('LORE 주점'));
    expect(await interact(12, 29, 1, -1), isEmpty);
    session.currentMapCm2Path = null;
    map.events.add(
      MapEvent(
        id: 1,
        name: 'TALK',
        note: '',
        x: 12,
        y: 26,
        dialogLines: ['응답'],
      ),
    );
    expect(await interact(13, 29, 0, -1), '응답');
    for (final action in [
      HDTileAction.sign,
      HDTileAction.enter,
      HDTileAction.event,
    ]) {
      HDTileProperties.setUnitAction(npc, action);
      expect(await interact(13, 29, 0, -1), isEmpty);
    }
    final second = map.getUnit(12, 28)!;
    second
      ..ixTile = 82
      ..opening = wall.opening;
    HDTileProperties.setUnitAction(npc, HDTileAction.talk);
    expect(await interact(13, 30, 0, -1), isEmpty);
  });

  test('네 로어성의 배치는 세이브 복원 후에도 통행을 막고 시선을 통과시킨다', () async {
    final sight = HDWallSight(radius: 5, tileSize: 32);
    for (final name in [
      'E1_CastleLore',
      'E2_CastleLore',
      'E3_Lore',
      'E3_Dark',
    ]) {
      expect(await session.loadMapFromFile(name), isTrue);
      session.setNewMap(MapModel.fromJson(session.map!.toJson()));
      final map = session.map!;
      final openings = map.data.where((u) => map.openingFor(u) != null);
      expect(openings.length, 4 + 8 + 6 + 3);
      for (final u in openings) {
        expect(HDTileProperties.isUnitPassable(u, walkOnWater: 1), isFalse);
      }
      for (final (x, dx) in [(45, -1), (58, 1)]) {
        for (final y in [10, 15]) {
          expect(map.openingFor(map.getUnit(x - 1, y - 1)), WallOpening.bars);
          sight.update(map, x - 1 - dx, y - 1);
          expect(sight.brightness(x - 1.0 + dx, y - 1.0), 1);
          expect(sight.brightness(x - 1.0 + dx, y - 3.0), 0);
        }
      }
      if (name == 'E3_Lore') {
        // 카노푸스 연출에서 감방 문을 열었다 다시 닫는다.
        final door = map.getUnit(44, 9)!;
        session.tileTable.entry(name, 44).applyTo(door);
        expect(map.openingFor(door), isNull);
        expect(HDTileProperties.isUnitPassable(door), isTrue);
        session.tileTable.entry(name, 7).applyTo(door);
        expect(map.openingFor(door), WallOpening.bars);
        expect(HDTileProperties.isUnitPassable(door), isFalse);
      }
      sight.update(map, 39, 18);
      expect(sight.brightness(39, 14), 0);
      for (var y = 26; y <= 28; y++) {
        expect(map.openingFor(map.getUnit(10, y)), WallOpening.counterLeft);
        expect(map.openingFor(map.getUnit(19, y)), WallOpening.counterRight);
        sight.update(map, 9, y);
        expect(sight.brightness(11, y.toDouble()), 1);
        sight.update(map, 20, y);
        expect(sight.brightness(18, y.toDouble()), 1);
      }
      for (final x in [12, 17]) {
        sight.update(map, x, 28);
        expect(sight.brightness(x.toDouble(), 26), 1);
        expect(
          HDTileProperties.getUnitAction(map.getUnit(x, 26)),
          HDTileAction.talk,
        );
      }
      map.tileOverrides[82] = 84;
      expect(sight.update(map, 17, 28), isTrue);
      expect(sight.brightness(17, 26), 0);
      map.tileOverrides.clear();
      map.setTile(17, 27, 84);
      expect(map.openingFor(map.getUnit(17, 27)), isNull);
      sight.update(map, 17, 28);
      expect(sight.brightness(17, 26), 0);
    }
  });
}
