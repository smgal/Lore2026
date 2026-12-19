import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/battle_bridge/lore_bridge.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
import 'package:lore2026_app/application/dev/dev_scenes.dart';

void main() {
  test('장면의 일행과 전투 자원을 내보낸다', () {
    const source = 'assets/dev/ep3.json';
    final book = DevSceneBook.parse(File(source).readAsStringSync());
    final dir = Directory('../tools/battleSimulator/examples')
      ..createSync(recursive: true);
    for (final id in ['3-10', '3-12']) {
      final world = HDDevJump.buildWorld(book.episode, book.resolve(id));
      final setup = LoreBridge.setupOf(
        world,
        enemyKeys: const [],
        overrides: const {},
        seed: 1,
        isRandomEncounter: true,
      );
      expect(setup.party.where((c) => !c.isAssistant), hasLength(5));
      File('${dir.path}/$id.json').writeAsStringSync(
        '${const JsonEncoder.withIndent("  ").convert({'source': source, 'scene': id, 'setup': setup.toJson()})}\n',
      );
    }
  });
}
