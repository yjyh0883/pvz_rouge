"""Summarize validated campaign bot JSON and compare identical build/seed pairs."""
import argparse
from collections import Counter, defaultdict
import json
from math import sqrt
from pathlib import Path
from statistics import median

NAMES = dict(zip(("barrage", "control", "ash", "fortress", "solar", "swarm", "gold"),
                 ("弹幕", "控制", "灰烬", "堡垒", "日耀", "菌群", "黄金")))
BOSS_TARGETS = {
    12: (18.0, 30.0),
    24: (22.0, 35.0),
    36: (28.0, 45.0),
}
BOSS_FLOORS = (4, 8, 12, 16, 20, 24, 36)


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
    den = 1 + z * z / n
    mid = (p + z * z / (2 * n)) / den
    err = z * sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / den
    return f"{max(0, mid - err):.0%}–{min(1, mid + err):.0%}"


def last_floor(r):
    return r["battles"][-1]["floor"]


def cleared_floor(r, fl):
    return any(f["floor"] == fl and f["won"] for f in r["battles"])


def summarize_builds(runs):
    by_build = defaultdict(list)
    for (b, _), r in sorted(runs.items()):
        by_build[b].append(r)
    print("### 1. 七流派总体通关与节奏表\n")
    print("| 流派 | 通关 | 95% 区间 | A1(F12) | A2(F24) | A3(F36) | 止步层中位 | 首次丢车中位 | 单局时长中位(分) |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|")
    for b, title in NAMES.items():
        if b not in by_build:
            continue
        rr = by_build[b]
        n = len(rr)
        wins = sum(r["status"] == "win" for r in rr)
        a1 = sum(cleared_floor(r, 12) for r in rr)
        a2 = sum(cleared_floor(r, 24) for r in rr)
        a3 = sum(cleared_floor(r, 36) for r in rr)
        floors = [last_floor(r) for r in rr]
        mower_floors = [r["first_mower_floor"] for r in rr if r.get("first_mower_floor", -1) > 0]
        mower_txt = f"F{median(mower_floors):g}" if mower_floors else "未丢"
        durs = [r.get("total_game_sec", sum(f["seconds"] for f in r["battles"])) / 60.0 for r in rr]
        print(f"| {title} | {wins}/{n} | {interval(wins, n)} | {a1}/{n} | {a2}/{n} | {a3}/{n} | {median(floors):g} | {mower_txt} | {median(durs):.1f} |")


def summarize_bosses(runs):
    print("\n### 2. 关键首领击杀时间表\n")
    print("| 节点 | 遭遇样本 | 击杀率 | 击杀时长中位(s) | 目标区间 | 偏差判断 |")
    print("|---|---:|---:|---:|---:|---|")
    for fl in BOSS_FLOORS:
        seen = [f for r in runs.values() for f in r["battles"] if f["floor"] == fl and f["kind"] == 4]
        if not seen:
            print(f"| F{fl} | 0 | - | - | - | 未到达 |")
            continue
        won_n = sum(f["won"] for f in seen)
        kills = [f["boss_kill_sec"] for f in seen if f["won"] and f.get("boss_kill_sec", -1.0) >= 0.0]
        med_k = median(kills) if kills else None
        tgt = BOSS_TARGETS.get(fl)
        tgt_txt = f"{tgt[0]:g}–{tgt[1]:g}s" if tgt else "无硬目标"
        if med_k is None:
            judge = "无击杀样本"
        elif tgt is None:
            judge = "观察项"
        elif med_k < tgt[0]:
            judge = f"偏快 (-{tgt[0] - med_k:.1f}s)"
        elif med_k > tgt[1]:
            judge = f"偏慢 (+{med_k - tgt[1]:.1f}s)"
        else:
            judge = "命中区间"
        k_txt = f"{med_k:.1f}" if med_k is not None else "-"
        print(f"| F{fl} | {len(seen)} | {won_n}/{len(seen)} ({won_n / len(seen):.0%}) | {k_txt} | {tgt_txt} | {judge} |")


