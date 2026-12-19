import 'dart:math';
import 'package:lore_battle/lore_battle.dart';
import 'simulator.dart';

/// Hypotheses only. These numbers never enter the engine.
const horizon = 3;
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

typedef Unit = ({double attack, double life});
double individual(Iterable<Unit> units) =>
    units.fold(0.0, (s, u) => s + sqrt(u.attack * u.life));
double team(Iterable<Unit> units) => sqrt(
  units.fold(0.0, (s, u) => s + u.attack) *
      units.fold(0.0, (s, u) => s + u.life),
);

double _hit(int a) => a.clamp(0, 20) / 20;
double _pass(int resistance) => 1 - resistance.clamp(0, 100) / 100;
double _shield(CombatantSnapshot c) => c.family == Family.fighter
    ? 1 - (c.shieldSkill * c.shieldPower / shieldBlockRange).clamp(0, 1)
    : 1;

double _outgoing(CombatantSnapshot c, EnemyView e, int tier) {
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
      ? _hit(c.accuracy) * _pass(e.magicResistance)
      : _hit(c.accuracy + 1) * _pass(e.physicalResistance);
  if (base == 0 || probability == 0) return 0;
  var sum = 0;
  // Five equally spaced deviation midpoints and every armour roll.
  for (var i = 0; i < (magic ? 1 : 5); i++) {
    final raw = magic ? base : applyDeviation(base, ScriptedRng([5 + 10 * i]));
    for (var roll = 0; roll < 10; roll++) {
      final damage =
          raw -
          enemyDefence(ac: e.ac, level: e.level, rng: ScriptedRng([roll]));
      if (damage > 0)
        sum += min(
          e.hp,
          applyAffinity(damage: damage, element: element, affinity: affinity),
        );
    }
  }
  return probability * sum / (magic ? 10 : 50);
}

double _ally(
  CombatantSnapshot c,
  EnemyView e,
  int arrows, {
  required bool auto,
}) {
  final weapon = weaponFor(c.weaponKey);
  final shots = c.weaponKind == WeaponKind.shoot
      ? min(horizon, arrows)
      : horizon;
  final swings = min(
    shots,
    max(
      0,
      horizon - (weapon.reaches(e.distanceCells) ? 0 : e.distanceCells - 1),
    ),
  );
  final blow = _outgoing(c, e, 0);
  var best = blow * swings;
  if (!c.isCaster || c.attackSkill < 10) return best / horizon;
  if (auto) {
    if (c.family != Family.mage || c.classId == ClassId.esper)
      return best / horizon;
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
    return (casts * _outgoing(c, e, 1) + min(swings, horizon - casts) * blow) /
        horizon;
  }
  for (var tier = 1; tier <= tiersOpened(c.attackSkill); tier++) {
    final casts = min(
      horizon,
      c.mp ~/ attackMagicCost(skill: c.attackSkill, tier: tier),
    );
    if (casts == 0) continue;
    best = max(
      best,
      casts * _outgoing(c, e, tier) + min(swings, horizon - casts) * blow,
    );
  }
  return best / horizon;
}

double _incoming(EnemyView e, List<CombatantSnapshot> party, int count) {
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
        _shield(c) *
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
  if (count < specialAttackQuorum || e.special == EnemySpecial.none || !ranged)
    return direct;
  final chance = e.agility.clamp(0, 20) / 50;
  final disable =
      (e.special == EnemySpecial.knockOut || e.special == EnemySpecial.slay)
      ? party.fold(0.0, (v, c) => v + c.hp * (1 - _hit(c.luck))) /
            party.length *
            ((e.agility + 1) / specialAttackRange(e.special)).clamp(0, 1)
      : 0.0;
  return direct * (1 - chance) + disable * chance;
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
  final enemies = Battle(s).enemies;
  final party = s.party.where((c) => !c.isAssistant).toList();
  final shooters = party.where((c) => c.weaponKind == WeaponKind.shoot).length;
  final basicA = <Unit>[],
      basicB = <Unit>[],
      current = <Unit>[],
      automatic = <Unit>[],
      foes = <Unit>[];
  for (final c in party) {
    final full = CombatantSnapshot.fromJson({
      ...c.toJson(),
      'hp': c.maxHp,
      'mp': c.maxMp,
    });
    basicA.add((
      attack: _ally(full, _target, horizon, auto: false),
      life: _life(
        c.maxHp,
        c.ac,
        c.level,
        _shield(c),
        1 - c.resistance.clamp(0, 50) / 50,
      ),
    ));
    final alive = c.hp > 0 && c.unconscious == 0 && c.dead == 0;
    for (final auto in [false, true]) {
      var attack = 0.0;
      if (alive) {
        for (final e in enemies) {
          attack += _ally(c, e, s.arrows ~/ max(1, shooters), auto: auto);
        }
      }
      (auto ? automatic : current).add((
        attack: attack / enemies.length,
        life: alive ? c.hp.toDouble() : 0.0,
      ));
    }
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
      attack: _incoming(full, [_defender], 1),
      life: _life(
        e.hp,
        e.ac,
        e.level,
        _pass(e.physicalResistance),
        _pass(e.magicResistance),
        enemy: true,
      ),
    ));
    foes.add((
      attack: _incoming(e, party, enemies.length),
      life: e.hp.toDouble(),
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
    'current': pair(individual(current), individual(foes)),
    'autoIndividual': pair(individual(automatic), individual(foes)),
    'autoTeam': pair(team(automatic), team(foes)),
  };
}
