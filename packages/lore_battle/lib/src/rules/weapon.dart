import '../contract/vocabulary.dart';
import 'affinity.dart';
import 'position.dart';

/// Effective range gates target selection. Each weapon uses the same power
/// and element at every distance it covers.
class WeaponProfile {
  const WeaponProfile(
    this.key,
    this.element, {
    this.power = 100,
    this.ranged = false,
  });

  final String key;
  final Element element;
  final int power;
  final bool ranged;

  bool reaches(int cells) =>
      cells >= meleeDistance &&
      cells <= (ranged ? encounterDistances.last : meleeDistance);
}

const Map<String, WeaponProfile> weaponTable = {
  'unarmed': WeaponProfile('unarmed', Element.blunt),
  'dagger': WeaponProfile('dagger', Element.pierce),
  'club': WeaponProfile('club', Element.blunt),
  'mace': WeaponProfile('mace', Element.blunt, power: 110),
  'staff': WeaponProfile('staff', Element.blunt, power: 80),
  'long_sword': WeaponProfile('long_sword', Element.slash),
  'flame_sword': WeaponProfile('flame_sword', Element.slash, power: 110),
  'halberd': WeaponProfile('halberd', Element.pierce),
  'poleaxe': WeaponProfile('poleaxe', Element.slash),
  'trident': WeaponProfile('trident', Element.pierce),
  'lance': WeaponProfile('lance', Element.pierce, power: 120),
  'great_sword': WeaponProfile('great_sword', Element.slash, power: 115),
  'one_hand_slash': WeaponProfile('one_hand_slash', Element.slash),
  'sword_shield': WeaponProfile('sword_shield', Element.slash),
  'spear': WeaponProfile('spear', Element.pierce),
  'war_hammer': WeaponProfile('war_hammer', Element.blunt, power: 120),
  'bow': WeaponProfile('bow', Element.pierce, power: 90, ranged: true),
  'crossbow': WeaponProfile(
    'crossbow',
    Element.pierce,
    power: 85,
    ranged: true,
  ),
  'arbalest': WeaponProfile(
    'arbalest',
    Element.pierce,
    power: 130,
    ranged: true,
  ),
  'thrown': WeaponProfile('thrown', Element.pierce, power: 70, ranged: true),
  'axe': WeaponProfile('axe', Element.slash),
  'battle_axe': WeaponProfile('battle_axe', Element.slash, power: 115),
  'rapier': WeaponProfile('rapier', Element.pierce),
  'blowpipe': WeaponProfile(
    'blowpipe',
    Element.pierce,
    power: 80,
    ranged: true,
  ),
  'sling': WeaponProfile('sling', Element.blunt, power: 85, ranged: true),
  'natural_slash': WeaponProfile('natural_slash', Element.slash),
  'natural_pierce': WeaponProfile('natural_pierce', Element.pierce),
  'natural_blunt': WeaponProfile('natural_blunt', Element.blunt),
  'natural_hurl': WeaponProfile('natural_hurl', Element.blunt, ranged: true),
  'natural_fire': WeaponProfile('natural_fire', Element.fire, ranged: true),
  'natural_ice': WeaponProfile('natural_ice', Element.ice, ranged: true),
  'natural_lightning': WeaponProfile(
    'natural_lightning',
    Element.lightning,
    ranged: true,
  ),
  'natural_force': WeaponProfile('natural_force', Element.force, ranged: true),
  'natural_poison': WeaponProfile(
    'natural_poison',
    Element.poison,
    ranged: true,
  ),
};

/// The weapon for a key, falling back to bare hands.
WeaponProfile weaponFor(String key) =>
    weaponTable[key] ?? weaponTable['unarmed']!;

/// A row that fits a weapon kind when the RPG has nothing more specific
/// to say. The bridge is expected to do better — a lance and a dagger
/// are both 찌르는 — but a snapshot built from the kind alone still
/// fights sensibly.
String defaultWeaponKeyFor(WeaponKind kind) => switch (kind) {
  WeaponKind.bare => 'unarmed',
  WeaponKind.slash => 'one_hand_slash',
  WeaponKind.chop => 'club',
  WeaponKind.pierce => 'spear',
  WeaponKind.shoot => 'bow',
  WeaponKind.special => 'natural_slash',
};

/// Enemies whose weapon is in their name.
///
/// Named weapons override the strength-based fallback.
const Map<String, String> enemyWeapons = {
  // Part 3
  'troll_hunter': 'bow',
  'orc_soldier': 'halberd',
  'troll_knight': 'lance',
  'royal_guard_knight': 'lance',
  'knight_dracon': 'lance',
  'lore_knight': 'long_sword',
  'variant_knight': 'long_sword',
  'bodyguard_knight': 'long_sword',
  // Parts 1 and 2
  'skeleton_soldier': 'long_sword',
  'man_eating_wolf': 'natural_pierce',
  'giant': 'club',
  'troll': 'club',
  'ogre': 'mace',
  'skeleton': 'long_sword',
  'devil_hunter': 'halberd',
  'death_knight': 'great_sword',
  'black_knight': 'great_sword',
  'wolf': 'natural_pierce',
  'basilisk': 'natural_pierce',
  'dragon': 'natural_slash',
};

/// What an enemy fights with: its named weapon, or what a creature of
/// that strength looks like it swings.
String enemyWeaponKey({required String key, required int strength}) {
  final named = enemyWeapons[key];
  if (named != null) return named;
  if (strength <= 0) return 'unarmed';
  if (strength >= 30) return 'great_sword';
  if (strength >= 18) return 'halberd';
  if (strength >= 10) return 'long_sword';
  return 'unarmed';
}
