"""Run Godot campaign samples in reusable shadow workspaces. Requires a headless import first."""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import queue
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_GODOT = r"D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe"
BUILDS = ["barrage", "control", "ash", "fortress", "solar", "swarm", "gold"]
VARIANTS = {
    "baseline": (2.9, 36, 100), "kernel": (2.65, 36, 100),
    "jar": (2.9, 30, 100), "both": (2.65, 30, 100),
    "cheap": (2.9, 36, 75), "cheap_jar": (2.9, 30, 75),
}
OPENING_VARIANTS = {
    "opening_baseline": (325, 125),
    "opening_access": (300, 100),
}


def link_asset(source, target):
    if os.path.exists(target):
        if os.path.samefile(source, target):
            return
        os.unlink(target)
    os.link(source, target)


def prepare(slot_id, variant, workspace_offset=10):
    if not (ROOT / "tmp/.gdignore").is_file():
        raise RuntimeError("Missing tmp/.gdignore")
    ws_num = workspace_offset + slot_id
    project = ROOT / "tmp" / f"campaign_bot_{ws_num}"
    if project.exists():
        for folder in ("resources", "scripts", "scenes", "data", "tools"):
            p_sub = project / folder
            if p_sub.exists():
                shutil.rmtree(p_sub)
    project.mkdir(exist_ok=True)
    for folder in ("assets", ".godot/imported"):
        shutil.copytree(ROOT / folder, project / folder, copy_function=link_asset, dirs_exist_ok=True)
    for folder in ("resources", "scripts", "scenes", "data"):
        shutil.copytree(ROOT / folder, project / folder, dirs_exist_ok=True)
    for name in ("global_script_class_cache.cfg", "scene_groups_cache.cfg", "uid_cache.bin", ".gdignore"):
        shutil.copy2(ROOT / ".godot" / name, project / ".godot" / name)
    for icon in ROOT.glob("icon.*"):
        shutil.copy2(icon, project / icon.name)
    (project / "tools").mkdir(exist_ok=True)
    for name in ("campaign_bot.gd", "campaign_bot.tscn"):
        shutil.copy2(ROOT / "tools" / name, project / "tools" / name)
    settings = (ROOT / "project.godot").read_text(encoding="utf8")
    settings = settings.replace('config/name="PVZ_Roguelike"', f'config/name="PVZ_Campaign_Bot_{ws_num}"')
    (project / "project.godot").write_text(settings, encoding="utf8")
    if variant in VARIANTS:
        cooldown, price, sun = VARIANTS[variant]
        for file, field, value in [("plants/kernel_pult", "attack_cooldown", cooldown),
                                   ("plants/kernel_pult", "sun_cost", sun),
                                   ("items/butter_jar", "price", price)]:
            path = project / "resources" / (file + ".tres")
            data, count = re.subn(rf"^{field} = .+$", f"{field} = {value}",
                                  path.read_text(encoding="utf8"), flags=re.M)
            if count != 1:
                raise ValueError(file)
            path.write_text(data, encoding="utf8")
    if variant in OPENING_VARIANTS:
        threepeater, jalapeno = OPENING_VARIANTS[variant]
        for plant_id, price in (("threepeater", threepeater), ("jalapeno", jalapeno)):
            path = project / "resources" / "plants" / (plant_id + ".tres")
            data, count = re.subn(r"^sun_cost = .+$", f"sun_cost = {price}",
                                  path.read_text(encoding="utf8"), flags=re.M)
            if count != 1:
                raise ValueError(plant_id)
            path.write_text(data, encoding="utf8")
    return project


def read_runs(log):
    battles = {}
    runs = []
    for line in log.read_text(encoding="utf8").splitlines():
        if line.startswith("FLOOR "):
            obj = json.loads(line[6:])
            if isinstance(obj, dict):
                seed = obj["seed"]
                battles.setdefault(seed, []).append(obj)
            else:
                seed, floor, kind, won, lives, seconds, mowers, plants, kills, gold, _ = obj
                battles.setdefault(seed, []).append(dict(
                    floor=floor, kind=kind, won=won, lives=lives,
                    seconds=seconds, mowers=mowers, plants=plants, kills=kills, gold=gold,
                ))
        elif line.startswith("RESULT "):
            obj = json.loads(line[7:])
            if isinstance(obj, dict):
                obj["battles"] = battles.pop(obj["seed"], [])
                runs.append(obj)
            else:
                build, seed, status, floor, lives, kills, buys, plants = obj
                runs.append(dict(
                    build=build, seed=seed, status=status, floor=floor, lives=lives,
                    kills=kills, purchases=buys, plants=plants, battles=battles.pop(seed, []),
                ))
    return runs


def validate_shard(log, index, seed_start, chunk_cnt):
    text = log.read_text(encoding="utf8")
    traces = read_runs(log)
    if ("SCRIPT ERROR:" in text or len(traces) != chunk_cnt
            or any(t["status"] not in ("win", "loss") for t in traces)):
        raise RuntimeError(f"Incomplete simulation. Check {log}")
    if [r["seed"] for r in traces] != list(range(seed_start, seed_start + chunk_cnt)):
        raise RuntimeError(f"Unexpected seed sequence in {log}")
    for trace in traces:
        battles = trace["battles"]
        if not battles or trace["build"] != BUILDS[index]:
            raise RuntimeError(f"Missing battles or incorrect build in {log}")
        end = battles[-1]
        if trace["status"] == "win":
            if not (end["won"] and end["kind"] == 4 and end["floor"] == 36):
                raise RuntimeError(f"Incomplete final boss in {log}")
        elif end["won"] or trace["lives"] != 0:
            raise RuntimeError(f"Unexpected loss in {log}")
    return traces


