import 'power.dart';
import 'simulator.dart';

const trialLimit = 50;
const limits = [10, 20, 30, 40, 50, 60, 75, 100, 200, 500];
const bands = [0.0, 1 / 3, 0.5, 0.6, 2 / 3, 0.75, 0.8, 0.9, 1.01];

/// Simulated stops are a separate projection. A finished round wins ties.
String stopAt(
  String status,
  int rounds,
  int limit, {
  required bool canEscape,
  bool allowDraw = false,
}) {
  if (rounds <= limit && status != 'roundLimit') return status;
  if (rounds < limit ||
      const {'unsupported', 'exception', 'stepLimit'}.contains(status))
    return status;
  return allowDraw && canEscape ? 'draw' : 'manual';
}

Json classify(Json observed, Json audit, List<int> seeds) {
  final counts = <String, int>{}, missing = <String, List<int>>{};
  final over = {for (final n in limits) '$n': <String, int>{}};
  final first = <String, int>{};
  var total = 0;
  for (var i = 0; i < seeds.length; i++) {
    final seed = seeds[i];
    final status = observed['statuses'][i] as String;
    final rounds = audit['rounds'][i] as int;
    final reason = audit['initial'].isNotEmpty
        ? 'initial'
        : audit['summons'].containsKey('$seed')
        ? 'summoned'
        : const {'win', 'lose', 'injury', 'surrender'}.contains(status)
        ? null
        : status;
    if (reason != null) {
      (missing[reason] ??= []).add(seed);
      continue;
    }
    total++;
    first.putIfAbsent(status, () => seed);
    counts[status] = (counts[status] ?? 0) + 1;
    for (final limit in limits) {
      if (stopAt(status, rounds, limit, canEscape: true) == 'manual') {
        final c = over['$limit']!;
        c[status] = (c[status] ?? 0) + 1;
      }
    }
  }
  return {
    'n': total,
    'wins': counts['win'] ?? 0,
    'counts': counts,
    'excluded': missing,
    'first': first,
    'over': over,
  };
}

num score(Json r, String model) => r['powers'][model]['share'];
double? rate(num w, num n) => n == 0 ? null : w / n;
int nOf(Json r) => r['safety']['n'];
int wins(Json r) => r['safety']['wins'];
bool danger(Json r) => nOf(r) >= 10 && wins(r) * 10 < nOf(r) * 9;

/// Pick on train only. Use whole tied scores and never split a formation.
double? calibrate(List<Json> train, String model) {
  final sorted = train.where((r) => nOf(r) >= 10).toList()
    ..sort((a, b) => score(b, model).compareTo(score(a, model)));
  var n = 0, w = 0;
  double? threshold;
  for (var i = 0; i < sorted.length; i++) {
    final r = sorted[i];
    n += nOf(r);
    w += wins(r);
    final x = score(r, model);
    if (i + 1 < sorted.length && x == score(sorted[i + 1], model)) continue;
    if (x > 0 && i + 1 >= 50 && 100 * w >= 95 * n) threshold = x.toDouble();
  }
  return threshold;
}

/// Chance a randomly drawn winning seed outranks a non-win. Ties earn half.
double? auc(List<Json> rows, String model, String mode) {
  final byScore = <num, List<int>>{};
  for (final r in rows) {
    final v = byScore.putIfAbsent(score(r, model), () => [0, 0]);
    final c = r[mode];
    v[0] += c['wins'] as int;
    v[1] += (c['n'] - c['wins']) as int;
  }
  var good = 0.0, w = 0, l = 0;
  for (final x in byScore.keys.toList()..sort()) {
    final v = byScore[x]!;
    good += v[0] * (l + v[1] / 2);
    w += v[0];
    l += v[1];
  }
  return rate(good, w * l);
}

Json totals(Iterable<Json> rows, String mode) {
  var n = 0, w = 0, used = 0;
  final excluded = <String, int>{}, counts = <String, int>{};
  final over = {for (final t in limits) '$t': <String, int>{}};
  void add(Map<String, int> m, String k, int value) =>
      m[k] = (m[k] ?? 0) + value;
  for (final r in rows) {
    final v = r[mode];
    n += v['n'] as int;
    w += v['wins'] as int;
    if (v['n'] > 0) used++;
    (v['excluded'] as Json).forEach((k, s) => add(excluded, k, s.length));
    (v['counts'] as Json).forEach((k, v) => add(counts, k, v));
    for (final t in limits) {
      (v['over']['$t'] as Json).forEach((k, v) => add(over['$t']!, k, v));
    }
  }
  return {
    'rows': used,
    'n': n,
    'wins': w,
    'rate': rate(w, n),
    'counts': counts,
    'excluded': excluded,
    'over': over,
  };
}

