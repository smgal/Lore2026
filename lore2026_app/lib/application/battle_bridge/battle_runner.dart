import 'package:lore_world_text/lore_world_text.dart' show LoreMessages;
import 'package:lore_battle/lore_battle.dart' as lb;
import 'package:lore_battle_text/lore_battle_text.dart' as bt;

import '../dev/encounter_power.dart';
import '../ports/ui_host.dart';
import 'encounter.dart';

/// 전투 하나를 [UiHost] 로 끝까지 굴린다.
///
/// 전투 model 은 묻고(`pendingDecision`) 답을 받고(`applyCommand`) 한 걸음
/// 나아간다(`advance`). 여기서는 물음을 창 메뉴로, 사건을 대화 창의 문장으로
/// 옮긴다. 규칙은 하나도 갖지 않는다.
class HDBattleRunner {
  HDBattleRunner(
    this.host, {
    this.onBattleStarted,
    this.onStep,
    this.onActiveSlotChanged,
    this.pickEnemyTarget,
    this.suppressAppearance = false,
    this.automatic = false,
    this.comparePower = false,
    this.autoStopHpPercent = 50,
    this.pronounOf,
  });

  final UiHost host;

  /// 「적이 출현했다」를 이미 냈으면(교전 앞 물음) 전투가 다시 내지 않게 한다.
  final bool suppressAppearance;

  final void Function(lb.BattleView battle)? onBattleStarted;

  /// 한 걸음마다 — 화면(적 목록 · 일행)을 다시 그리라는 신호.
  final void Function()? onStep;

  /// 지금 행동을 묻고 있는 일행 자리. 물음이 끝나면 null.
  final void Function(int? slot)? onActiveSlotChanged;

  /// 적 목록에서 직접 대상을 고를 때 부른다. null 이면 `host.showWindowMenu` 사용.
  final Future<int?> Function(
    lb.BattleView battle,
    lb.EnemyTargetDecision decision,
  )?
  pickEnemyTarget;

  /// 자리 → 「그」 · 「그녀」. 원작 문장은 결과 줄에서 이름 대신 대명사를 쓴다.
  final String? Function(int slot)? pronounOf;

  /// 끝나지 않는 전투를 막는 안전장치. 정상이면 닿지 않는다.
  static const int _stepLimit = 20000;
  static const int _autoRoundLimit = 50;

  final bool automatic;
  final bool comparePower;
  final int autoStopHpPercent;
  bool _unread = false;
  bool _auto = false;
  String? _stopReason;

  AutoBattleConsole? get _console =>
      host is AutoBattleConsole ? host as AutoBattleConsole : null;

  void _checkHealth(lb.Battle battle) {
    if (!_auto || _stopReason != null) return;
    for (final c in battle.party) {
      if (c.snapshot.isAssistant) continue;
      final max = c.snapshot.maxHp;
      if (!fitForAuto(c.hp, max, c.isConscious, hpPercent: autoStopHpPercent)) {
        final reason = !c.isConscious
            ? '행동할 수 없습니다'
            : autoStopHpPercent == 50
            ? '생명력이 절반 이하입니다'
            : LoreMessages.text(
                "lore2026_app.lib.application.battle_bridge.battle_runner.message.0971e4ba403ea007",
                "생명력이 {arg0}% 이하입니다",
                {'arg0': autoStopHpPercent},
              );
        _stopReason = LoreMessages.text(
          "lore2026_app.lib.application.battle_bridge.battle_runner.message.8b8f5aa0954962ed",
          "{arg0} ({arg1}/{arg2}) {arg3}. 자동 전투를 중단합니다.",
          {'arg0': bt.memberDisplayName(c.snapshot), 'arg1': c.hp, 'arg2': max, 'arg3': reason},
        );
        return;
      }
    }
  }

