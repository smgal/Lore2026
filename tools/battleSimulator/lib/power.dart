import 'dart:math';
import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'simulator.dart';

/// Hypotheses only. These numbers never enter the engine.
const models = [
  'grade',
  'levelSum',
  'size',
  'basic',
  'current',
  'autoIndividual',
  'autoTeam',
];

String partition(BattleSetup setup) {
  if (setup.episode == 1) return 'episode';
  if (setup.party.any((c) => const {7, 20, 30}.contains(c.level)))
    return 'progress';
  if (setup.enemyKeys.any(
    (key) => !const {'orc_warrior', 'troll_necromancer'}.contains(key),
  ))
    return 'species';
  if (const {4, 7}.contains(setup.enemyKeys.length) || setup.party.length == 4)
    return 'formation';
  return 'train';
}

double team(Iterable<PowerUnit> units) => sqrt(
  units.fold(0.0, (s, u) => s + u.attack) *
      units.fold(0.0, (s, u) => s + u.life),
);

double _bestDamage(CombatantSnapshot c, EnemyView e, int arrows) {
  final swings = weaponSwings(c, e, arrows);
  final blow = expectedMemberDamage(c, e, 0);
  var best = blow * swings;
  if (!c.isCaster || c.attackSkill < 10) return best / horizon;
  for (var tier = 1; tier <= tiersOpened(c.attackSkill); tier++) {
    final casts = min(
      horizon,
      c.mp ~/ attackMagicCost(skill: c.attackSkill, tier: tier),
    );
    if (casts == 0) continue;
    best = max(
      best,
      casts * expectedMemberDamage(c, e, tier) +
          min(swings, horizon - casts) * blow,
    );
  }
  return best / horizon;
}

final _reference = Battle(
  const BattleSetup(
    party: [
      CombatantSnapshot(
        slot: 0,
        name: 'reference',
        level: 5,
        hp: 850,
        maxHp: 850,
        ac: 4,
        resistance: 17,
        luck: 17,
      ),
    ],
    enemyKeys: ['orc_warrior'],
    seed: 1,
  ),
);
final _target = _reference.enemies.single;
final _defender = _reference.party.single.snapshot;

// Fixed reference incoming hit: 100 before defence, equal mix of weapon/spell.
double _life(
  int hp,
  int ac,
  int level,
  double physical,
  double magic, {
  bool enemy = false,
}) {
  var loss = 0;
  for (var i = 0; i < 10; i++) {
    final rng = ScriptedRng([i]);
    final defence = enemy
        ? enemyDefence(ac: ac, level: level, rng: rng)
        : memberDefence(ac: ac, level: level, rng: rng);
    loss += max(0, 100 - defence);
  }
  return hp / max(.01, loss / 1000 * (physical + magic) / 2);
}

Json powers(BattleSetup s) {
  final power = AutoPower(s);
  final enemies = power.enemies;
  final party = power.party;
  final basicA = <PowerUnit>[], basicB = <PowerUnit>[], current = <PowerUnit>[];
  for (final c in party) {
    final full = CombatantSnapshot.fromJson({
      ...c.toJson(),
      'hp': c.maxHp,
      'mp': c.maxMp,
    });
    basicA.add((
      attack: _bestDamage(full, _target, horizon),
      life: _life(
        c.maxHp,
        c.ac,
        c.level,
        shieldPassChance(c),
        1 - c.resistance.clamp(0, 50) / 50,
      ),
    ));
    final alive = c.hp > 0 && c.unconscious == 0 && c.dead == 0;
    var attack = 0.0;
    if (alive) {
      for (final e in enemies) {
        attack += _bestDamage(c, e, power.arrowsPerShooter);
      }
    }
    current.add((
      attack: attack / enemies.length,
      life: alive ? c.hp.toDouble() : 0.0,
    ));
  }
  for (final e in enemies) {
    final full = Battle(
      BattleSetup(
        party: [_defender],
        enemyKeys: [e.key],
        episode: s.episode,
        seed: 1,
        enemyOverrides: {
          0: e.toState().resume.mergedWith(
            EnemyOverride(sp: e.maxSp, distanceCells: 1),
          ),
        },
      ),
    ).enemies.single;
    basicB.add((
      attack: expectedEnemyDamage(full, [_defender], 1),
      life: _life(
        e.hp,
        e.ac,
        e.level,
        resistancePassChance(e.physicalResistance),
        resistancePassChance(e.magicResistance),
        enemy: true,
      ),
    ));
  }
  final levels = party.fold(0, (a, c) => a + c.level);
  final enemyLevels = enemies.fold(0, (a, e) => a + e.level);
  Json pair(num a, num b) => {
    'ally': a,
    'enemy': b,
    'share': a + b == 0 ? 0.0 : a / (a + b),
  };
  return {
    'grade': pair(
      levels / party.length,
      enemies.map((e) => e.level).reduce(max),
    ),
    'levelSum': pair(levels, enemyLevels),
    'size': pair(party.length, enemies.length),
    'basic': pair(individual(basicA), individual(basicB)),
    'current': pair(individual(current), power.enemyScore),
    'autoIndividual': pair(power.allyScore, power.enemyScore),
    'autoTeam': pair(team(power.allies), team(power.foes)),
  };
}
