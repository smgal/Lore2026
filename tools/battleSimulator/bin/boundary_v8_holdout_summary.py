"""Check the new v8 holdout inputs and report fixed grade candidates."""
import argparse
import collections
import json
from pathlib import Path
from boundary_v8_summary import ROOT, OPENINGS, FINE, GRADE, Group, band, read, classify

CANDIDATE = [0, .75, 1.1, 1.75]
FRONT_CANDIDATE = [0, .75, 1.2, 1.75]


def setup_key(row):
    return row['scene'], json.dumps(row['setup'], sort_keys=True, ensure_ascii=False)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', type=Path, default=ROOT / 'sheets/boundary-holdout-v8.json.gz')
    parser.add_argument('--results', type=Path, default=ROOT / 'sheets/boundary-holdout-results-v8.json.gz')
    args = parser.parse_args()
    data, digest = read(args.input)
    report, _ = read(args.results)
    old, old_hash = read(ROOT / 'sheets/boundary-v7.json.gz')
    matched, matched_hash = read(ROOT / 'sheets/boundary-v8.json.gz')
    assert data['previous'] == old_hash and data['controlled'] == matched_hash
    assert report['sheet'] == digest
    assert set(report['results']) == {str(r['id']) for r in data['rows']}
    previous = old['rows'] + matched['rows']
    previous_last_seed = max(r['seed'] + r.get('samples', old['samples']) - 1 for r in previous)
    seen = {setup_key(row) for row in previous}
    previous_enemies = {(row['scene'], tuple(row['setup']['enemyKeys'])) for row in previous}
    groups = collections.defaultdict(Group)
    misses = []
    seeds = set()
    retreat_seeds = set()
    runs = 0
    novel = 0
    for row in data['rows']:
        key = setup_key(row)
        assert key not in seen
        seen.add(key)
        enemy_key = row['scene'], tuple(row['setup']['enemyKeys'])
        assert row['newEnemies'] == (enemy_key not in previous_enemies)
        novel += row['newEnemies']
        for i in range(row['samples']):
            assert row['seed'] + i not in seeds
            assert row['retreatSeed'] + i not in retreat_seeds
            seeds.add(row['seed'] + i)
            retreat_seeds.add(row['retreatSeed'] + i)
        assert row['seed'] > previous_last_seed
        results = report['results'][str(row['id'])]
        assert set(results) == set(OPENINGS)
        assert all(a['status'] == 'retreated' or a == b for a, b in zip(results['current'], results[row['opening']]))
        cohort = 'extra' if row['extra'] else 'primary'
        # Family counts refer to distinct ordered enemy groups, shared across HP and roster.
        group_row = {**row, 'family': enemy_key}
        for opening, outcomes in results.items():
            assert len(outcomes) == row['samples']
            runs += len(outcomes)
            for dimension in ('all', row['roster'], row['profile'], f"enemies{row['count']}",
                              'newEnemies' if row['newEnemies'] else 'knownEnemies'):
                for name, edges in (('fine', FINE), ('v7', GRADE), ('candidate', CANDIDATE),
                                    ('frontCandidate', FRONT_CANDIDATE if row['roster'] == 'front3' else CANDIDATE)):
                    groups[f'{cohort}/{opening}/{name}/{band(row["ratio"], edges)}/{dimension}'].add(group_row, outcomes)
            groups[f'{cohort}/{opening}/all'].add(group_row, outcomes)
        if row['ratio'] is not None and row['ratio'] >= 1.75:
            outcome = collections.Counter(classify(row, r) for r in results['current'])
            n = outcome['win'] + outcome['lose']
            if n and outcome['win'] / n < .95:
                misses.append({'id': row['id'], 'scene': row['scene'], 'ratio': row['ratio'],
                               'profile': row['profile'], 'roster': row['roster'],
                               'enemyKeys': row['setup']['enemyKeys'], 'opening': row['opening'],
                               'win': outcome['win'], 'lose': outcome['lose']})
    assert seeds.isdisjoint(retreat_seeds)
    print(json.dumps({'rows': len(data['rows']), 'novelEnemyRows': novel, 'runs': runs,
                      'groups': {k: v.report() for k, v in groups.items()}, 'overwhelmingMisses': misses}, ensure_ascii=False))


if __name__ == '__main__':
    main()
