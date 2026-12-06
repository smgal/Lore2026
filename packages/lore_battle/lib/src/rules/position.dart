import 'affinity.dart';
import 'rng.dart';

/// Authored encounter distances. Ordinary encounters open in melee.
const int meleeDistance = 1;
const encounterDistances = [meleeDistance, 2, 3];

/// Older CM2 scripts and serialized battles used 10 feet per cell.
int encounterDistanceInCells(int value) => switch (value) {
  1 || 2 || 3 => value,
  10 || 20 || 30 => value ~/ 10,
  _ => throw ArgumentError.value(value, 'encounter distance'),
};

/// Front rank.
const int frontRank = 1;

/// Back rank. Nothing can retreat past it — that is being cornered.
const int backRank = 3;

const int maxGap = 2; // Legacy setup and escape units beyond melee.

int clampRank(int rank) =>
    rank < frontRank ? frontRank : (rank > backRank ? backRank : rank);

int clampGap(int gap) => gap < 0 ? 0 : (gap > maxGap ? maxGap : gap);

/// Whether anyone can still fall back.
bool canRetreat(int rank) => rank < backRank;

/// Whether there is a rank in front to step into.
bool canAdvance(int rank) => rank > frontRank;

/// Where a creature stands when the encounter does not say (B5-01).
///
/// Reads what it is, not a hand-written formation: the 75-row table is
/// generated from the original binary and nobody is going to place all
/// of them by hand. Casters keep their distance, brutes lead, and
/// anything that can do both leads anyway.
///
/// An encounter that cares overrides it with `BattleSetup.enemyRanks`.
int defaultEnemyRank({
  required int strength,
  required int castLevel,
  required int specialCastLevel,
  required int agility,
}) {
  // A commander that summons and abducts hangs back the furthest.
  if (specialCastLevel > 0) return backRank;
  // Something with no arms at all is not going to lead a line.
  if (strength <= 0) return castLevel > 0 ? backRank : 2;
  if (castLevel >= 4) return backRank;
  if (castLevel > 0) return 2;
  // Fast and unarmoured skirmishers dart in front.
  return frontRank;
}

/// The floor a candidate's weight never drops to below.
const int rankWeightFloor = 20;

/// Relative weights for a list of candidate ranks.
///
/// Exposed for tests and for a view that wants to explain the odds.
List<int> rankWeights({
  required List<int> candidateRanks,
  required bool ranged,
}) {
  if (candidateRanks.isEmpty) return const [];
  final nearest = candidateRanks.reduce((a, b) => a < b ? a : b);
  final falloff = ranged ? 25 : 45;
  return [
    for (final rank in candidateRanks)
      (100 - (rank - nearest) * falloff).clamp(rankWeightFloor, 100),
  ];
}

/// Picks an index into [candidateRanks], weighted by [rankWeights].
///
/// Draws exactly one number whatever the weights are, so adding this
/// does not shift the rest of a seeded battle by a variable amount.
int pickByRank({
  required List<int> candidateRanks,
  required bool ranged,
  required BattleRng rng,
}) {
  final weights = rankWeights(candidateRanks: candidateRanks, ranged: ranged);
  var total = 0;
  for (final w in weights) {
    total += w;
  }
  if (total <= 0) return rng.next(candidateRanks.length);
  var roll = rng.next(total);
  for (var i = 0; i < weights.length; i++) {
    roll -= weights[i];
    if (roll < 0) return i;
  }
  return weights.length - 1;
}

// --- B5-07: being pushed around --------------------------------------

/// What happens when something is driven back a rank.
enum PushResult {
  /// It gave ground.
  moved,

  /// There was nowhere left to go. Being cornered costs instead.
  cornered,
}

/// Extra damage for having nowhere to fall back to.
///
/// A knockback that does nothing against the back rank would make the
/// whole mechanic fizzle exactly when the fight has gone furthest —
/// against the boss standing at the back. Cornering has to be worth
/// something.
const int corneredBonusPercent = 50;

/// Drives a combatant back one rank if it can go.
PushResult pushBack(int rank) =>
    canRetreat(rank) ? PushResult.moved : PushResult.cornered;

/// Whether a blow drives its target back.
///
/// **Only weight does.** Letting every weakness push would move the
/// line several times a round — 43 of the 75 rows are ordinary flesh
/// and weak to slashing, so the commonest attack in the game would also
/// be the commonest shove, and position would stop being something a
/// player can plan around.
///
/// Restricting it to blunt keeps it rare enough to read, gives maces
/// and the shafts of polearms a job nothing else does, and is the one
/// reading that needs no explaining: a club knocks you backwards, a
/// sword cut does not.
bool knocksBack(Element element, {required bool hitWeakness}) =>
    hitWeakness && element == Element.blunt;

/// How long a combatant stays visibly off balance after being pushed.
///
/// ## Why this is a state and not a sequence
///
/// Initiative is rolled per round (B2-05), so "the attack right after a
/// knockback is stronger" would be a lottery: whether the follow-up
/// lands at all depends on a die nobody controls. Marking the target
/// instead makes the synergy independent of who moves when — the same
/// trick as Persona's downed enemies or Darkest Dungeon's marks.
///
/// Cleared at the top of the pushed side's next round, so it is worth
/// one round of follow-up and no more.
const int staggerBonusPercent = 30;

/// How much better a braced defender's shield gets (B5-03).
///
/// Big for the first blow, much less for the second in the same round.
/// Without the falloff a braced tank is simply unhittable, and a tank
/// that cannot be worn down is not a decision either.
int braceBonus(int hitsThisRound) => hitsThisRound == 0 ? 45 : 12;
