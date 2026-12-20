import 'package:flutter_test/flutter_test.dart';
import 'package:lore_world/lore_world.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lore2026_app/application/field_magic.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/map_loader.dart';
import 'package:lore2026_app/application/map_navigation.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/save_manager.dart';
import 'package:lore2026_app/application/scripting/script_engine_adapter.dart';
import 'package:lore2026_app/application/window_manager.dart';
import 'package:lore2026_app/domain/game_option.dart';
import 'package:lore2026_app/domain/lighting/sight_calculator.dart';
import 'package:lore2026_app/domain/map/overview_terrain.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/domain/window/map_overview_window_data.dart';

import 'fake_hosts.dart';

void main() {
  setUp(() {
    HDHosts().bind(
      ui: ScriptedUi((_) => 1),
      movement: InstantMovement((_, _) {}),
      assets: DiskAssets(),
    );
  });
  tearDown(HDHosts().reset);

  for (final id in ['002', '046']) {
    test('가이아 테라 Map$id — 북쪽 산맥과 남쪽 바다의 세 수심', () async {
      final map = await HDMapLoader().loadMap('assets/maps/Map$id.json');
      final cells = HDOverviewCell.fromMap(map, kind: MapKind.field);
      HDOverviewCell at(int x, int y) => cells[y * map.width + x];

      expect(at(0, 0), HDOverviewCell.mountain);
      expect(at(50, 94), HDOverviewCell.water);
      expect(at(50, 95), HDOverviewCell.deepWater);
      expect(at(50, 99), HDOverviewCell.veryDeepWater);
    });
  }

  test('본편과 지하 별관 지도에서 통행 바닥과 숨은 사건은 어둡고 지역 경계의 색은 일정하다', () async {
    final infos = await HDMapNavigation().infos();
    expect(infos, contains('E1_LoreCellar'));
    expect(infos, contains('E1_TelekinesisLab'));
    expect(infos.length, 70);
    for (final info in infos.values) {
      final map = (await HDMapNavigation().loadByName(info.name))!.json!;
      final kind = HDSightCalculator.mapKindOf(info.type);
      final all = HDOverviewCell.fromMap(map, kind: kind);
      for (var i = 0; i < all.length; i++) {
        final action = HDTileProperties.getUnitAction(map.data[i]);
        if (action == HDTileAction.move ||
            action == HDTileAction.event ||
            action == HDTileAction.cliff) {
          final rgb = all[i].argb;
          if ([rgb >> 16 & 255, rgb >> 8 & 255, rgb & 255].any((v) => v > 80)) {
            fail('${info.name} 칸 $i: $action / ${all[i]}');
          }
        }
      }
      if (!info.isGround) {
        final window = HDMapOverviewWindow.local(map, 0, 0, info.title, kind);
        expect((window.columns, window.rows), (map.width, map.height));
        continue;
      }
      for (final (x, y) in [
        (0, 0),
        (map.width ~/ 2, map.height ~/ 2),
        (map.width - 1, map.height - 1),
      ]) {
        final window = HDMapOverviewWindow.continent(map, x, y, info.title, []);
        expect(window.columns, lessThanOrEqualTo(41));
        expect(window.rows, lessThanOrEqualTo(31));
        for (var row = 0; row < window.rows; row++) {
          final start = (row + window.area.top) * map.width + window.area.left;
          expect(
            window.cells.skip(row * window.columns).take(window.columns),
            all.skip(start).take(window.columns),
            reason: info.name,
          );
        }
      }
    }
  });

  test('실제 입구를 지난 뒤 대륙의 방문 목록에 남고 저장 후 복구된다', () async {
    SharedPreferences.setMockInitialValues({});
    final session = HDGameSession();
    await session.init();
    session.resetToTitle();
    await session.loadMapFromFile('E3_Ground2');
    final engine = HDScriptEngine();
    engine.setTargetPos(30, 81); // 가이아 테라성 (31,82)
    engine.setScriptMode(HDTileAction.enter.scriptMode);
    await engine.run();
    await engine.executePendingNavigation();
    expect(session.mapInfo?.name, 'E3_Gaea');
    expect(await HDSaveManager.saveGame(1), isTrue);
    session.resetToTitle();
    expect(session.gameOption.visitedPlaces.on('E3_Ground2'), isEmpty);
    expect(await HDSaveManager.loadGame(1), isTrue);
    await session.loadMapFromFile('E3_Ground2');
    session.party.setPosition(80, 10);
    final shown = HDFieldMagic().showMap();
    final window = HDWindowManager().windows.single as HDMapOverviewWindow;
    expect(window.places!.single, (title: '가이아 테라성', x: 30, y: 81));
    expect(window.directionTo(window.places!.single), '남서쪽');
    expect(window.columns, 41);
    window.close();
    await shown;
    expect(HDGameOption.fromJson({}).visitedPlaces.on('E3_Ground2'), isEmpty);
  });
}
