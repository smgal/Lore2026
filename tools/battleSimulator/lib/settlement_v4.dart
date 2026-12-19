import 'field_v2.dart';
import 'risk_v3.dart';
import 'sheet.dart';
import 'simulator.dart';

/// Reconstruct the injury detail omitted from the compact v3 results.
/// The counterfactual decision uses only the original 32 prediction seeds.
Json auditQuickWins(Json data, Json report) {
  check(data['version'] == 3 && report['sheet'] == digest(data), 'v3 입력 불일치');
  final cases = <Json>[];
  final counts = <String, int>{};
  void count(String key) => counts[key] = (counts[key] ?? 0) + 1;
  for (final row in (data['rows'] as List).cast<Json>()) {
    if (data['extra'].contains(row['scene'])) continue;
    final id = row['id'];
    final old = report['results'][id]['all60'] as Json;
    if (old['opening'] != 'normal' || !old['candidate'] || old['guarded'])
      continue;
    final runs = (old['runs'] as List).cast<Json>();
    bool quick(Json run) =>
        run['status'] == 'win' &&
        run['rounds'] == 1 &&
        !run.containsKey('summoned');
    if (!runs.any(quick)) continue;
    final setup = riskSetup(data['scenes'][row['scene']], row, Health.all60);
    final trial = FieldTrial(row, setup);
    final decision = decisions(trial, study: RiskStudy.v4);
    final preview = decision['preview'] as Json;
    final overlap = preview['winningInjuries'] as int;
    final original = {...preview}..remove('winningInjuries');
    check(
      digest(original) == digest(old['preview']) && !decision['guarded'],
      'v3 예측 재생 불일치 $id',
    );
    count('rows');
    for (final (index, run) in runs.indexed) {
      if (!quick(run)) continue;
      final replay = trial.run(index, trace: true);
      check(quick(replay), 'v3 결과 재생 불일치 $id $index');
      final actual = replay['injury'] != null ? 'injured' : 'clear';
      final group = decision['settled']
          ? 'recovered'
          : overlap > 0
          ? 'stillRisky'
          : 'noOverlap';
      count('wins');
      count(actual);
      count(group);
      count('$group/$actual');
      cases.add({
        'id': id,
        'seed': replay['seed'],
        'scene': row['scene'],
        'riskCount': preview['riskCount'],
        'winningInjuries': overlap,
        'group': group,
        if (replay['injury'] != null) 'injury': replay['injury'],
      });
    }
  }
  return {'sheet': report['sheet'], 'counts': counts, 'cases': cases};
}
