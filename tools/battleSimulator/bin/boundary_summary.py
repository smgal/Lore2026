"""Summarize the frozen v7 concentrated sample (Python standard library)."""
import collections
import gzip
import hashlib
import json
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    with gzip.open(ROOT / "sheets" / name, "rt", encoding="utf-8") as stream:
        return json.load(stream)


def main():
    data = read("boundary-v7.json.gz")
    report = read("boundary-results-v7.json.gz")
    with gzip.open(ROOT / "sheets" / "boundary-v7.json.gz", "rb") as stream:
        assert hashlib.sha256(stream.read()).hexdigest() == report["sheet"]
    groups = collections.defaultdict(collections.Counter)
    rates = collections.defaultdict(list)
    for row in data["rows"]:
        results = report["results"][str(row["id"])]
        if row["reduced"]:
            cohort = "reducedExtra" if row["extra"] else "reduced"
        else:
            cohort = "extra" if row["extra"] else "primary"
        for opening, runs in results.items():
            assert len(runs) == data["samples"]
            if opening == "current":
                paired = results[row["opening"]]
                assert all(a["status"] == "retreated" or a == b for a, b in zip(runs, paired))
            keys = [(cohort, opening, row["band"], "all"),
                    (cohort, opening, row["band"], row["profile"]),
                    (cohort, opening, row["band"], f'enemies{len(row["setup"]["enemyKeys"])}'),
                    (cohort, opening, row["band"], f'actual_{row["opening"]}'),
                    (cohort, opening, row["band"], f'size{row["size"]}')]
            for key in keys:
                counter = groups[key]
                wins = losses = 0
                counter["rows"] += 1
                for run in runs:
                    status = run["status"]
                    if status == "retreated":
                        counter["retreated"] += 1
                    elif row["initial"] or run.get("summoned"):
                        counter["immune"] += 1
                        counter["immune_" + status] += 1
                    else:
                        counter[status] += 1
                        counter["halfHp"] += bool(run.get("halfHp"))
                        counter["death"] += bool(run.get("death"))
                        wins += status == "win"
                        losses += status == "lose"
                if wins + losses:
                    rates[key].append(wins / (wins + losses))
    assert len(report["results"]) == len(data["rows"])
    output = {}
    for key, counter in groups.items():
        values = rates[key]
        decided = counter["win"] + counter["lose"]
        output["/".join(key)] = {
            **counter,
            "rate": counter["win"] / decided if decided else None,
            "decidedRows": len(values),
            "medianRowRate": statistics.median(values) if values else None,
            "mixedRows": sum(0 < v < 1 for v in values),
            "allWinRows": sum(v == 1 for v in values),
            "allLoseRows": sum(v == 0 for v in values),
        }
    print(json.dumps(output, ensure_ascii=False))


if __name__ == "__main__":
    main()
