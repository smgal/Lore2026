"""Weighted binomial logistic calibration with only the Python standard library."""
import argparse
import gzip
import json
import math
from pathlib import Path

OPENINGS = ('enemy', 'normal', 'party')
MODELS = {'ratio': [0], 'opening': [0, 6, 7], 'resistance': [0, 1, 2, 6, 7],
          'pressure': [0, 3, 4, 6, 7], 'all': list(range(8)),
          'withoutPeak': [0, 1, 2, 3, 5, 6, 7]}


def load(path):
    with gzip.open(path, 'rt', encoding='utf-8') as stream:
        return json.load(stream)['rows']


def samples(rows, openings):
    for row in rows:
        if row['ratio'] is None:
            continue
        for opening in openings:
            result = row['results'][opening]
            w, l = result.get('win', 0), result.get('lose', 0)
            if w + l == 0:
                continue
            actual = row['opening'] if opening == 'current' else opening
            features = row['features'] + [int(actual == 'normal'), int(actual == 'party')]
            yield features, w, l, row


def sigmoid(value):
    return 1 / (1 + math.exp(-max(-40, min(40, value))))


def solve(matrix, rhs):
    n = len(rhs)
    m = [row[:] + [v] for row, v in zip(matrix, rhs)]
    for i in range(n):
        pivot = max(range(i, n), key=lambda j: abs(m[j][i]))
        m[i], m[pivot] = m[pivot], m[i]
        d = m[i][i]
        m[i] = [x / d for x in m[i]]
        for j in range(n):
            if i != j:
                d = m[j][i]
                m[j] = [a - d*b for a,b in zip(m[j], m[i])]
    return [row[-1] for row in m]


def fit(data, indices):
    n = sum(w+l for _,w,l,_ in data)
    means = [sum(x[i]*(w+l) for x,w,l,_ in data)/n for i in indices]
    scales = [max(.001, math.sqrt(sum((x[i]-mu)**2*(w+l) for x,w,l,_ in data)/n)) for i,mu in zip(indices,means)]
    standardized = [([1]+[(x[i]-mu)/s for i,mu,s in zip(indices,means,scales)],w,l) for x,w,l,_ in data]
    p = len(indices)+1
    coef = [0.0]*p
    ridge = .001*n
    for _ in range(30):
        hessian = [[0.0]*p for _ in range(p)]
        grad = [0.0]*p
        for x,w,l in standardized:
            prob = sigmoid(sum(a*b for a,b in zip(x,coef)))
            error = w-(w+l)*prob
            weight = (w+l)*prob*(1-prob)
            for i in range(p):
                grad[i] += x[i]*error
                for j in range(i+1):
                    hessian[i][j] += x[i]*x[j]*weight
        for i in range(p):
            for j in range(i):
                hessian[j][i] = hessian[i][j]
            if i:
                grad[i] -= ridge*coef[i]
                hessian[i][i] += ridge
        step = solve(hessian,grad)
        coef = [a+b for a,b in zip(coef,step)]
        if max(map(abs,step)) < 1e-7:
            break
    full = [0.0]*8
    for i,c,s in zip(indices,coef[1:],scales):
        full[i] = c/s
    intercept = coef[0]-sum(full[i]*mu for i,mu in zip(indices,means))
    return [intercept]+full


def predict(coef, x):
    return sigmoid(coef[0]+sum(a*b for a,b in zip(coef[1:],x)))


def assess(data, predictor, thresholds=(.25,.75,.95)):
    totals = [0]*4
    wins = [0]*4
    predicted = [0.0]*4
    logloss = brier = 0.0
    near = [0,0.0,0.0]
    high_misses = 0
    for x,w,l,row in data:
        prob = predictor(x,row)
        prob = max(1e-9,min(1-1e-9,prob))
        grade = sum(prob >= t for t in thresholds)
        totals[grade] += w+l
        wins[grade] += w
        predicted[grade] += prob*(w+l)
        loss = -w*math.log(prob)-l*math.log1p(-prob)
        sq = w*(1-prob)**2+l*prob**2
        logloss += loss
        brier += sq
        if .5 <= row['ratio'] < 2.0:
            near[0] += w+l
            near[1] += loss
            near[2] += sq
        if grade == 3 and w/(w+l) < .95:
            high_misses += 1
    n = sum(totals)
    return {'n':n, 'loss':logloss/n,'brier':brier/n,'nearLoss':near[1]/near[0] if near[0] else None,
            'nearBrier':near[2]/near[0] if near[0] else None, 'highMissRows':high_misses,
            'grades':[{'n':k,'win':w,'rate':w/k if k else None,'predicted':p/k if k else None} for k,w,p in zip(totals,wins,predicted)]}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('train',type=Path)
    parser.add_argument('holdout',type=Path)
    args=parser.parse_args()
    train=load(args.train)
    holdout=load(args.holdout)
    learning=list(samples([r for r in train if r['cohort']=='controlled' and not r['extra']],OPENINGS))
    validation=list(samples([r for r in holdout if not r['extra']],['current']))
    forced=list(samples([r for r in holdout if not r['extra']],OPENINGS))
    stress=list(samples([r for r in train if r['cohort']=='stress'],['current']))
    output={}
    for name,indices in MODELS.items():
        coef=fit(learning,indices)
        predictor=lambda x,r:predict(coef,x)
        output[name]={'coef':coef,'train':assess(learning,predictor),'holdout':assess(validation,predictor),
                      'forced':assess(forced,predictor),'stress':assess(stress,predictor)}
    selected=[round(c,6) for c in output['withoutPeak']['coef']]
    def selected_predictor(x,row):
        return 0.0 if row['ratio']==0 else predict(selected,x)
    thresholds=(.25,.75,.99)
    output['selected']={'coef':selected,'thresholds':thresholds,
                        'train':assess(learning,selected_predictor,thresholds),
                        'holdout':assess(validation,selected_predictor,thresholds),
                        'forced':assess(forced,selected_predictor,thresholds),
                        'stress':assess(stress,selected_predictor,thresholds)}
    # Represent fixed v8 ratio grades by a probability inside each grade.
    # Only grade membership and observed outcomes are compared to this baseline.
    def v8(x,row):
        ratio=row['ratio']
        return .125 if ratio<.75 else .5 if ratio<1.1 else .85 if ratio<1.75 else .975
    output['v8']={'holdout':assess(validation,v8),'stress':assess(stress,v8)}
    print(json.dumps(output))

if __name__=='__main__':
    main()
