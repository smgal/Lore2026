import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_tools.dart';
import 'package:lore2026_app/application/game_session.dart';
import 'package:lore2026_app/application/ports/host_binding.dart';
import 'package:lore2026_app/application/scripting/draconian_text.dart';
import 'package:lore2026_app/application/scripting/kobold_text.dart';
import 'package:lore2026_app/application/scripting/troll_text.dart';
import 'package:lore2026_app/application/scripting/orc_text.dart';

import '../flow/fake_hosts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('종족 언어 설정에서 글·말을 독립적으로 바꾸고 CM2 예문을 즉시 확인한다', () async {
    final session = HDGameSession();
    final option = session.gameOption;
    option.flags['ORC_GATE_OPEN'] = true;
    addTearDown(option.reset);
    addTearDown(HDHosts().reset);
    const keys = [
      'ORC_SCRIPT',
      'ORC_SPEECH',
      'TROLL_SCRIPT',
      'TROLL_SPEECH',
      'KOBOLD_SCRIPT',
      'KOBOLD_SPEECH',
      'DRACO_SCRIPT',
      'DRACO_SPEECH',
    ];
    HDHosts().bind(
      ui: ScriptedUi((_) => 0),
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    for (final choice in [1, 2, 1, 3, 4, 5, 6, 7, 8]) {
      DevTools.toggleFlag(keys[choice - 1]);
      for (var i = 0; i < keys.length; i++) {
        final (_, flag, token) = DevTools.languages[i];
        expect(flag, keys[i]);
        final sample = i.isEven ? '가않감우 983으로?' : '이제, 앉을까!';
        final encode = [
          encodeOrc,
          encodeTroll,
          encodeKobold,
          encodeDraconian,
        ][i ~/ 2];
        expect(
          DevTools.sample(token),
          option.flag(flag) ? sample : encode(sample),
        );
      }
    }
    expect(
      option.flags.keys,
      unorderedEquals(['ORC_GATE_OPEN', ...keys.skip(1)]),
    );
  });
}
