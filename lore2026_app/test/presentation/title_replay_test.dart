import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/map_navigation.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/title_replay.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';

import '../flow/fake_hosts.dart';

void main() {
  setUp(() {
    HDHosts().bind(
      ui: ScriptedUi((_) => 0),
      movement: InstantMovement((_, _) {}),
      assets: DiskAssets(),
    );
    HDMapNavigation().invalidate();
  });
  tearDown(() => HDHosts().reset());

  for (final scene in TitleReplayScene.scenes) {
    test(
      '${scene.mapName} walks a closed route, including after a terrain edit',
      () async {
        final map = (await HDMapNavigation().loadByName(scene.mapName))!.json!;
        final original = scene.plan(map);
        expect(
          original.where((s) => s.from == s.to).map((s) => s.to),
          [...scene.stops.skip(1), scene.stops.first].map((stop) => stop.cell),
        );

        final blocked = scene.stops[1].cell;
        HDTileProperties.setUnitAction(
          map.getUnit(blocked.x, blocked.y)!,
          HDTileAction.none,
        );
        final edited = scene.plan(map);
        expect(edited, isNotEmpty);
        expect(edited.last.to, edited.first.from);
        expect(edited.any((s) => s.from != s.to), isTrue);
        var position = edited.first.from;
        for (final step in edited) {
          expect(step.from, position);
          expect(step.to, isNot(blocked));
          final Point<int> delta = step.to - step.from;
          expect(delta.x.abs() + delta.y.abs(), lessThanOrEqualTo(1));
          expect(
            HDTileProperties.getUnitAction(map.getUnit(step.to.x, step.to.y)),
            HDTileAction.move,
          );
          position = step.to;
        }
      },
    );
  }
}
