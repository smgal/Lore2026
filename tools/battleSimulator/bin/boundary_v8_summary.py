"""Validate and summarize the matched v8 sample using the standard library."""
import argparse
import bisect
import collections
import gzip
import hashlib
import json
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FINE = [0, .5, .6, .65, .7, .75, .8, .85, .9, .95, 1, 1.05, 1.1,
        1.2, 1.3, 1.4, 1.5, 1.6, 1.75, 2, 3]
GRADE = [0, .65, 1, 1.5]
OPENINGS = ('current', 'enemy', 'normal', 'party')


def read(path):
    with gzip.open(path, 'rb') as stream:
        raw = stream.read()
    return json.loads(raw), hashlib.sha256(raw).hexdigest()


def band(ratio, edges):
    if ratio is None:
        return 'undefined'
    return str(edges[bisect.bisect_right(edges, ratio) - 1])


def classify(row, run):
    status = run['status']
    if status == 'retreated':
        return 'retreated'
    if row['initial'] or run.get('summoned'):
        return 'immune'
    return status if status in ('win', 'lose') else 'unresolved'


class Group:
    def __init__(self):
        self.counts = collections.Counter()
        self.families = set()
        self.rates = []
        self.family_counts = collections.defaultdict(collections.Counter)

    def add(self, row, runs):
        self.families.add(row['family'])
        counts = collections.Counter()
        for run in runs:
            status = classify(row, run)
            counts[status] += 1
            if status == 'immune':
                counts['immune_' + run['status']] += 1
                counts['initial_immune' if row['initial'] else 'summoned_immune'] += 1
            elif status == 'unresolved':
                counts['unresolved_' + run['status']] += 1
            if status in ('win', 'lose', 'unresolved'):
                for field in ('halfHp', 'down', 'death'):
                    counts[field] += bool(run.get(field))
        self.counts.update(counts)
        self.family_counts[row['family']].update(counts)
        if counts['win'] + counts['lose']:
            self.rates.append(rate(counts))

    def report(self):
        family_rates = [rate(c) for c in self.family_counts.values() if rate(c) is not None]
        return {**self.counts, 'rate': rate(self.counts), 'families': len(self.families),
                'decidedFamilies': len(family_rates), 'decidedRows': len(self.rates),
                'mixedRows': sum(0 < r < 1 for r in self.rates),
                'allWinRows': sum(r == 1 for r in self.rates),
                'allLoseRows': sum(r == 0 for r in self.rates),
                'familyMedian': statistics.median(family_rates) if family_rates else None,
                'familyMean': statistics.mean(family_rates) if family_rates else None}


def rate(counts):
    n = counts['win'] + counts['lose']
    return counts['win'] / n if n else None


