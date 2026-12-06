import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/map_loader.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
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
      final cells = HDOverviewCell.fromMap(map);
      int at(int x, int y) => cells[y * map.width + x];

      expect(at(0, 0), HDOverviewCell.mountain);
      expect(at(50, 94), HDOverviewCell.water);
      expect(at(50, 95), HDOverviewCell.deepWater);
      expect(at(50, 99), HDOverviewCell.veryDeepWater);
    });
  }
}