def summarize_economy(runs):
    by_build = defaultdict(list)
    for (b, _), r in sorted(runs.items()):
        by_build[b].append(r)
    print("\n### 3. 构筑成型与经济利用率表\n")
    print("| 流派 | 核心饰品获得率 | 平均饰品数 | 最高等阶中位 | 金币消费率 | 余金中位 | 阳光利用率 |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    for b, title in NAMES.items():
        if b not in by_build:
            continue
        rr = by_build[b]
        core_hits = sum(r.get("core_items_hit", 0) for r in rr)
        core_tot = sum(r.get("core_items_total", 3) for r in rr)
        avg_items = sum(len(r.get("owned_items", [])) for r in rr) / len(rr)
        tiers = [r.get("max_tier", 1) for r in rr]
        g_rates = [r["gold_spent"] / max(1, r["gold_earned"]) for r in rr if "gold_earned" in r]
        g_left = [r.get("gold_left", 0) for r in rr]
        s_col = sum(sum(f.get("sun_collected", 0) for f in r["battles"]) for r in rr)
        s_sp = sum(sum(f.get("sun_spent", 0) for f in r["battles"]) for r in rr)
        s_rate = f"{s_sp / s_col:.0%}" if s_col > 0 else "-"
        g_txt = f"{sum(g_rates) / len(g_rates):.0%}" if g_rates else "-"
        print(f"| {title} | {core_hits}/{core_tot} ({core_hits / max(1, core_tot):.0%}) | {avg_items:.2f} | {median(tiers):g} | {g_txt} | {median(g_left):g}G | {s_rate} |")


def summarize_paired(current, others):
    print("\n### 4. 同种子配对对照表\n")
    print("| 对比方案 | 配对数 | 方案通关 | 现版通关 | 方案止步中位 | 现版止步中位 | 更远/持平/回退 | 核心饰品率(方案→现版) |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|")
    for name, other in others:
        keys = sorted(current.keys() & other.keys())
        if not keys:
            raise ValueError(f"{name}: no matched seed/build")
        aa = [other[k] for k in keys]
        bb = [current[k] for k in keys]
        ds = [last_floor(b) - last_floor(a) for a, b in zip(aa, bb)]
        wa = sum(a["status"] == "win" for a in aa)
        wb = sum(b["status"] == "win" for b in bb)
        ca = sum(a.get("core_items_hit", 0) for a in aa) / max(1, sum(a.get("core_items_total", 3) for a in aa))
        cb = sum(b.get("core_items_hit", 0) for b in bb) / max(1, sum(b.get("core_items_total", 3) for b in bb))
        print(f"| {name} | {len(keys)} | {wa}/{len(keys)} | {wb}/{len(keys)} | {median(map(last_floor, aa)):g} | {median(map(last_floor, bb)):g} | {sum(d > 0 for d in ds)} / {ds.count(0)} / {sum(d < 0 for d in ds)} | {ca:.0%} → {cb:.0%} |")


def summarize_validity(runs):
    total_runs = len(runs)
    total_battles = 0
    zero_battles = []
    f1_loss = 0
    non_swarm_n = 0
    non_swarm_f1 = 0
    for r in runs.values():
        b_name = r["build"]
        if b_name != "swarm":
            non_swarm_n += 1
        prev_pl = 0
        for f in r["battles"]:
            total_battles += 1
            fl = f["floor"]
            dp = f.get("plants_delta", f.get("plants", 0) - prev_pl)
            if not f["won"] and fl == 1:
                f1_loss += 1
                if b_name != "swarm":
                    non_swarm_f1 += 1
            if not f["won"] and fl > 1 and f.get("sun_spent", -1) == 0 and dp == 0:
                zero_battles.append((fl, f.get("terrain", "?"), b_name, r["seed"]))
            prev_pl = f.get("plants", prev_pl)
    wins = [r for r in runs.values() if r["status"] == "win"]
    all_left = [r.get("gold_left", 0) for r in runs.values()]
    win_left = [r.get("gold_left", 0) for r in wins]
    win_rate_g = [r["gold_spent"] / max(1, r["gold_earned"]) for r in wins if "gold_earned" in r]
    print("### 0. 模拟有效性、异常审计与经济口径汇总\n")
    print(f"- **对局数 / 总战斗场次**：{total_runs} 局 / {total_battles} 场")
    print(f"- **零种植异常失败**：**{len(zero_battles)}/{total_runs} ({len(zero_battles) / max(1, total_runs):.1%})** | 正常战斗有效种植率：{(total_battles - len(zero_battles)) / max(1, total_battles):.1%}")
    if zero_battles:
        print(f"  - 按层分布：{dict(sorted(Counter(z[0] for z in zero_battles).items()))}")
        print(f"  - 按地形分布：{dict(Counter(z[1] for z in zero_battles))}")
    print(f"- **F1 淘汰率**：总体 {f1_loss}/{total_runs} ({f1_loss / max(1, total_runs):.0%}) | 非菌群 {non_swarm_f1}/{max(1, non_swarm_n)} ({non_swarm_f1 / max(1, non_swarm_n):.0%})")
    print(f"- **余金口径区分**：全部局余金中位 `{median(all_left):g}G` | 通关局 ({len(wins)} 局) 余金中位 `{f'{median(win_left):g}G' if win_left else '-'}` | 通关局金币消费率 `{f'{sum(win_rate_g) / len(win_rate_g):.0%}' if win_rate_g else '-'}`\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("current", type=Path)
    parser.add_argument("--compare", nargs=2, action="append", metavar=("LABEL", "JSON"), default=[])
    args = parser.parse_args()
    current = load(args.current)
    summarize_validity(current)
    summarize_builds(current)
    summarize_bosses(current)
    summarize_economy(current)
    if args.compare:
        summarize_paired(current, [(name, load(Path(path))) for name, path in args.compare])


if __name__ == "__main__":
    main()
