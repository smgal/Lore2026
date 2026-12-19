import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_simulator/field_v2.dart';
import 'package:lore_battle_simulator/outcome_v6.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'boundary.dart' as v7;
import 'sheet.dart' show read, save;

const repeats = 16;
const stressRepeats = 64;
const targets = [0.65, 1.0, 1.5];
const windows = [0.15, 0.15, 0.2];
const openings = ['current', 'enemy', 'normal', 'party'];

Json freeze(Json source, Json previous, Json previousResults) {
  final rows = <Json>[];
  final families = <Json>[];
  final prior = (previous['rows'] as List).cast<Json>();
  check(digest(previous) == previousResults['sheet'], 'v7 input mismatch');
  final selected = <String>{};

  void addRow(Json family, BattleSetup setup, String roster, String hp) {
    final trial = FieldTrial({}, setup);
    rows.add({
      'id': rows.length + 1,
      'family': family['id'],
      'scene': family['scene'],
      'cohort': family['cohort'],
      'extra': family['extra'],
      'roster': roster,
      'profile': hp,
      'count': setup.enemyKeys.length,
      'ratio': trial.power.ratio,
      'initial': trial.initial,
      'opening': trial.sim.opening.name,
      'setup': setup.toJson(),
      'seed': family['seed'],
      'retreatSeed': family['retreatSeed'],
      'samples': family['samples'],
    });
  }

  Json familyOf(Json anchor, String cohort, int samples, {double? target}) {
    final family = <String, dynamic>{
      'id': families.length + 1,
      'scene': anchor['scene'],
      'extra': anchor['extra'],
      'cohort': cohort,
      'anchor': anchor['id'],
      if (target != null) 'target': target,
      'seed': 900000001 + families.length * stressRepeats,
      'retreatSeed': 910000001 + families.length * stressRepeats,
      'samples': samples,
    };
    families.add(family);
    return family;
  }

  for (final scene in (source['scenes'] as Json).entries) {
    final base = scene.value['setup'] as Json;
    final party = (base['party'] as List).cast<Json>();
    final regular = party.where((c) => c['slot'] != assistantSeat).length;
    for (var t = 0; t < targets.length; t++) {
      final target = targets[t];
      final candidates =
          prior
              .where(
                (r) =>
                    r['scene'] == scene.key &&
                    r['ratio'] != null &&
                    (r['ratio'] - target).abs() <= windows[t] &&
                    (r['initial'] as List).isEmpty,
              )
              .toList()
            ..sort((a, b) {
              final distance =
                  (a['ratio'] - target).abs().compareTo(
                        (b['ratio'] - target).abs(),
                      )
                      as int;
              return distance != 0
                  ? distance
                  : (a['id'] as int).compareTo(b['id']);
            });
      var count = 0;
      for (final anchor in candidates) {
        final keys = (anchor['setup']['enemyKeys'] as List).cast<String>();
        if (!selected.add(digest([scene.key, keys]))) continue;
        final family = familyOf(anchor, 'controlled', repeats, target: target);
        final adjacent = keys.length == 1
            ? [...keys, keys.first]
            : keys.sublist(0, keys.length - 1);
        for (final enemies in [keys, adjacent]) {
          final rosters = <String, List<int>>{
            'original': party.map((c) => c['slot'] as int).toList(),
            if (regular == 5) 'balanced3': [0, 2, 3, assistantSeat],
            if (regular == 5) 'front3': [0, 1, 2, assistantSeat],
          };
          for (final roster in rosters.entries) {
            for (final profile in [
              'base',
              'all60',
              'all30',
              if (regular > 1) 'lead60',
            ]) {
              final setup = BattleSetup.fromJson({
                ...base,
                'enemyKeys': enemies,
                'party': [
                  for (final c in party)
                    if (roster.value.contains(c['slot']))
                      {
                        ...c,
                        if (c['slot'] != assistantSeat &&
                            profile != 'base' &&
                            (profile != 'lead60' || c['slot'] == 0))
                          'hp': min(
                            c['hp'] as int,
                            (c['maxHp'] * (profile == 'all30' ? 30 : 60) +
                                    99) ~/
                                100,
                          ),
                      },
                ],
              });
              addRow(family, setup, roster.key, profile);
            }
          }
        }
        if (++count == 3) break;
      }
    }
  }

  final mixed = <String, List<({Json row, double rate})>>{};
  for (final row in prior) {
    if ((row['initial'] as List).isNotEmpty) continue;
    final runs = (previousResults['results']['${row['id']}']['current'] as List)
        .cast<Json>();
    final valid = runs.where((r) => r['summoned'] != true);
    final wins = valid.where((r) => r['status'] == 'win').length;
    final losses = valid.where((r) => r['status'] == 'lose').length;
    if (wins == 0 || losses == 0) continue;
    mixed.putIfAbsent('${row['band']}/${row['reduced']}', () => []).add((
      row: row,
      rate: wins / (wins + losses),
    ));
  }
  for (final group in mixed.values) {
    group.sort((a, b) {
      final d = (a.rate - .5).abs().compareTo((b.rate - .5).abs());
      return d != 0 ? d : (a.row['id'] as int).compareTo(b.row['id']);
    });
    for (final item in group.take(4)) {
      final anchor = item.row;
      final family = familyOf(anchor, 'stress', stressRepeats);
      addRow(
        family,
        BattleSetup.fromJson(anchor['setup']),
        anchor['reduced'] ? 'balanced3' : 'original',
        anchor['profile'],
      );
    }
  }
  return {
    'version': 8,
    'source': digest(source),
    'previous': digest(previous),
    'previousResults': digest(previousResults['results']),
    'families': families,
    'rows': rows,
  };
}

