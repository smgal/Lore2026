import 'dart:math';
import 'package:lore_battle/lore_battle.dart';
import 'bindings.g.dart';
export 'bindings.g.dart' show fitForAuto, EncounterGrade;
part 'scenario.dart';

typedef Json = Map<String, dynamic>;

enum Opening { current, normal, enemy, party }

enum Mode { safety, finish }

class Simulator {
  Simulator(this.setup, this.policy) {
    validate(setup);
    final regular = setup.party.where((c) => !c.isAssistant);
    final average = regular.fold(0, (s, c) => s + c.level) / regular.length;
    // Match the adapter's prelude, including its lookup of base rows only.
    // Variant resolution for combat itself belongs to Battle.
    var strongest = 0;
    var totalAgility = 0;
    for (var i = 0; i < setup.enemyKeys.length; i++) {
      final row = enemyByKey(setup.episode, setup.enemyKeys[i]);
      final override = setup.enemyOverrides[i];
      strongest = max(strongest, override?.level ?? row?.level ?? 0);
      totalAgility += override?.agility ?? row?.agility ?? 0;
    }
    grade = gradeEncounter(average, strongest);
    healthy = regular.every(
      (c) => fitForAuto(c.hp, c.maxHp, c.dead == 0 && c.unconscious == 0),
    );
    final priority = grade == EncounterGrade.overwhelming;
    final agility = totalAgility ~/ setup.enemyKeys.length;
    final partyAgility =
        setup.party.fold(0, (s, c) => s + c.agility) ~/ setup.party.length;
    retreat = priority && !setup.enemyKeys.any(standsGround)
        ? retreatPercent(agility)
        : 0;
    opening = policy.opening != Opening.current
        ? policy.opening
        : priority
        ? Opening.party
        : partyAgility > agility
        ? Opening.normal
        : Opening.enemy;
    start = {
      'grade': grade.name,
      'partyLevel': average,
      'strongest': strongest,
      'partyAgility': partyAgility,
      'enemyAgility': agility,
      'opening': opening.name,
      'menuAuto': healthy && grade != EncounterGrade.dangerous,
      'retreatPercent': retreat,
    };
  }

  final BattleSetup setup;
  final Policy policy;
  late final EncounterGrade grade;
  late final bool healthy;
  late final int retreat;
  late final Opening opening;
  late final Json start;