  Future<void> _pauseAuto({bool done = false}) async {
    if (!done && _stopReason != null) await host.addLog(_stopReason!);
    final canContinue = !done && _stopReason == null;
    final console = _console;
    var proceed = canContinue;
    if (console == null) {
      await host.waitForAnyKey();
    } else {
      proceed = await console.readAutoLog(canContinue: canContinue);
    }
    _unread = false;
    if (!canContinue || !proceed) {
      _auto = false;
      console?.endAutoLog();
    }
  }

  Future<lb.BattleOutcome> run(lb.BattleSetup setup) async {
    final battle = lb.Battle(setup);
    final names = bt.LoreBattleNames(battle.view, pronounOf: pronounOf);
    onBattleStarted?.call(battle.view);
    _auto = automatic && setup.isRandomEncounter;
    _stopReason = null;
    if (_auto) _console?.beginAutoLog();
    try {
      return await _drive(battle, names);
    } finally {
      if (_auto) _console?.endAutoLog();
    }
  }

  Future<lb.BattleOutcome> _drive(
    lb.Battle battle,
    bt.BattleNames names,
  ) async {
    var steps = 0;
    _unread = false;
    while (!battle.isFinished) {
      if (steps++ > _stepLimit) {
        throw StateError('battle did not finish within $_stepLimit steps');
      }
      final decision = battle.pendingDecision;
      if (decision == null) {
        final events = battle.advance();
        _checkHealth(battle);
        onStep?.call();
        for (final event in events) {
          if (_auto && event is lb.RoundStarted && event.round > 1) {
            // 승패가 정해졌다면 다음 라운드는 열리지 않는다. 부상 사유가 우선이다.
            if (event.round > _autoRoundLimit) {
              _stopReason ??= LoreMessages.text(
                "lore2026_app.lib.application.battle_bridge.battle_runner.message.8b787fff1022d886",
                "{arg0}라운드가 끝났습니다. 다음 명령부터 직접 지휘합니다.",
                {'arg0': _autoRoundLimit},
              );
            }
            await _pauseAuto();
          }
          await _report(event, names);
          if (comparePower && event is lb.EnemySummoned) {
            final line = summonedPowerException(
              battle.enemies[event.enemyIndex],
            );
            if (line != null) await host.addLog(line);
          }
        }
        continue;
      }
      if (_auto &&
          decision is lb.ActionDecision &&
          decision.options.contains(lb.BattleAction.autoBattle)) {
        for (final event in battle.applyCommand(
          lb.ChooseAction(decision.slot, lb.BattleAction.autoBattle),
        )) {
          await _report(event, names);
        }
        continue;
      }
      if (_auto) await _pauseAuto(done: true);
      await _letRead();
      onActiveSlotChanged?.call(decision.slot);
      final lb.BattleCommand command;
      try {
        command = await _ask(battle, decision, names);
      } finally {
        onActiveSlotChanged?.call(null);
      }
      for (final event in battle.applyCommand(command)) {
        await _report(event, names);
      }
      onStep?.call();
    }
    if (_auto) await _pauseAuto(done: true);
    await _letRead();
    return battle.outcome!;
  }

  /// 물음을 내기 전에, 아직 읽지 않은 문장이 있으면 키를 기다린다.
  Future<void> _letRead() async {
    if (!_unread) return;
    _unread = false;
    await host.waitForAnyKey();
  }

  Future<void> _report(lb.BattleEvent event, bt.BattleNames names) async {
    if (event is lb.EnemiesAppeared) {
      if (suppressAppearance) return;
      host.clearLogs(keepResults: true);
    } else if (event is lb.RoundStarted && !_auto) {
      await _letRead();
      host.clearLogs(keepResults: true);
    }
    final color = bt.battleLineColor(event);
    // 턴 제목만 있으면 키를 기다리지 않고 행동 메뉴를 연다.
    final result =
        event is lb.BattleEnded ||
        event is lb.ExperienceGained ||
        event is lb.ExperienceForfeited ||
        event is lb.GoldSettled ||
        event is lb.EscapeSucceeded;
    for (final line in bt.battleLines(event, names)) {
      await host.addLog(
        bt.withDefaultColor(line, color),
        kind: result ? ConsoleLine.result : ConsoleLine.dialogue,
      );
      if (event is! lb.RoundStarted) _unread = true;
    }
  }