Json evaluate(Json row) => {
  for (final opening in openings)
    opening: evaluateOpening(row, opening).toList(),
};

Iterable<Json> evaluateOpening(Json row, String opening) sync* {
  final simulator = Simulator(
    BattleSetup.fromJson(row['setup']),
    Policy({...outcomePolicy.toJson(), 'opening': opening}),
  );
  for (var i = 0; i < (row['samples'] as int); i++) {
    yield v7.run(simulator, row, i);
  }
}

Future<void> main(List<String> args) async {
  if (args case ['freeze', final path]) {
    final data = freeze(
      read('sheets/risk-v5.json.gz'),
      read('sheets/boundary-v7.json.gz'),
      read('sheets/boundary-results-v7.json.gz'),
    );
    save(path, data);
    print(
      '${data['families'].length} families, ${data['rows'].length} rows, ${digest(data)}',
    );
  } else if (args case ['run', final input, final path]) {
    check(!File(path).existsSync(), 'Output already exists');
    final data = read(input);
    final rows = (data['rows'] as List).cast<Json>();
    final results = <String, dynamic>{};
    final watch = Stopwatch()..start();
    const workers = 4;
    for (var start = 0; start < rows.length; start += 160) {
      final chunk = rows.skip(start).take(160).toList();
      final parts = await Future.wait([
        for (var j = 0; j < workers; j++)
          Isolate.run(
            () => {
              for (var i = j; i < chunk.length; i += workers)
                '${chunk[i]['id']}': evaluate(chunk[i]),
            },
          ),
      ]);
      for (var i = 0; i < chunk.length; i++) {
        final key = '${chunk[i]['id']}';
        results[key] = parts[i % workers][key];
      }
      print(
        '${results.length}/${rows.length} rows, ${watch.elapsed.inSeconds}s',
      );
    }
    save(path, {'sheet': digest(data), 'results': results});
    print(digest(results));
  } else if (args case [
    'replay',
    final input,
    final id,
    final opening,
    final index,
    final path,
  ]) {
    final data = read(input);
    final row = (data['rows'] as List).cast<Json>().singleWhere(
      (r) => r['id'] == int.parse(id),
    );
    final i = int.parse(index);
    check(openings.contains(opening), 'Unknown opening $opening');
    check(i >= 0 && i < row['samples'], 'Seed index out of range');
    final simulator = Simulator(
      BattleSetup.fromJson(row['setup']),
      Policy({...outcomePolicy.toJson(), 'opening': opening}),
    );
    final result = simulator.run(
      row['seed'] + i,
      retreatSeed: row['retreatSeed'] + i,
      trace: true,
      measure: true,
      trackHalfHp: true,
    );
    save(path, {'row': row, 'opening': opening, 'index': i, 'result': result});
    print('${result['status']} in ${result['rounds']} rounds');
  } else {
    throw ArgumentError(
      'freeze OUTPUT | run INPUT OUTPUT | replay INPUT ID OPENING INDEX OUTPUT',
    );
  }
}