def run_task(task, args, slot_pool, prepared_slots):
    index, seed_start, chunk_cnt = task
    log = ROOT / "tmp" / f"bot_{args.label}_b{index}_s{seed_start}.log"
    if args.resume and log.is_file():
        try:
            traces = validate_shard(log, index, seed_start, chunk_cnt)
            wins = sum(t["status"] == "win" for t in traces)
            print(f"[RESUMED] {BUILDS[index]} s{seed_start}+{chunk_cnt} [{args.shop_mode}/{args.difficulty}/{args.bot_strategy}] {wins}/{chunk_cnt} floors {[t['battles'][-1]['floor'] for t in traces]}", flush=True)
            return traces
        except Exception:
            pass
    slot_id = slot_pool.get()
    try:
        if slot_id not in prepared_slots:
            prepared_slots[slot_id] = prepare(slot_id, args.variant, args.workspace_offset)
        project = prepared_slots[slot_id]
        command = [
            os.getenv("GODOT_BIN") or DEFAULT_GODOT, "--headless", "--path", str(project),
            "--fixed-fps", "12", "--max-fps", "0", "res://tools/campaign_bot.tscn", "--",
            str(index), str(seed_start), str(chunk_cnt), args.shop_mode, args.brain,
            args.difficulty, args.bot_strategy, str(args.ascension),
        ]
        with tempfile.TemporaryDirectory(prefix="pvz-campaign-profile-", ignore_cleanup_errors=True) as profile:
            env = dict(os.environ, APPDATA=profile, XDG_DATA_HOME=profile)
            with log.open("w", encoding="utf8") as output:
                subprocess.run(command, cwd=project, env=env, stdout=output,
                               stderr=subprocess.STDOUT, check=True,
                               timeout=max(1800, chunk_cnt * 1200))
        traces = validate_shard(log, index, seed_start, chunk_cnt)
        wins = sum(t["status"] == "win" for t in traces)
        print(f"{BUILDS[index]} s{seed_start}+{chunk_cnt} [{args.shop_mode}/{args.difficulty}/{args.bot_strategy}] {wins}/{chunk_cnt} floors {[t['battles'][-1]['floor'] for t in traces]}", flush=True)
        return traces
    finally:
        slot_pool.put(slot_id)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label", help="Output prefix under tmp/")
    parser.add_argument("seed", type=int)
    parser.add_argument("count", type=int)
    parser.add_argument("builds", nargs="+", type=int, choices=range(7))
    parser.add_argument("--variant", choices=["current", *VARIANTS, *OPENING_VARIANTS], default="current")
    parser.add_argument("--shop-mode", choices=["fixed", "random"], default="fixed")
    parser.add_argument("--brain", default="neutral")
    parser.add_argument("--difficulty", choices=["casual", "normal", "hard", "nightmare"], default="normal")
    parser.add_argument("--bot-strategy", choices=["basic", "strategic"], default="strategic")
    parser.add_argument("--ascension", type=int, default=0, help="Ascension level 0..15")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--chunk-size", type=int, default=2)
    parser.add_argument("--workspace-offset", type=int, default=10, help="Separate shadow workspace range for concurrent batches")
    parser.add_argument("--resume", action="store_true", help="Reuse already-valid shard logs under tmp/")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", args.label) or args.jobs < 1 or args.chunk_size < 1 or args.workspace_offset < 10:
        parser.error("Invalid label, job count, or chunk size")
    if args.count < 1 or args.seed < 1 or len(set(args.builds)) != len(args.builds):
        parser.error("Use positive seed/count and distinct build IDs")

    # Schedule slowest builds (swarm=5, solar=4, gold=6) first so long shards start at t=0.
    order_rank = {5: 0, 4: 1, 6: 2, 1: 3, 2: 4, 0: 5, 3: 6}
    ordered_builds = sorted(args.builds, key=lambda b: order_rank.get(b, 9))
    tasks = []
    for b in ordered_builds:
        s = args.seed
        rem = args.count
        while rem > 0:
            c = min(args.chunk_size, rem)
            tasks.append((b, s, c))
            s += c
            rem -= c

    n_workers = min(args.jobs, len(tasks))
    slot_pool = queue.Queue()
    for slot_id in range(n_workers):
        slot_pool.put(slot_id)
    prepared_slots = {}
    with concurrent.futures.ThreadPoolExecutor(n_workers) as pool:
        chunk_results = list(pool.map(lambda t: run_task(t, args, slot_pool, prepared_slots), tasks))

    build_idx = {name: i for i, name in enumerate(BUILDS)}
    runs = sum(chunk_results, [])
    runs.sort(key=lambda r: (build_idx[r["build"]], r["seed"]))
    expected = {(BUILDS[b], s) for b in args.builds for s in range(args.seed, args.seed + args.count)}
    got = {(r["build"], r["seed"]) for r in runs}
    if len(runs) != len(expected) or got != expected:
        raise RuntimeError(f"Merged run count mismatch: got {len(runs)}, expected {len(expected)}")
    out_path = ROOT / "tmp" / f"bot_{args.label}.json"
    out_path.write_text(json.dumps(dict(config=vars(args), runs=runs), indent=2), encoding="utf8")
    print(f"SAVED {out_path} ({len(runs)} runs)", flush=True)


if __name__ == "__main__":
    main()
