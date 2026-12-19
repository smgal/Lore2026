part of '../lore_battle_power.dart';

/// Information known at encounter time. Priority is determined before grading.
enum PowerOpening { enemy, normal, party }

enum PowerGrade { inferior, even, favorable, overwhelming, unassessed }

/// A conservative estimate calibrated against completed battles. The 99% model
/// threshold for overwhelming encounters retains the high-win coverage observed
/// at the v8 1.75 ratio boundary while reducing false overwhelming ratings.
class EncounterAssessment {
  EncounterAssessment(BattleSetup setup, PowerOpening opening)
    : features = EncounterFeatures(setup),
      opening = opening;

  final EncounterFeatures features;
  final PowerOpening opening;
  AutoPower get base => features.base;

  bool get immune => base.enemies.any((e) => e.physicalResistance >= 100);

  // v9: fit on controlled v8 battles, excluding the independent and mixed rows.
  // Coefficients rounded to six decimal places for a stable reproducible model.
  static const coefficients = [
    2.395629,
    5.419097,
    .940641,
    -2.516575,
    -3.032299,
    0.0,
    6.078185,
    .777661,
    1.468254,
  ];

  double? get winProbability {
    if (base.ratio == null || immune) return null;
    if (base.allyScore == 0) return 0;
    final inputs = features.predictors(opening);
    var score = coefficients.first;
    for (var i = 0; i < inputs.length; i++) {
      score += coefficients[i + 1] * inputs[i];
    }
    return 1 / (1 + exp(-score.clamp(-40, 40)));
  }

  PowerGrade get grade => gradeForProbability(winProbability);

  bool get mayAutoBattle =>
      grade == PowerGrade.favorable || grade == PowerGrade.overwhelming;

  /// The old level-based condition represents enemies being intimidated. The
  /// calibrated combat grade must also qualify before they yield the first turn.
  bool grantsPriority({required bool legacyPriority}) =>
      legacyPriority && grade == PowerGrade.overwhelming;

  static PowerGrade gradeForProbability(double? p) {
    if (p == null) return PowerGrade.unassessed;
    if (p < .25) return PowerGrade.inferior;
    if (p < .75) return PowerGrade.even;
    if (p < .99) return PowerGrade.favorable;
    return PowerGrade.overwhelming;
  }
}

/// Inputs to the calibrated estimate. No battle RNG or results are consumed.
class EncounterFeatures {
  EncounterFeatures(BattleSetup setup) : base = AutoPower(setup) {
    final active = base.party
        .where((c) => c.hp > 0 && c.dead == 0 && c.unconscious == 0)
        .toList();
    if (active.isEmpty ||
        base.enemies.isEmpty ||
        base.ratio == null ||
        base.allyScore == 0)
      return;
    final contributions = [
      for (final u in base.allies) sqrt(u.attack * u.life),
    ];
    final targetDamage = [
      for (final e in base.enemies)
        active.fold(
          0.0,
          (sum, c) => sum + _autoDamage(c, e, base.arrowsPerShooter),
        ),
    ];
    // A resistant target can remain even after the easier enemies fall. Compare
    // the arithmetic and harmonic means of damage against individual targets.
    final average = targetDamage.reduce((a, b) => a + b) / targetDamage.length;
    if (average > 0) {
      final floor = average * .01;
      final harmonic =
          targetDamage.length /
          targetDamage.fold(0.0, (sum, value) => sum + 1 / max(floor, value));
      targetFactor = min(1, harmonic / average);
    }
    // Resistance is already included in attack estimates. This additional
    // feature lets calibration account for repeated failures and enemy healing.
    maximumResistance = base.enemies
        .map(
          (e) =>
              min(e.physicalResistance, e.magicResistance).clamp(0, 100) / 100,
        )
        .reduce(max);
    final incoming = List<double>.filled(active.length, 0);
    for (final enemy in base.enemies) {
      final threats = _incoming(enemy, active, base.enemies.length);
      for (var i = 0; i < active.length; i++) {
        incoming[i] += threats[i];
      }
    }
    for (var i = 0; i < active.length; i++) {
      final member = active[i];
      final index = base.party.indexOf(member);
      final pressure = incoming[i] / member.hp;
      weightedPressure += pressure * contributions[index] / base.allyScore;
      peakPressure = max(peakPressure, pressure);
      if (member.family == Family.mage) {
        mageShare += contributions[index] / base.allyScore;
      }
    }
  }

