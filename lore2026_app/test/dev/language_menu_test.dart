import 'package:flutter_test/flutter_test.dart';
import 'package:lore2026_app/application/dev/dev_jump.dart';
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
    final choices = [1, 2, 1, 3, 4, 5, 6, 7, 8, 0];
    const sample = '돌아가라!';
    final ui = ScriptedUi((items) {
      if (items.first.startsWith('[개발] 무엇을')) {
        return items.indexOf('종족 언어 설정');
      }
      for (var i = 0; i < keys.length; i++) {
        final learned = option.flag(keys[i]);
        expect(items[i + 1], startsWith(learned ? '[습득]' : '[미습득]'));
        if (i >= 6) {
          expect(
            items[i + 1],
            endsWith(learned ? sample : encodeDraconian(sample)),
          );
        }
        if (i == 4 || i == 5) {
          expect(
            items[i + 1],
            endsWith(learned ? sample : encodeKobold(sample)),
          );
        }
        if (i == 2 || i == 3) {
          expect(
            items[i + 1],
            endsWith(learned ? sample : encodeTroll(sample)),
          );
        }
        if (i < 2) {
          expect(items[i + 1], endsWith(learned ? sample : encodeOrc(sample)));
        }
      }
      return choices.isEmpty ? items.indexOf('닫기') : choices.removeAt(0);
    });
    HDHosts().bind(
      ui: ui,
      movement: InstantMovement(session.party.move),
      assets: DiskAssets(),
    );
    await HDDevJump().showDevMenu();
    expect(choices, isEmpty);
    expect(
      option.flags.keys,
      unorderedEquals(['ORC_GATE_OPEN', ...keys.skip(1)]),
    );
    await HDDevJump().showDevMenu();
    expect(
      option.flags.keys,
      unorderedEquals(['ORC_GATE_OPEN', ...keys.skip(1)]),
    );
  });
}
