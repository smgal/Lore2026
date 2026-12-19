import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:lore_battle_simulator/bindings.g.dart'
    show retreatPercent, standsGround;
import 'package:lore_battle_simulator/outcome_v6.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'boundary.dart' as v7;
import 'sheet.dart' show read, save;

const draws = 150;
const samples = 8;

Json freeze(Json source, {bool large = false}) {
  final random = Random(large ? 20261226 : 20261225);
  final rows = <Json>[];
  for (final entry in (source['scenes'] as Json).entries) {
    final scene = entry.value as Json;
    final base = scene['setup'] as Json;
    final party = (base['party'] as List).cast<Json>();
    final regular = party.where((c) => c['slot'] != assistantSeat).toList();
    final pool = [
      for (final id in scene['pool']) enemyByLegacyId(base['episode'], id)!.key,
    ];
    for (var draw = 0; draw < (large ? 40 : draws); draw++) {
      final keys = List.generate(
        large ? random.nextInt(3) + 6 : random.nextInt(scene['maxEnemies']) + 1,
        (_) => pool[random.nextInt(pool.length)],
      );
      final offset = rows.length * samples;
      for (final profile in [
        'base',
        'all60',
        'all30',
        if (regular.length > 1) 'one60',
      ]) {
        final injured = regular[draw % regular.length]['slot'];
        final setup = BattleSetup.fromJson({
          ...base,
          'enemyKeys': keys,
          'party': [
            for (final member in party)
              {
                ...member,
                if (member['slot'] != assistantSeat &&
                    profile != 'base' &&
                    (profile != 'one60' || member['slot'] == injured))
                  'hp': min(
                    member['hp'] as int,
                    (member['maxHp'] * (profile == 'all30' ? 30 : 60) + 99) ~/
                        100,
                  ),
              },
          ],
        });
        rows.add({
          'id': rows.length + 1,
          'scene': entry.key,
          'extra': source['extra'].contains(entry.key),
          'profile': profile,
          'setup': setup.toJson(),
          'seed': (large ? 960000001 : 940000001) + offset,
          'retreatSeed': (large ? 970000001 : 950000001) + offset,
        });
      }
    }
  }
  return {
    'version': 9,
    'source': digest(source),
    'samples': samples,
    'rows': rows,
  };
}

Json evaluate(Json row) {
  final setup = BattleSetup.fromJson(row['setup']);
  final legacy = Simulator(setup, outcomePolicy);
  final ordinary = legacy.start['partyAgility'] > legacy.start['enemyAgility']
      ? PowerOpening.normal
      : PowerOpening.enemy;
  final assessment = EncounterAssessment(setup, ordinary);
  final oldPriority = legacy.grade == EncounterGrade.overwhelming;
  final newPriority = assessment.grade == PowerGrade.overwhelming;
  final retreatable = !setup.enemyKeys.any(standsGround);
  final percent = retreatPercent(legacy.start['enemyAgility']);
  final openingResults = <String, dynamic>{};
  for (final opening in {
    ordinary.name,
    if (oldPriority || newPriority) 'party',
  }) {
    final simulator = Simulator(
      setup,
      Policy({...outcomePolicy.toJson(), 'opening': opening}),
    );
    openingResults[opening] = [
      for (var i = 0; i < samples; i++) v7.run(simulator, row, i),
    ];
  }
  return {
    'ratio': assessment.base.ratio,
    'probability': assessment.winProbability,
    'grade': assessment.grade.name,
    'immune': assessment.immune,
    'ordinary': ordinary.name,
    'oldPriority': oldPriority,
    'oldAuto': legacy.healthy && legacy.grade != EncounterGrade.dangerous,
    'healthy': legacy.healthy,
    'retreatable': retreatable,
    'retreatPercent': percent,
    'rolls': [
      for (var i = 0; i < samples; i++)
        Random(row['retreatSeed'] + i).nextInt(100),
    ],
    'runs': openingResults,
  };
}

Future<void> main(List<String> args) async {
  if (args case ['freeze' || 'freeze-large', final path]) {
    final data = freeze(
      read('sheets/risk-v5.json.gz'),
      large: args.first == 'freeze-large',
    );
    save(path, data);
    print('${data['rows'].length} rows ${digest(data)}');
  } else if (args case ['run', final path, final output]) {
    check(!File(output).existsSync(), 'Output exists');
    final data = read(path);
    final rows = (data['rows'] as List).cast<Json>();
    final all = <String, dynamic>{};
    final watch = Stopwatch()..start();
    for (var start = 0; start < rows.length; start += 320) {
      final chunk = rows.skip(start).take(320).toList();
      final parts = await Future.wait([
        for (var worker = 0; worker < 4; worker++)
          Isolate.run(
            () => {
              for (var i = worker; i < chunk.length; i += 4)
                '${chunk[i]['id']}': evaluate(chunk[i]),
            },
          ),
      ]);
      for (var i = 0; i < chunk.length; i++) {
        final key = '${chunk[i]['id']}';
        all[key] = parts[i % 4][key];
      }
      print('${all.length}/${rows.length} ${watch.elapsed.inSeconds}s');
    }
    save(output, {'sheet': digest(data), 'results': all});
    print(digest(all));
  } else {
    throw ArgumentError(
      'freeze OUTPUT | freeze-large OUTPUT | run INPUT OUTPUT',
    );
  }
}
