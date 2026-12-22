"""Summarize validated campaign bot JSON and compare only identical build/seed pairs."""
import argparse
from collections import defaultdict
import json
from math import sqrt
from pathlib import Path
from statistics import median

NAMES = dict(zip(("barrage", "control", "ash", "fortress", "solar", "swarm", "gold"),
                 ("弹幕", "控制", "灰烬", "堡垒", "日耀", "菌群", "黄金")))


def load(path):
    data = json.loads(path.read_text(encoding="utf8"))
    runs = data["runs"]
    indexed = {(r["build"], r["seed"]): r for r in runs}
    cfg = data["config"]
    builds = list(NAMES)
    expected = {(builds[b], s) for b in cfg["builds"]
                for s in range(cfg["seed"], cfg["seed"] + cfg["count"])}
    if len(runs) != len(indexed) or set(indexed) != expected:
        raise ValueError(f"{path}: duplicate or missing builds/seeds")
    for r in runs:
        if not r["battles"]:
            raise ValueError(f"{path}: missing battle trace for {r['build']}:{r['seed']}")
        end = r["battles"][-1]
        if r["status"] == "win":
            valid = end["won"] and end["kind"] == 4 and end["floor"] == 36
        elif r["status"] == "loss":
            valid = not end["won"] and r["lives"] == 0
        else:
            valid = False
        if not valid:
            raise ValueError(f"{path}: invalid terminal result for {r['build']}:{r['seed']}")
    return indexed


def interval(wins, n):
    z = 1.96
    p = wins / n
    den = 1 + z*z/n
    mid = (p + z*z/(2*n))/den
    err = z * sqrt(p*(1-p)/n + z*z/(4*n*n))/den
    return f"{max(0, mid-err):.0%}–{min(1, mid+err):.0%}"


def last(r):
    return r["battles"][-1]["floor"]


def summarize(runs):
    by_build = defaultdict(list)
    for (b, _), r in sorted(runs.items()):
        by_build[b].append(r)
    print("| 流派 | 通关 | 95% 区间 | 止步层中位 | 各种子止步层 | F12 首幕 Boss 通过 |")
    print("|---|---:|---:|---:|---|---:|")
    for b, title in NAMES.items():
        if b not in by_build:
            continue
        rr = by_build[b]
        wins = sum(r["status"] == "win" for r in rr)
        boss = sum(any(f["floor"] == 12 and f["kind"] == 4 and f["won"] for f in r["battles"]) for r in rr)
        floors = [last(r) for r in rr]
        print(f"| {title} | {wins}/{len(rr)} | {interval(wins,len(rr))} | {median(floors):g} | {', '.join(map(str,floors))} | {boss}/{len(rr)} |")


def paired(current, others):
    print("\n| 方案 | 配对数 | 基线止步层中位 | 现版止步层中位 | 推进更远 / 持平 / 回退 | 黄油罐购买（方案→现版） |")
    print("|---|---:|---:|---:|---:|---:|")
    for name, other in others:
        keys = sorted(current.keys() & other.keys())
        if not keys:
            raise ValueError(f"{name}: no matched seed/build")
        aa = [other[k] for k in keys]
        bb = [current[k] for k in keys]
        ds = [last(b)-last(a) for a,b in zip(aa,bb)]
        ar, br = [sum("butter_jar" in r["purchases"] for r in rs) for rs in (aa,bb)]
        print(f"| {name} | {len(keys)} | {median(map(last,aa)):g} | {median(map(last,bb)):g} | {sum(d>0 for d in ds)} / {ds.count(0)} / {sum(d<0 for d in ds)} | {ar}/{len(keys)} → {br}/{len(keys)} |")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("current", type=Path)
    parser.add_argument("--compare", nargs=2, action="append", metavar=("LABEL", "JSON"), default=[])
    args = parser.parse_args()
    current = load(args.current)
    summarize(current)
    if args.compare:
        paired(current, [(name, load(Path(path))) for name,path in args.compare])


if __name__ == "__main__":
    main()
