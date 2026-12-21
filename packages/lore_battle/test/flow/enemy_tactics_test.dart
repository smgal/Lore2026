import 'package:lore_battle/lore_battle.dart';
import 'package:test/test.dart';

import '../support/party.dart';

Battle _battle(
  String enemy, {
  Map<int, EnemyOverride> overrides = const {},
  bool encounter = false,
  bool occupied = false,
  BattleRng? rng,
}) => Battle(
  BattleSetup(
    party: [knight(), knight(slot: 1), if (occupied) assistant()],
    enemyKeys: [enemy],
    enemyOverrides: overrides,
    seed: 1,
    isRandomEncounter: encounter,
  ),
  rng: rng ?? ScriptedRng([0], repeat: true),
);

BattleCommand _guard(BattleDecision decision) => switch (decision) {
  ActionDecision() => ChooseAction(decision.slot, BattleAction.brace),
  _ => throw StateError('unexpected decision: ${decision.runtimeType}'),
};

List<EnemyTactic> _tactics(Iterable<BattleEvent> events) =>
    events.whereType<EnemyTacticUsed>().map((event) => event.tactic).toList();

void main() {
  test('base enemies and scripted variants all initialize a valid SP pool', () {
    for (final episode in [1, 2, 3]) {
      final keys = [
        for (final data in enemyTableFor(episode)) data.key,
        ...enemyVariantsFor(episode).keys,
      ];
      for (final key in keys) {
        final battle = Battle(
          BattleSetup(
            episode: episode,
            party: [knight()],
            enemyKeys: [key],
            seed: 1,
          ),
        );
        final enemy = battle.enemies.single;
        final casts =
            enemy.castLevel > 0 ||
            enemy.superLevel > 0 ||
            enemy.abilities.isNotEmpty;
        expect(
          enemy.maxSp,
          casts ? inInclusiveRange(3, 15) : 0,
          reason: '$episode $key',
        );
        expect(enemy.sp, enemy.maxSp);
        expect(enemy.spRecovery, inInclusiveRange(0, enemy.maxSp));
      }
    }
  });

  test(
    'a distant orc mage casts, guards while recovering, then casts again',
    () {
      final battle = _battle(
        'orc_magic_user',
        overrides: const {0: EnemyOverride(distanceCells: 2)},
      );
      final mage = battle.view.enemies.single;
      expect([mage.sp, mage.maxSp, mage.spRecovery], [6, 6, 2]);
      for (final expected in [3, 0, 2, 4, 1]) {
        final events = playOneRound(battle, _guard);
        expect(mage.sp, expected);
        expect(mage.distanceCells, 2);
        if (expected == 2 || expected == 4) {
          expect(_tactics(events), contains(EnemyTactic.guard));
          expect(events.whereType<EnemyCastSpell>(), isEmpty);
        } else {
          expect(events.whereType<EnemyCastSpell>(), hasLength(1));
        }
        if (expected == 0)
          expect(_tactics(events), contains(EnemyTactic.exhausted));
        if (expected == 4)
          expect(_tactics(events), contains(EnemyTactic.recharged));
      }
    },
  );

  test('an exhausted mage approaches without moving another caster', () {
    final battle = Battle(
      BattleSetup(
        party: [knight(), knight(slot: 1)],
        enemyKeys: const ['orc_magic_user', 'orc_magic_user'],
        enemyOverrides: const {
          0: EnemyOverride(distanceCells: 2, sp: 0, spRecovery: 0),
          1: EnemyOverride(distanceCells: 2),
        },
        seed: 1,
      ),
      rng: ScriptedRng([0], repeat: true),
    );
    final events = playOneRound(battle, _guard);
    expect(battle.enemies.map((enemy) => enemy.distanceCells), [1, 2]);
    expect(events.whereType<EnemyCastSpell>().single.enemyIndex, 1);
  });

  test('a clone caster returns to attack spells after running low on SP', () {
    final battle = _battle('kobold_revenant');
    final rounds = [
      for (var round = 1; round <= 9; round++) playOneRound(battle, _guard),
    ];
    expect(rounds.first.whereType<EnemyClonesShifted>(), isNotEmpty);
    expect(
      rounds.skip(3).expand((events) => events).whereType<EnemyCastSpell>(),
      isNotEmpty,
    );
  });

  test('restarting after escape carries the enemy HP, SP and distance', () {
    final battle = _battle(
      'orc_magic_user',
      overrides: const {0: EnemyOverride(hp: 111, distanceCells: 2)},
    );
    playOneRound(battle, _guard);
    playOneRound(
      battle,
      (decision) => ChooseAction(
        decision.slot,
        decision.slot == 0 ? BattleAction.brace : BattleAction.escape,
      ),
    );
    expect(battle.outcome!.resultCode, BattleResultCode.evade);

    final outcome = BattleOutcome.fromJson(battle.outcome!.toJson());
    final rematch = _battle(
      'orc_magic_user',
      overrides: {0: outcome.enemies.single.resume},
    );
    final enemy = rematch.enemies.single;
    expect([enemy.hp, enemy.sp, enemy.distanceCells], [111, 3, 2]);
  });

  test('a shove and reapproach keep every clone at its owner’s distance', () {
    final battle = _battle('orc_revenant');

    final shoved = playOneRound(battle, _guard);
    expect(shoved.whereType<EnemyClonesShifted>(), hasLength(1));
    expect(shoved.whereType<AttackerShovedBack>(), hasLength(1));
    expect(battle.enemies.map((enemy) => enemy.distanceCells).toSet(), {2});

    final approached = playOneRound(battle, _guard);
    expect(approached.whereType<EnemyClonesShifted>(), hasLength(1));
    expect(approached.whereType<EnemyGroupAdvanced>(), hasLength(1));
    expect(battle.enemies.map((enemy) => enemy.distanceCells).toSet(), {1});
  });

  for (final ability in [
    EnemyAbility.massPoison,
    EnemyAbility.massStun,
    EnemyAbility.massDeath,
  ]) {
    test('${ability.name} spends SP when every target evades', () {
      final battle = Battle(
        BattleSetup(
          party: [for (var slot = 0; slot < 5; slot++) knight(slot: slot)],
          enemyKeys: const ['orc_magic_user'],
          enemyOverrides: {
            0: EnemyOverride(
              abilities: {ability},
              castLevel: 0,
              strength: 0,
              sp: 6,
              spRecovery: 2,
            ),
          },
          seed: 1,
        ),
        rng: ScriptedRng([0], repeat: true),
      );
      final events = playOneRound(battle, _guard);
      expect(events.whereType<MemberAfflicted>(), isEmpty);
      expect(battle.enemies.single.sp, 1);
    });
  }

  test('the legacy group death ability also spends SP when evaded', () {
    final battle = Battle(
      BattleSetup(
        episode: 1,
        party: [knight()],
        enemyKeys: const ['orc'],
        enemyOverrides: const {
          0: EnemyOverride(
            superLevel: 3,
            special: EnemySpecial.slay,
            castLevel: 0,
            strength: 0,
            sp: 6,
            spRecovery: 2,
          ),
        },
        seed: 1,
      ),
      rng: ScriptedRng([0], repeat: true),
    );
    final events = playOneRound(battle, _guard);
    expect(events.whereType<MemberAfflicted>(), isEmpty);
    expect(events.whereType<MemberEvadedAbility>(), hasLength(1));
    expect(battle.enemies.single.sp, 1);
  });

  test('a high-level fallback spell prioritizes the weakest member', () {
    final battle = Battle(
      BattleSetup(
        party: [knight(ac: 8), knight(slot: 1, hp: 500, ac: 8)],
        enemyKeys: const ['orc_magic_user'],
        enemyOverrides: const {
          0: EnemyOverride(castLevel: 6, sp: 3, strength: 0),
        },
        seed: 1,
      ),
      rng: ScriptedRng([0], repeat: true),
    );
    final events = playOneRound(battle, _guard);
    expect(events.whereType<EnemyCastSpell>().single.slot, 1);
    expect(battle.enemies.single.sp, 0);
  });

  for (final hasOtherTarget in [false, true]) {
    test(
      'a queued melee attack handles a shove with alternate target $hasOtherTarget',
      () {
        final battle = Battle(
          BattleSetup(
            party: [knight()],
            enemyKeys: ['zombie', if (hasOtherTarget) 'orc_villager'],
            enemyOverrides: {
              0: const EnemyOverride(agility: 30),
              if (hasOtherTarget) 1: const EnemyOverride(strength: 0),
            },
            seed: 1,
          ),
          rng: ScriptedRng([0], repeat: true),
        );
        final events = playOneRound(battle, alwaysAttack);
        expect(events.whereType<AttackerShovedBack>(), hasLength(1));
        if (hasOtherTarget) {
          expect(events.whereType<AttackDeclared>().single.enemyIndex, 1);
        } else {
          expect(events.whereType<NoWeaponTargetInReach>().single.slot, 0);
        }
      },
    );
  }

  test('release explains and removes experience for a released fallen foe', () {
    final battle = Battle(
      BattleSetup(
        party: [knight(), knight(slot: 1)],
        enemyKeys: const ['orc_villager', 'orc_warrior'],
        enemyOverrides: const {
          0: EnemyOverride(hp: 1, agility: 0),
          1: EnemyOverride(hp: 80, agility: 0),
        },
        seed: 1,
        isRandomEncounter: true,
      ),
      rng: ScriptedRng([0], repeat: true),
    );
    final events = playOneRound(battle, (decision) {
      if (decision is SurrenderDecision) {
        expect(battle.applyCommand(CancelChoice(decision.slot)), isEmpty);
        expect(battle.pendingDecision, isA<SurrenderDecision>());
        return ChooseSurrender(decision.slot, SurrenderResponse.release);
      }
      return decision.slot == 0 ? alwaysAttack(decision)! : _guard(decision);
    });
    final earned = events.whereType<ExperienceGained>().single;
    final forfeited = events.whereType<ExperienceForfeited>().single;
    expect([forfeited.slot, forfeited.amount], [earned.slot, earned.amount]);
    expect(battle.outcome!.combatants.first.experienceGained, 0);
    expect(battle.outcome!.goldGained, 0);
    expect(battle.outcome!.mercyGained, 1);
  });

  test('escape requires a turn of retreat and settles without rewards', () {
    final battle = _battle(
      'zombie',
      encounter: true,
      overrides: const {0: EnemyOverride(hp: 100)},
    );
    expect(
      _tactics(playOneRound(battle, _guard)),
      contains(EnemyTactic.retreat),
    );
    expect(battle.enemies.single.distanceCells, 2);
    expect(battle.isFinished, isFalse);
    expect(
      _tactics(playOneRound(battle, _guard)),
      contains(EnemyTactic.escaped),
    );
    expect(battle.outcome!.resultCode, BattleResultCode.win);
    expect(battle.outcome!.goldGained, 0);
    expect(
      battle.outcome!.combatants.every(
        (member) => member.experienceGained == 0,
      ),
      isTrue,
    );
    expect(battle.outcome!.mercyGained, 0);
  });

  test('a fixed fight offers neither voluntary escape nor surrender', () {
    final battle = _battle(
      'orc_warrior',
      overrides: const {0: EnemyOverride(hp: 80)},
    );
    final events = playOneRound(battle, _guard);
    expect(_tactics(events), isNot(contains(EnemyTactic.retreat)));
    expect(_tactics(events), isNot(contains(EnemyTactic.surrendered)));
    expect(battle.pendingDecision, isA<ActionDecision>());
  });

  for (final response in SurrenderResponse.values) {
    test('the party can ${response.name} a surrendered orc', () {
      final battle = _battle(
        'orc_warrior',
        encounter: true,
        overrides: const {0: EnemyOverride(hp: 80)},
      );
      final events = playOneRound(battle, (decision) {
        if (decision is SurrenderDecision) {
          expect(decision.canRecruit, isTrue);
          return ChooseSurrender(decision.slot, response);
        }
        return _guard(decision);
      });
      expect(_tactics(events), contains(EnemyTactic.surrendered));
      final outcome = battle.outcome!;
      expect(outcome.resultCode, BattleResultCode.win);
      expect(
        outcome.mercyGained,
        response == SurrenderResponse.release ? 1 : 0,
      );
      expect(outcome.goldGained, response == SurrenderResponse.kill ? 375 : 0);
      expect(
        outcome.newAssistant?.hp,
        response == SurrenderResponse.recruit ? 80 : null,
      );
      expect(
        outcome.combatants.first.experienceGained,
        response == SurrenderResponse.kill ? 125 : 0,
      );
    });
  }

  test('surrender disallows recruitment into an occupied assistant seat', () {
    final battle = _battle(
      'orc_warrior',
      encounter: true,
      occupied: true,
      overrides: const {0: EnemyOverride(hp: 80)},
    );
    playOneRound(battle, (decision) {
      if (decision is SurrenderDecision) {
        expect(decision.canRecruit, isFalse);
        expect(
          () => battle.applyCommand(
            ChooseSurrender(decision.slot, SurrenderResponse.recruit),
          ),
          throwsArgumentError,
        );
        return ChooseSurrender(decision.slot, SurrenderResponse.release);
      }
      return _guard(decision);
    });
    expect(battle.outcome!.newAssistant, isNull);
    expect(battle.outcome!.mercyGained, 1);
  });
}
