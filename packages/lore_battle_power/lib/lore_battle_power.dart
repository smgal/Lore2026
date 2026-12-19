/// Pre-battle estimates only. No draws from a live battle or changes to its rules.
library;

import 'dart:math' show exp, log, max, min, sqrt;

import 'package:lore_battle/lore_battle.dart';

part 'src/encounter_assessment.dart';

const horizon = 3;

typedef PowerUnit = ({double attack, double life});
double individual(Iterable<PowerUnit> units) =>
    units.fold(0.0, (s, u) => s + sqrt(u.attack * u.life));

/// Estimate the first three rounds using the automatic attack policy.
/// The simulator also uses the contributions for its team-level comparison.
class AutoPower {
  AutoPower(BattleSetup setup)
    : party = setup.party.where((c) => !c.isAssistant).toList(),
      enemies = Battle(setup).enemies,
      _arrows = setup.arrows;

  final List<CombatantSnapshot> party;
  final List<EnemyView> enemies;
  final int _arrows;

  late final int arrowsPerShooter =
      _arrows ~/
      max(1, party.where((c) => c.weaponKind == WeaponKind.shoot).length);

  late final List<PowerUnit> allies = [
    for (final c in party)
      if (c.hp > 0 && c.unconscious == 0 && c.dead == 0 && enemies.isNotEmpty)
        (
          attack:
              enemies.fold(
                0.0,
                (sum, e) => sum + _autoDamage(c, e, arrowsPerShooter),
              ) /
              enemies.length,
          life: c.hp.toDouble(),
        )
      else
        (attack: 0.0, life: 0.0),
  ];
  late final List<PowerUnit> foes = [
    for (final e in enemies)
      (
        attack: party.isEmpty
            ? 0.0
            : expectedEnemyDamage(e, party, enemies.length),
        life: e.hp.toDouble(),
      ),
  ];

  late final double allyScore = individual(allies);
  late final double enemyScore = individual(foes);
  double? get ratio => enemyScore == 0 ? null : allyScore / enemyScore;
}

double _hit(int a) => a.clamp(0, 20) / 20;
double resistancePassChance(int resistance) =>
    1 - resistance.clamp(0, 100) / 100;
double shieldPassChance(CombatantSnapshot c) => c.family == Family.fighter
    ? 1 - (c.shieldSkill * c.shieldPower / shieldBlockRange).clamp(0, 1)
    : 1;

double expectedMemberDamage(CombatantSnapshot c, EnemyView e, int tier) {
  final weapon = weaponFor(c.weaponKey);
  final d = e.data;
  final affinity = affinityFor(
    key: d.key,
    strength: d.strength,
    ac: d.ac,
    agility: d.agility,
    endurance: d.endurance,
  );
  final magic = tier > 0;
  final base = magic
      ? attackMagicDamage(skill: c.attackSkill, tier: tier)
      : memberBaseDamage(
              strength: c.strength,
              weaponPower: c.weaponPower,
              skill: c.weaponSkill,
              fixedCoefficient: c.usesFixedCoefficient,
            ) *
            weapon.power ~/
            100;
  final element = magic
      ? attackMagicElement(tier: tier, area: false)
      : weapon.element;
  final probability = magic
      ? _hit(c.accuracy) * resistancePassChance(e.magicResistance)
      : _hit(c.accuracy + 1) * resistancePassChance(e.physicalResistance);
  if (base == 0 || probability == 0) return 0;
  var sum = 0;
  // Five equally spaced deviation midpoints and every armour roll.
  for (var i = 0; i < (magic ? 1 : 5); i++) {
    final raw = magic ? base : applyDeviation(base, ScriptedRng([5 + 10 * i]));
    for (var roll = 0; roll < 10; roll++) {
      final damage =
          raw -
          enemyDefence(ac: e.ac, level: e.level, rng: ScriptedRng([roll]));
      if (damage > 0) {
        sum += min(
          e.hp,
          applyAffinity(damage: damage, element: element, affinity: affinity),
        );
      }
    }
  }
  return probability * sum / (magic ? 10 : 50);
}

int weaponSwings(CombatantSnapshot c, EnemyView e, int arrows) {
  final weapon = weaponFor(c.weaponKey);
  final shots = c.weaponKind == WeaponKind.shoot
      ? min(horizon, arrows)
      : horizon;
  return min(
    shots,
    max(
      0,
      horizon - (weapon.reaches(e.distanceCells) ? 0 : e.distanceCells - 1),
    ),
  );
}

