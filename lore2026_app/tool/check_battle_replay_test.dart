import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lore_battle/lore_battle.dart';
import 'package:lore2026_app/application/battle_bridge/battle_runner.dart';
import '../test/flow/fake_hosts.dart';

void main() {
  test('자동 전투 재생의 명령, 매 단계 HP, 최종 정산을 앱과 대조', () async {
    final report = jsonDecode(
      File('../tools/battleSimulator/out/replay.json').readAsStringSync(),
    );
    final replay = report['replay'];
    final setup = BattleSetup.fromJson(replay['setup']);
    final steps = (replay['log'] as List)
        .where((e) => e['step'] != null)
        .iterator;
    final shadow = Battle(setup);
    late BattleView view;
    var commands = 0;
    final runner = HDBattleRunner(
      ScriptedUi((items) => throw StateError('예상하지 않은 수동 메뉴 $items')),
      automatic: true,
      onBattleStarted: (v) => view = v,
      // HDBattleRunner signals onStep after advance, skipping auto commands.
      // Replay those commands between signals and check both engines in lockstep.
      onStep: () {
        expect(steps.moveNext(), isTrue);
        while (steps.current['command'] != null) {
          final d = shadow.pendingDecision as ActionDecision;
          final command = BattleCommand.fromJson(steps.current['command']);
          expect(
            command.toJson(),
            ChooseAction(view.leaderSlot!, BattleAction.autoBattle).toJson(),
          );
          expect(command.slot, d.slot);
          shadow.applyCommand(command);
          commands++;
          expect(steps.moveNext(), isTrue);
        }
        shadow.advance();
        expect(view.party.map((c) => c.hp), steps.current['hp']);
        expect(view.party.map((c) => c.hp), shadow.party.map((c) => c.hp));
        expect(view.enemies.map((e) => e.hp), shadow.enemies.map((e) => e.hp));
      },
    );
    final outcome = await runner.run(setup);
    expect(steps.moveNext(), isFalse);
    expect(commands, greaterThan(1));
    expect(outcome.toJson(), shadow.outcome!.toJson());
    expect(outcome.toJson(), replay['final']['outcome']);
  });
}
