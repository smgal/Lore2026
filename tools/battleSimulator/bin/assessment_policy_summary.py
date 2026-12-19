"""Compare the same field encounters under the legacy and v9 policy variants."""
import argparse
import collections
import gzip
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    with gzip.open(path,'rb') as stream:
        raw=stream.read()
    return json.loads(raw),hashlib.sha256(raw).hexdigest()


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--input',type=Path,default=ROOT/'sheets/assessment-v9.json.gz')
    parser.add_argument('--results',type=Path,default=ROOT/'sheets/assessment-results-v9.json.gz')
    args=parser.parse_args()
    data,digest=read(args.input)
    report,_=read(args.results)
    assert report['sheet']==digest
    results=report['results']
    counts=collections.defaultdict(collections.Counter)
    for row in data['rows']:
        measured=results[str(row['id'])]
        grade=measured['grade']
        regular=[m for m in row['setup']['party'] if m['slot']!=5]
        healthy={t:all(m['dead']==0 and m['unconscious']==0 and m['hp']*100>m['maxHp']*t
                       for m in regular) for t in (0,25,50,75)}
        assert healthy[50]==measured['healthy']
        new_priority=grade=='overwhelming'
        groups=[('extra' if row['extra'] else 'primary',row['profile'])]
        for variant,priority in [('legacy',measured['oldPriority']),('full',new_priority),('guarded',new_priority and measured['oldPriority'])]:
            opening='party' if priority else measured['ordinary']
            runs=measured['runs'][opening]
            assert len(runs)==data['samples']==len(measured['rolls'])
            for run,roll in zip(runs,measured['rolls']):
                status=run['status']
                if priority and measured['retreatable'] and roll<measured['retreatPercent']:
                    status='retreated'
                elif measured['immune'] or run.get('summoned'):
                    status='immune_'+status
                for cohort,profile in groups:
                    for dimension in ('all',grade):
                        c=counts[cohort,profile,variant,dimension]
                        c['total']+=1
                        c['priority']+=priority
                        c[status]+=1
                        if status=='retreated':continue
                        if status.startswith('immune_'):
                            c['initialImmune' if measured['immune'] else 'summonedImmune']+=1
                        if variant=='guarded' and grade in ('favorable','overwhelming'):
                            for t,allowed in healthy.items():
                                if allowed:
                                    key=f'autoHp{t}'
                                    c[key]+=1
                                    c[key+'_'+status]+=1
                        for mode,eligible in [('autoEven',grade in ('even','favorable','overwhelming')),('autoFavorable',grade in ('favorable','overwhelming')),
                                              ('autoLegacy',measured['oldAuto'])]:
                            if (mode=='autoLegacy' and variant!='legacy') or (mode!='autoLegacy' and variant=='legacy'):continue
                            if measured['healthy'] and eligible:
                                c[mode]+=1
                                c[mode+'_'+status]+=1
                                c[mode+'_halfHp']+=bool(run.get('halfHp'))
                                c[mode+'_down']+=bool(run.get('down'))
                                c[mode+'_death']+=bool(run.get('death'))
    assert len(results)==len(data['rows'])
    print(json.dumps({'rows':len(data['rows']),'counts':{'/'.join(k):v for k,v in counts.items()}}))

if __name__=='__main__':
    main()