  Json run(
    int seed, {
    bool trace = false,
    bool measure = false,
    bool trackHalfHp = false,
    int? retreatSeed,
    void Function(EnemyView enemy)? onReinforcement,
  }) {
    final log = <Json>[];
    final result = <String, dynamic>{
      'seed': seed,
      'rounds': 0,
      'steps': 0,
      'surrenders': 0,
    };
    Json end(String status) => result..['status'] = status;
    try {
      final input = BattleSetup.fromJson({
        ...setup.toJson(),
        'seed': seed,
        'enemyActsFirst': opening == Opening.enemy,
        'partyActsFirst': opening == Opening.party,
      });
      final b = Battle(input, allowCompanionAutoBattle: true);
      var peak = 0.0;
      var down = false;
      var dead = false;
      var halfHp = false;
      if (trace)
        result.addAll({
          'setup': input.toJson(),
          'policy': policy.toJson(),
          'start': start,
          'log': log,
        });
      try {
        if (policy.opening == Opening.current && retreat > 0) {
          // Fixed app replays reuse the battle seed. Field trials can draw
          // pre-battle retreat independently from the battle itself.
          final roll = Random(retreatSeed ?? seed).nextInt(100);
          result['retreatRoll'] = roll;
          if (roll < retreat) return end('retreated');
          if (policy.release) return end('released');
        }
        if ((!healthy && policy.mode == Mode.safety) ||
            (!policy.force && (!healthy || grade == EncounterGrade.dangerous)))
          return end('unavailable');
        var injured = false;
        for (var step = 1; step <= policy.maxSteps; step++) {
          final d = b.pendingDecision;
          BattleCommand? command;
          if (d is ActionDecision &&
              d.options.contains(BattleAction.autoBattle)) {
            command = ChooseAction(d.slot, BattleAction.autoBattle);
          } else if (d is SurrenderDecision) {
            result['surrenders']++;
            if (policy.mode == Mode.safety ||
                policy.response == SurrenderResponse.recruit && !d.canRecruit) {
              result['pending'] = {
                'type': 'surrender',
                'slot': d.slot,
                'enemyIndex': d.enemyIndex,
                'canRecruit': d.canRecruit,
              };
              return end(
                policy.mode == Mode.safety ? 'surrender' : 'unsupported',
              );
            }
            command = ChooseSurrender(d.slot, policy.response!);
          } else if (d != null) {
            result['decision'] = d.runtimeType.toString();
            return end('unsupported');
          }
          result['steps'] = step;
          final previous = b.round;
          final events = command == null
              ? b.advance()
              : b.applyCommand(command);
          final boundary = b.round > previous && previous > 0;
          if (onReinforcement != null) {
            for (final event in events.whereType<EnemySummoned>()) {
              onReinforcement(b.enemies[event.enemyIndex]);
            }
          }
          if (measure || trackHalfHp) {
            for (final c in b.party) {
              if (c.snapshot.isAssistant) continue;
              if (trackHalfHp && c.hp * 2 <= c.snapshot.maxHp) halfHp = true;
              if (!measure) continue;
              if (previous <= 1 && c.snapshot.maxHp > 0) {
                peak = max(
                  peak,
                  (c.snapshot.hp - max(0, c.hp)) / c.snapshot.maxHp,
                );
              }
              down |= !c.isConscious;
              dead |= c.dead > 0;
            }
          }
          if (trace) {
            log.add({
              'step': step,
              'round': max(1, previous),
              if (command != null) 'command': command.toJson(),
              'events': [
                for (final e in events)
                  if (!(boundary && e is RoundStarted)) eventJson(e),
              ],
              'hp': [for (final c in b.party) c.hp],
            });
          }
          if (!injured) {
            for (final c in b.party) {
              if (!c.snapshot.isAssistant &&
                  !fitForAuto(c.hp, c.snapshot.maxHp, c.isConscious)) {
                injured = true;
                result['injury'] = {
                  'round': max(1, previous),
                  'slot': c.slot,
                  'hp': c.hp,
                  'step': step,
                };
                break;
              }
            }
          }
          if (b.isFinished) return end(b.outcome!.resultCode.name);
          if (boundary) {
            if (injured && policy.mode == Mode.safety) return end('injury');
            if (previous >= policy.maxRounds) return end('roundLimit');
            if (trace)
              log.add({
                'round': b.round,
                'events': events
                    .whereType<RoundStarted>()
                    .map(eventJson)
                    .toList(),
              });
          }
          result['rounds'] = b.round;
        }
        return end('stepLimit');
      } finally {
        if (b.isFinished) result['rounds'] = b.round;
        if (trackHalfHp) result['halfHp'] = halfHp;
        if (measure) {
          result.addAll({
            'firstDamage': peak,
            'down': down ? 1 : 0,
            'dead': dead ? 1 : 0,
            'mp': b.party.fold<int>(0, (s, c) => s + c.snapshot.mp - c.mp),
            'arrows': input.arrows - b.arrows,
            'gold': b.outcome?.goldGained ?? 0,
            'xp': {
              for (final c
                  in b.outcome?.combatants ?? const <CombatantResult>[])
                '${c.slot}': c.experienceGained,
            },
            'hp': [for (final c in b.party) c.hp],
          });
        }
        if (trace) result['final'] = stateOf(b);
      }
    } catch (e, stack) {
      result['error'] = e.toString();
      if (trace) result['stack'] = stack.toString();
      return end('exception');
    }
  }

  Json batch(int first, int count) {
    if (count <= 0) throw ArgumentError('count');
    final counts = <String, int>{};
    final seeds = <String, List<int>>{};
    var offers = 0;
    for (var i = 0; i < count; i++) {
      final r = run(first + i);
      final status = r['status'] as String;
      counts.update(status, (n) => n + 1, ifAbsent: () => 1);
      if (status != 'win') (seeds[status] ??= []).add(first + i);
      offers += r['surrenders'] as int;
    }
    if (counts.values.reduce((a, b) => a + b) != count)
      throw StateError('표본 수 불일치');
    return {
      'start': start,
      'samples': count,
      'counts': counts,
      'nonWinSeeds': seeds,
      'surrenders': offers,
    };
  }
}

Json stateOf(Battle b) => {
  'party': [
    for (final c in b.party)
      {
        'slot': c.slot,
        'hp': c.hp,
        'mp': c.mp,
        'rank': c.rank,
        'ac': c.ac,
        'poison': c.poison,
        'unconscious': c.unconscious,
        'dead': c.dead,
        'departed': c.departed,
        'xp': c.experienceGained,
      },
  ],
  'enemies': [
    for (final e in b.enemies)
      {
        'key': e.key,
        'hp': e.hp,
        'sp': e.sp,
        'distance': e.distanceCells,
        'poison': e.poison,
        'unconscious': e.unconscious,
        'dead': e.dead,
        'fled': e.fled,
        'recruited': e.recruited,
      },
  ],
  'arrows': b.arrows,
  'consumables': b.consumables,
  'outcome': b.outcome?.toJson(),
};
