import 'package:lore_battle/lore_battle.dart';
import 'package:lore_battle_power/lore_battle_power.dart';
import 'package:lore_battle_simulator/sheet.dart';
import 'package:lore_battle_simulator/simulator.dart';

import 'sheet.dart' show read, save;

void main(List<String> args) {
  if (args case [final input, final result, final output]) {
    final data = read(input);
    final results = read(result);
    check(digest(data) == results['sheet'], 'Input mismatch');
    final entries = <Json>[];
    for (final row in (data['rows'] as List).cast<Json>()) {
      final features = EncounterFeatures(BattleSetup.fromJson(row['setup']));
      final ratio = features.base.ratio;
      check(ratio == row['ratio'], 'Power mismatch ${row['id']}');
      final outcomes = results['results']['${row['id']}'] as Json;
      final summary = <String, dynamic>{};
      for (final opening in ['current', 'enemy', 'normal', 'party']) {
        final counts = <String, int>{};
        for (final run in (outcomes[opening] as List).cast<Json>()) {
          final status = run['status'] == 'retreated'
              ? 'retreated'
              : (row['initial'] as List).isNotEmpty || run['summoned'] == true
              ? 'immune'
              : run['status'] as String;
          counts[status] = (counts[status] ?? 0) + 1;
        }
        summary[opening] = counts;
      }
      entries.add({
        'id': row['id'],
        'scene': row['scene'],
        'cohort': row['cohort'],
        'extra': row['extra'],
        'roster': row['roster'],
        'profile': row['profile'],
        'ratio': ratio,
        'opening': row['opening'],
        'initial': row['initial'],
        'features': features.predictors(PowerOpening.enemy).take(6).toList(),
        'results': summary,
      });
    }
    save(output, {'input': digest(data), 'rows': entries});
  } else {
    throw ArgumentError('INPUT RESULTS OUTPUT');
  }
}
