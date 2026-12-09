import 'dart:math';

import 'package:bonfire/bonfire.dart' show Flame;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/map_navigation.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/title_replay.dart';
import 'package:lore2026_app/domain/map/tile_properties.dart';
import 'package:lore2026_app/presentation/screens/title_replay_view.dart';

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

  for (final count in [6, TitleReplayScene.scenes.length]) {
    test('$count scenes exclude the five most recently played scenes', () {
      final rotation = TitleReplayRotation(
        TitleReplayScene.scenes.take(count),
        random: Random(42),
      );
      final recent = <TitleReplayScene>[];
      for (var play = 0; play < 60; play++) {
        final scene = rotation.pickNext()!;
        expect(recent, isNot(contains(scene)));
        rotation.recordPlayed(scene);
        recent.add(scene);
        if (recent.length > 5) recent.removeAt(0);
      }
    });
  }

  for (final count in [1, 2, 3, 4, 5]) {
    test('$count scenes all play once per shuffled round', () {
      final scenes = TitleReplayScene.scenes.take(count).toList();
      final rotation = TitleReplayRotation(scenes, random: Random(42));
      TitleReplayScene? previous;
      for (var round = 0; round < 10; round++) {
        final played = <TitleReplayScene>[];
        for (var play = 0; play < count; play++) {
          final scene = rotation.pickNext()!;
          if (count > 1) expect(scene, isNot(same(previous)));
          rotation.recordPlayed(scene);
          played.add(scene);
          previous = scene;
        }
        expect(played, unorderedEquals(scenes));
      }
    });
  }

  testWidgets(
    'replay advances after five loops and briefly shows names when enabled',
    (tester) async {
      HDHosts().bind(
        ui: ScriptedUi((_) => 0),
        movement: InstantMovement((_, _) {}),
        assets: _ReplayTestAssets(),
      );
      await tester.runAsync(() async {
        await Flame.images.loadAll([
          'Lore_A5.png',
          'Lore_B.png',
          'lore_sprite_transparent.png',
        ]);
      });
      Future<void> showReplay({bool showLocation = false}) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox.expand(
            child: TitleReplayView(showLocation: showLocation),
          ),
        ),
      );
      final caption = find.textContaining('배리언트 피플즈성 ·');
      await showReplay();
      final paint = find.descendant(
        of: find.byType(TitleReplayView),
        matching: find.byType(CustomPaint),
      );
      CustomPainter? painter() => tester.widget<CustomPaint>(paint).painter;

      await tester.pump();
      var current = painter();
      expect(current, isNotNull);

      await tester.pump(const Duration(milliseconds: 500));
      expect(caption, findsNothing);
      await showReplay(showLocation: true);
      expect(caption, findsOneWidget);
      await showReplay();
      expect(caption, findsNothing);
      await showReplay(showLocation: true);
      await tester.pump(const Duration(milliseconds: 2000));
      expect(caption, findsNothing);
      await tester.pump(const Duration(seconds: 4));
      expect(caption, findsNothing);
      await tester.pump(const Duration(milliseconds: 22500));

      // The fixture has one walkable tile. Each Valiant scene stops four times
      // for 1.5 seconds, giving a 6-second loop and a 30-second scene.
      for (var transition = 0; transition < 2; transition++) {
        expect(painter(), same(current));
        await tester.pump(const Duration(milliseconds: 1001));
        await tester.pump();
        expect(painter(), isNot(same(current)));
        current = painter();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(caption, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 28500));
        expect(caption, findsNothing);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  for (final scene in TitleReplayScene.scenes) {
    test(
      '${scene.mapName} at ${scene.stops.first.cell} walks a closed route, including after a terrain edit',
      () async {
        final map = (await HDMapNavigation().loadByName(scene.mapName))!.json!;
        final original = scene.plan(map);
        expect(
          original
              .where((s) => s.from == s.to)
              .map((s) => (s.to, s.facing, s.ms)),
          [
            ...scene.stops.skip(1),
            scene.stops.first,
          ].map((stop) => (stop.cell, stop.facing, stop.ms)),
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

class _ReplayTestAssets extends DiskAssets {
  @override
  Future<String> loadString(String path) async => switch (path) {
    'assets/maps/MapInfos.json' => '[]',
    'assets/maps/E1_Valiant.json' => '{"width":1,"height":1,"data":[0]}',
    _ => '{"width":1,"height":1,"data":[72]}',
  };
}