Json evaluateModel(List<Json> test, String model, double? threshold) {
  final usable = test.where((r) => nOf(r) >= 10).toList();
  final allowed = usable
      .where((r) => threshold != null && score(r, model) >= threshold)
      .toList();
  final unsafe = usable.where(danger).length;
  final incorrect = allowed.where(danger).toList()
    ..sort((a, b) => (wins(a) / nOf(a)).compareTo(wins(b) / nOf(b)));
  final denied =
      usable
          .where(
            (r) =>
                wins(r) == nOf(r) &&
                (threshold == null || score(r, model) < threshold),
          )
          .toList()
        ..sort((a, b) => score(a, model).compareTo(score(b, model)));
  Json sample(Json r) => {
    'id': r['id'],
    'share': score(r, model),
    'wins': wins(r),
    'n': nOf(r),
    'first': r['safety']['first'],
  };
  final bins = <Json>[];
  for (var i = 0; i < bands.length - 1; i++) {
    final group = test
        .where(
          (r) => score(r, model) >= bands[i] && score(r, model) < bands[i + 1],
        )
        .toList();
    bins.add({
      'from': bands[i],
      'to': bands[i + 1],
      'safety': totals(group, 'safety'),
      'finish': totals(group, 'finish'),
    });
  }
  return {
    'threshold': threshold,
    'eligible': usable.length,
    'allowed': allowed.length,
    'coverage': rate(allowed.length, usable.length),
    'dangerous': unsafe,
    'falseSafe': incorrect.length,
    'falseSafeRate': rate(incorrect.length, unsafe),
    'allowedSample': totals(allowed, 'safety'),
    'safetyAuc': auc(test, model, 'safety'),
    'finishAuc': auc(test, model, 'finish'),
    'overestimates': incorrect.take(5).map(sample).toList(),
    'underestimates': denied.take(5).map(sample).toList(),
    'bins': bins,
  };
}

/// Compare rankings at the menu's coverage, without tuning to test outcomes.
/// Ties at the boundary are included even if this admits a few extra rows.
Json matchedCoverage(List<Json> test) {
  final eligible = test.where((r) => nOf(r) >= 10).toList();
  final target = eligible.where((r) => score(r, 'grade') >= .5).length;
  bool harmed(Json r) {
    final counts = r['safety']['counts'];
    return ((counts['injury'] ?? 0) + (counts['lose'] ?? 0)) * 10 > nOf(r);
  }

  final result = <String, dynamic>{};
  for (final model in models) {
    final values = eligible.map((r) => score(r, model)).toList()
      ..sort((a, b) => b.compareTo(a));
    final threshold = model == 'grade'
        ? 0.5
        : target == 0
        ? 2.0
        : values[target - 1];
    final allowed = eligible
        .where((r) => score(r, model) >= threshold)
        .toList();
    final counts = totals(allowed, 'safety');
    result[model] = {
      'threshold': threshold,
      'allowed': allowed.length,
      'eligible': eligible.length,
      'danger': eligible.where(danger).length,
      'falseSafe': allowed.where(danger).length,
      'harm': eligible.where(harmed).length,
      'falseHarm': allowed.where(harmed).length,
      'n': counts['n'],
      'counts': counts['counts'],
      'rate': counts['rate'],
    };
  }
  return result;
}

Json study(List<Json> rows) {
  final train = rows.where((r) => r['split'] == 'train').toList();
  final test = rows.where((r) => r['split'] != 'train').toList();
  final thresholds = {
    for (final model in models) model: calibrate(train, model),
  };
  return {
    'safety': totals(rows, 'safety'),
    'finish': totals(rows, 'finish'),
    'matched': matchedCoverage(test),
    'splits': {
      for (final k in rows.map((r) => r['split']).toSet())
        k: totals(rows.where((r) => r['split'] == k), 'safety'),
    },
    'test': {
      for (final m in models) m: evaluateModel(test, m, thresholds[m]),
      'menu': evaluateModel(test, 'grade', .5),
      'exploratory3x': evaluateModel(test, 'autoIndividual', .75),
    },
    'testBySplit': {
      for (final k in test.map((r) => r['split']).toSet())
        k: {
          for (final m in models)
            m: auc(test.where((r) => r['split'] == k).toList(), m, 'safety'),
        },
    },
  };
}
