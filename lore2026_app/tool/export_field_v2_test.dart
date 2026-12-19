import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/battle_bridge/lore_bridge.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_scenes.dart';

// One scene per selected CM2 field table. Exclude the two v1 source scenes.
const _scenes = [
  '1-06',
  '1-13',
  '1-19',
  '1-23',
  '1-26',
  '1-30',
  '1-34',
  '1-41',
  '1-42',
  '1-44',
  '1-50',
  '2-11',
  '2-14',
  '2-15',
  '2-24',
  '2-31',
  '2-32',
  '2-38',
  '3-16',
  '3-17',
  '3-19',
  '3-23',
  '3-31',
  '3-49',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('v2 필드 조우용 장면, 조우 범위와 기본 자원을 내보낸다', () {
    final rows = <String, dynamic>{};
    for (final ep in [1, 2, 3]) {
      final book = DevSceneBook.parse(
        File('assets/dev/ep$ep.json').readAsStringSync(),
      );
      for (final id in _scenes.where((s) => s.startsWith('$ep-'))) {
        final state = book.resolve(id);
        final scene = state.scene;
        final script = scene.map.substring(3);
        final cm2 = File('assets/ep$ep/$script.cm2').readAsStringSync();
        final adds = RegExp(
          r'^\s*Encounter::Add\((\d+)(?:,\s*(\d+))?\)\s*$',
          multiLine: true,
        ).allMatches(cm2);
        final add = adds.single;
        final from = int.parse(add[1]!);
        final to = int.parse(add[2] ?? add[1]!);
        expect(
          cm2.substring(add.end).trimLeft(),
          startsWith('Encounter::Enable(1)'),
          reason: id,
        );
        // These are the FLAG_MAP gates on the six selected episode 3 scripts.
        final disabledBy = switch (script) {
          'Ground3' || 'Vesper' || 'TrolTown' => 'TROLL_KING_DEAD',
          'Ground4' => 'KOBOLD_SEALED',
          'Ground5' => 'DRACONIAN_DESTROYED',
          _ => null,
        };
        if (disabledBy != null) {
          expect(
            cm2.substring(0, add.start),
            contains('Flag::IsSet("$disabledBy")'),
          );
          expect(state.flags, isNot(contains(disabledBy)), reason: id);
        }
        if (script == 'UnderGrd') expect(state.vars['ALLEGIANCE'], isNot(1));
        final world = HDDevJump.buildWorld(ep, state);
        final setup = LoreBridge.setupOf(
          world,
          enemyKeys: const [],
          overrides: const {},
          seed: 0,
          isRandomEncounter: true,
        );
        rows[id] = {
          'title': scene.title,
          'script': script,
          'pool': [for (var i = from; i <= to; i++) i],
          'maxEnemies': world.options.maxEnemies.clamp(3, 8),
          'setup': setup.toJson(),
        };
      }
    }
    final file = File('../tools/battleSimulator/out/field-scenes.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(rows));
  });
}