class Pair:
    def __init__(self):
        self.counts = collections.Counter()
        self.ratios = []
        self.families = set()

    def add(self, a, b, runs_a, runs_b):
        self.families.add(a['family'])
        if a['ratio'] is not None and b['ratio'] is not None:
            self.ratios.append(b['ratio'] - a['ratio'])
        for x, y in zip(runs_a, runs_b):
            a_result, b_result = classify(a, x), classify(b, y)
            if a_result in ('win', 'lose') and b_result in ('win', 'lose'):
                self.counts[a_result + '_' + b_result] += 1
            else:
                self.counts['excluded'] += 1

    def report(self):
        c = self.counts
        n = sum(c[k] for k in ('win_win', 'win_lose', 'lose_win', 'lose_lose'))
        return {**c, 'families': len(self.families), 'decidedPairs': n,
                'rateBefore': (c['win_win'] + c['win_lose']) / n if n else None,
                'rateAfter': (c['win_win'] + c['lose_win']) / n if n else None,
                'delta': (c['lose_win'] - c['win_lose']) / n if n else None,
                'medianRatioDelta': statistics.median(self.ratios) if self.ratios else None}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', type=Path, default=ROOT / 'sheets/boundary-v8.json.gz')
    parser.add_argument('--results', type=Path, default=ROOT / 'sheets/boundary-results-v8.json.gz')
    args = parser.parse_args()
    data, digest = read(args.input)
    report, _ = read(args.results)
    old, old_digest = read(ROOT / 'sheets/boundary-v7.json.gz')
    old_report, _ = read(ROOT / 'sheets/boundary-results-v7.json.gz')
    assert data['previous'] == old_digest == old_report['sheet']
    assert digest == report['sheet']
    families = {f['id']: f for f in data['families']}
    old_rows = {r['id']: r for r in old['rows']}
    results = report['results']
    assert set(results) == {str(r['id']) for r in data['rows']}
    seeds = set()
    retreat_seeds = set()
    for f in families.values():
        for i in range(f['samples']):
            assert f['seed'] + i not in seeds
            assert f['retreatSeed'] + i not in retreat_seeds
            seeds.add(f['seed'] + i)
            retreat_seeds.add(f['retreatSeed'] + i)
    assert seeds.isdisjoint(retreat_seeds)
    assert min(seeds) > max(r['seed'] + old['samples'] - 1 for r in old['rows'])
    groups = collections.defaultdict(Group)
    pairs = collections.defaultdict(Pair)
    matched = collections.defaultdict(dict)
    stress = []
    run_count = 0
    for row in data['rows']:
        family = families[row['family']]
        for key in ('scene', 'cohort', 'extra', 'seed', 'retreatSeed', 'samples'):
            assert row[key] == family[key]
        runs = results[str(row['id'])]
        assert set(runs) == set(OPENINGS)
        assert all(a['status'] == 'retreated' or a == b for a, b in zip(runs['current'], runs[row['opening']]))
        cohort = row['cohort'] + ('Extra' if row['extra'] else '')
        for opening, outcomes in runs.items():
            assert len(outcomes) == row['samples']
            run_count += len(outcomes)
            fine = band(row['ratio'], FINE)
            grade = band(row['ratio'], GRADE)
            for dimension in ('all', row['roster'], row['profile'], f"enemies{row['count']}"):
                for key in (f'{cohort}/{opening}/fine/{fine}/{dimension}',
                            f'{cohort}/{opening}/grade/{grade}/{dimension}'):
                    groups[key].add(row, outcomes)
            groups[f'{cohort}/{opening}/all'].add(row, outcomes)
        if row['cohort'] == 'controlled':
            key = (row['count'], row['roster'], row['profile'])
            assert key not in matched[row['family']]
            matched[row['family']][key] = row
        else:
            previous = old_rows[family['anchor']]
            assert row['setup'] == previous['setup']
            old_runs = old_report['results'][str(previous['id'])]['current']
            c = collections.Counter(classify(previous, run) for run in old_runs)
            now = collections.Counter(classify(row, run) for run in runs['current'])
            stress.append({'anchor': previous['id'], 'scene': row['scene'], 'ratio': row['ratio'],
                           'roster': row['roster'], 'profile': row['profile'],
                           'old': dict(c), 'new': dict(now), 'oldRate': rate(c), 'newRate': rate(now)})

    def compare(a, b, label, opening_a, opening_b, suffix=''):
        if a['ratio'] is None or b['ratio'] is None:
            return
        # Keep the focus on transitions that touch the target neighborhood.
        if not any(.5 <= r <= 1.75 for r in (a['ratio'], b['ratio'])):
            return
        assert a['family'] == b['family']
        pair_key = f'{label}/{opening_a}{suffix}'
        pairs[pair_key].add(a, b, results[str(a['id'])][opening_a], results[str(b['id'])][opening_b])

    for variants in matched.values():
        for (count, roster, hp), row in variants.items():
            if row['extra']:
                continue
            for opening in OPENINGS:
                if hp == 'base':
                    for profile in ('all60', 'all30', 'lead60'):
                        other = variants.get((count, roster, profile))
                        if other:
                            assert row['setup']['enemyKeys'] == other['setup']['enemyKeys']
                            compare(row, other, 'HP_' + profile, opening, opening)
                if roster == 'original':
                    for new in ('balanced3', 'front3'):
                        other = variants.get((count, new, hp))
                        if other:
                            compare(row, other, 'roster_' + new, opening, opening)
                elif roster == 'balanced3':
                    other = variants.get((count, 'front3', hp))
                    if other:
                        compare(row, other, 'roster_balanced_to_front', opening, opening)
                other = variants.get((count + 1, roster, hp))
                if other:
                    assert other['setup']['enemyKeys'][:-1] == row['setup']['enemyKeys']
                    compare(row, other, 'add_enemy', opening, opening)
                    if len(set(other['setup']['enemyKeys'])) == 1:
                        compare(row, other, 'add_same_enemy', opening, opening)
            compare(row, row, 'enemy_to_normal', 'enemy', 'normal')
            compare(row, row, 'enemy_to_party', 'enemy', 'party')
    output = {'families': len(families), 'rows': len(data['rows']), 'runs': run_count,
              'familyCounts': dict(collections.Counter(f['cohort'] for f in families.values())),
              'groups': {key: group.report() for key, group in groups.items()},
              'pairs': {key: pair.report() for key, pair in pairs.items()}, 'stress': stress}
    print(json.dumps(output, ensure_ascii=False))


if __name__ == '__main__':
    main()