  final AutoPower base;
  double targetFactor = 1;
  double maximumResistance = 0;
  double weightedPressure = 0;
  double peakPressure = 0;
  double mageShare = 0;

  List<double> predictors(PowerOpening opening) => [
    log((base.ratio ?? 0).clamp(.001, 1000)),
    log(targetFactor.clamp(.01, 1)),
    maximumResistance,
    log(1 + weightedPressure),
    log(1 + peakPressure),
    mageShare,
    opening == PowerOpening.normal ? 1 : 0,
    opening == PowerOpening.party ? 1 : 0,
  ];
}

/// Expected unbounded first-round damage per active member. The cap on actual
/// damage in AutoPower is retained for its original score; this calculation
/// measures the risk of a member losing a turn before the party can respond.
List<double> _incoming(EnemyView e, List<CombatantSnapshot> party, int count) {
  final weapon = weaponFor(enemyWeaponKey(key: e.key, strength: e.strength));
  final ranged = weapon.reaches(e.distanceCells);
  final weights = rankWeights(
    candidateRanks: party.map((c) => c.rank).toList(),
    ranged: weapon.ranged,
  );
  final totalWeight = weights.reduce((a, b) => a + b);
  final weakest = party.reduce((a, b) => a.hp <= b.hp ? a : b);
  final p = e.accuracyPhysical, m = e.accuracyMagic;
  final canCast = e.castLevel > 0 && e.sp >= enemySingleSpellCost;
  final cast = !canCast
      ? 0.0
      : !ranged || e.strength == 0 || p == 0
      ? 1.0
      : p >= m
      ? m / (2 * p)
      : 1 - p / (2 * m);
  final areaChance = e.castLevel >= 3 && e.sp >= enemyAreaSpellCost
      ? max(0.0, 1 - 2 / party.length)
      : 0.0;
  final special =
      count >= specialAttackQuorum && ranged && e.special != EnemySpecial.none
      ? e.agility.clamp(0, 20) / 50
      : 0.0;
  return [
    for (var i = 0; i < party.length; i++)
      _memberIncoming(
        e,
        party[i],
        weapon.power,
        ranged,
        weights[i] / totalWeight,
        cast,
        areaChance,
        e.castLevel < 5
            ? 1 / party.length
            : identical(party[i], weakest)
            ? 1.0
            : 0.0,
        special,
        party.length,
      ),
  ];
}

double _memberIncoming(
  EnemyView e,
  CombatantSnapshot c,
  int weaponPower,
  bool inRange,
  double weight,
  double cast,
  double areaChance,
  double singleWeight,
  double special,
  int partySize,
) {
  var melee = 0.0;
  if (inRange && cast < 1) {
    for (var a = 0; a < 10; a++) {
      final raw = enemyWeaponDamage(
        strength: e.strength * weaponPower ~/ 100,
        level: e.level,
        rng: ScriptedRng([a]),
      );
      for (var b = 0; b < 10; b++) {
        melee += max(
          0,
          raw - memberDefence(ac: c.ac, level: c.level, rng: ScriptedRng([b])),
        );
      }
    }
    melee =
        melee / 100 * _hit(e.accuracyPhysical) * shieldPassChance(c) * weight;
  }
  double spell(int coefficient) {
    final power = enemySpellPower(coefficient: coefficient, level: e.level);
    if (power <= 0) return 0;
    var total = 0;
    for (var j = 0; j < 10; j++) {
      final spread = power ~/ 2;
      total += max(
        0,
        enemySpellDamage(
          power: power,
          memberAc: c.ac,
          memberLevel: c.level,
          rng: ScriptedRng([if (spread > 0) spread ~/ 2, j]),
        ),
      );
    }
    return total /
        10 *
        _hit(e.accuracyMagic) *
        (1 - c.resistance.clamp(0, 50) / 50);
  }

  final magic = cast == 0
      ? 0.0
      : cast *
            (spell(enemySingleSpell(e.mentality).coefficient) *
                    (1 - areaChance) *
                    singleWeight +
                spell(enemyAreaSpell(e.mentality).coefficient) * areaChance);
  final disabled =
      e.special == EnemySpecial.knockOut || e.special == EnemySpecial.slay
      ? c.hp *
            (1 - _hit(c.luck)) *
            ((e.agility + 1) / specialAttackRange(e.special)).clamp(0, 1) /
            partySize
      : 0.0;
  return (melee * (1 - cast) + magic) * (1 - special) + disabled * special;
}