double _autoDamage(CombatantSnapshot c, EnemyView e, int arrows) {
  final swings = weaponSwings(c, e, arrows);
  final blow = expectedMemberDamage(c, e, 0);
  if (!c.isCaster ||
      c.attackSkill < 10 ||
      c.family != Family.mage ||
      c.classId == ClassId.esper) {
    return blow * swings / horizon;
  }
  var mp = c.mp, casts = 0;
  while (casts < horizon &&
      autoCasts(
        preset: presetOf(c.preset),
        attackSkill: c.attackSkill,
        mp: mp,
      )) {
    mp -= attackMagicCost(skill: c.attackSkill, tier: 1);
    casts++;
  }
  return (casts * expectedMemberDamage(c, e, 1) +
          min(swings, horizon - casts) * blow) /
      horizon;
}

double expectedEnemyDamage(
  EnemyView e,
  List<CombatantSnapshot> party,
  int count,
) {
  final weapon = weaponFor(enemyWeaponKey(key: e.key, strength: e.strength));
  final weights = rankWeights(
    candidateRanks: party.map((c) => c.rank).toList(),
    ranged: weapon.ranged,
  );
  final weight = weights.reduce((a, b) => a + b);
  var melee = 0.0, single = 0.0, area = 0.0;
  final weakest = party.reduce((a, b) => a.hp <= b.hp ? a : b);
  for (var i = 0; i < party.length; i++) {
    final c = party[i];
    var damage = 0;
    for (var a = 0; a < 10; a++) {
      final raw = enemyWeaponDamage(
        strength: e.strength * weapon.power ~/ 100,
        level: e.level,
        rng: ScriptedRng([a]),
      );
      for (var b = 0; b < 10; b++) {
        damage +=
            (raw -
                    memberDefence(
                      ac: c.ac,
                      level: c.level,
                      rng: ScriptedRng([b]),
                    ))
                .clamp(0, c.hp);
      }
    }
    melee +=
        damage /
        100 *
        _hit(e.accuracyPhysical) *
        shieldPassChance(c) *
        weights[i] /
        weight;
    if (e.castLevel == 0) continue;
    double spell(int coefficient) {
      final power = enemySpellPower(coefficient: coefficient, level: e.level);
      if (power <= 0) return 0;
      var total = 0;
      for (var j = 0; j < 10; j++) {
        final spread = power ~/ 2;
        final rng = ScriptedRng([if (spread > 0) spread ~/ 2, j]);
        total += enemySpellDamage(
          power: power,
          memberAc: c.ac,
          memberLevel: c.level,
          rng: rng,
        ).clamp(0, c.hp);
      }
      return total /
          10 *
          _hit(e.accuracyMagic) *
          (1 - c.resistance.clamp(0, 50) / 50);
    }

    single +=
        spell(enemySingleSpell(e.mentality).coefficient) *
        (e.castLevel < 5
            ? 1 / party.length
            : identical(c, weakest)
            ? 1
            : 0);
    area += spell(enemyAreaSpell(e.mentality).coefficient);
  }
  final areaChance = e.castLevel >= 3 ? max(0.0, 1 - 2 / party.length) : 0.0;
  final cost =
      enemySingleSpellCost +
      (enemyAreaSpellCost - enemySingleSpellCost) * areaChance;
  final budget = (e.sp + e.spRecovery * (horizon - 1)) / (cost * horizon);
  final ranged = weapon.reaches(e.distanceCells);
  final p = e.accuracyPhysical, m = e.accuracyMagic;
  final prefersCast = (!ranged || e.strength == 0 || p == 0)
      ? 1.0
      : p >= m
      ? m / (2 * p)
      : 1 - p / (2 * m);
  final cast = e.castLevel == 0 ? 0.0 : min(prefersCast, budget);
  final reach = ranged ? 1.0 : max(0.0, 1 - (e.distanceCells - 1) / horizon);
  final direct =
      melee * reach * (1 - cast) +
      cast * (single * (1 - areaChance) + area * areaChance);
  if (count < specialAttackQuorum ||
      e.special == EnemySpecial.none ||
      !ranged) {
    return direct;
  }
  final chance = e.agility.clamp(0, 20) / 50;
  final disable =
      (e.special == EnemySpecial.knockOut || e.special == EnemySpecial.slay)
      ? party.fold(0.0, (v, c) => v + c.hp * (1 - _hit(c.luck))) /
            party.length *
            ((e.agility + 1) / specialAttackRange(e.special)).clamp(0, 1)
      : 0.0;
  return direct * (1 - chance) + disable * chance;
}
