import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/battle_bridge/lore_bridge.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_scenes.dart';

void main() {
  test('v3 추가 장면의 일행과 활성 조우 범위를 확인한다', () {
    final scenes = <String, dynamic>{};
    for (final (id, script, gate, from, to) in const [
      ('2-45', 'Pyramid', null, 1, 20),
      ('3-20', 'TrolTown', 'TROLL_KING_DEAD', 31, 32),
      ('3-26', 'Kobold', 'KOBOLD_SEALED', 35, 37),
    ]) {
      final ep = int.parse(id[0]);
      final book = DevSceneBook.parse(
        File('assets/dev/ep$ep.json').readAsStringSync(),
      );
      final state = book.resolve(id);
      expect(state.scene.map, 'E${ep}_$script');
      final cm2 = File('assets/ep$ep/$script.cm2').readAsStringSync();
      expect(cm2, contains('Encounter::Add($from, $to)'));
      expect(cm2, contains('Encounter::Enable(1)'));
      if (gate != null) {
        expect(cm2, contains('Flag::IsSet("$gate")'));
        expect(state.flags, isNot(contains(gate)));
      }
      final world = HDDevJump.buildWorld(ep, state);
      final setup = LoreBridge.setupOf(
        world,
        enemyKeys: const [],
        overrides: const {},
        seed: 0,
        isRandomEncounter: true,
      );
      expect(setup.party.where((c) => !c.isAssistant), hasLength(5));
      scenes[id] = {
        'title': state.scene.title,
        'script': script,
        'pool': [for (var i = from; i <= to; i++) i],
        'maxEnemies': world.options.maxEnemies.clamp(3, 8),
        'setup': setup.toJson(),
      };
    }
    final file = File('../tools/battleSimulator/out/risk-scenes.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(scenes));
  });
}