  Future<lb.BattleCommand> _ask(
    lb.Battle battle,
    lb.BattleDecision decision,
    bt.BattleNames names,
  ) async {
    final slot = decision.slot;
    switch (decision) {
      case lb.ActionDecision():
        final options = decision.options;
        final picked = await host.showWindowMenu([
          bt.actionMenuHeader(names.member(slot).text),
          for (final a in options)
            bt.actionLabel(a, weaponName: names.weapon(slot)),
        ]);
        if (picked <= 0 || picked > options.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseAction(slot, options[picked - 1]);

      case lb.SurrenderDecision():
        final choices = [
          lb.SurrenderResponse.kill,
          if (decision.canRecruit) lb.SurrenderResponse.recruit,
          lb.SurrenderResponse.release,
        ];
        final picked = await host.showWindowMenu([
          '적이 항복했다. 어떻게 하겠습니까?',
          for (final choice in choices)
            switch (choice) {
              lb.SurrenderResponse.kill => '죽인다',
              lb.SurrenderResponse.recruit => '포섭한다',
              lb.SurrenderResponse.release => '놓아 준다',
            },
        ]);
        if (picked <= 0 || picked > choices.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseSurrender(slot, choices[picked - 1]);

      case lb.EnemyTargetDecision():
        if (pickEnemyTarget != null) {
          final enemyIndex = await pickEnemyTarget!(battle.view, decision);
          if (enemyIndex == null) return lb.CancelChoice(slot);
          return lb.ChooseEnemyTarget(slot, enemyIndex);
        }
        final picked = await host.showWindowMenu([
          '공격할 적을 선택하십시오 ===>',
          for (final i in decision.enemyIndices)
            bt.enemyLabel(battle.enemies[i]),
        ]);
        if (picked <= 0 || picked > decision.enemyIndices.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseEnemyTarget(slot, decision.enemyIndices[picked - 1]);

      case lb.SpellDecision():
        var options = decision.options;
        var header = bt.skillMenuHeader;
        // 목록이 길면 범위 묶음으로 한 번 접는다.
        if (bt.skillListFolds(options)) {
          final groups = bt.skillGroups(options);
          final g = await host.showWindowMenu([
            bt.skillGroupMenuHeader,
            for (final group in groups) bt.skillGroupLabel(group),
          ]);
          if (g <= 0 || g > groups.length) return lb.CancelChoice(slot);
          options = groups[g - 1].options;
          header = bt.skillGroupHeader(groups[g - 1]);
        }
        final picked = await host.showWindowMenu([
          header,
          for (final option in options) bt.skillLine(option),
        ]);
        if (picked <= 0 || picked > options.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseSpell(slot, options[picked - 1].magicId);

      case lb.OrderDecision():
        final picked = await host.showWindowMenu([
          bt.orderMenuHeader,
          for (final action in decision.options) bt.orderLabel(action),
        ]);
        if (picked <= 0 || picked > decision.options.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseAction(slot, decision.options[picked - 1]);

      case lb.ItemDecision():
        final picked = await host.showWindowMenu([
          bt.itemMenuHeader,
          for (final k in decision.itemKeys)
            bt.itemLineWithCount(k, battle.consumables[k] ?? 0),
        ]);
        if (picked <= 0 || picked > decision.itemKeys.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseItem(slot, decision.itemKeys[picked - 1]);

      case lb.AllyTargetDecision():
        final picked = await host.showWindowMenu([
          '누구에게 사용할 것입니까? ===>',
          for (final s in decision.slots) names.member(s).text,
        ]);
        if (picked <= 0 || picked > decision.slots.length) {
          return lb.CancelChoice(slot);
        }
        return lb.ChooseAllyTarget(slot, decision.slots[picked - 1]);
    }
  }
}
