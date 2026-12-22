"""Run Godot campaign samples in separate projects. Requires a headless import first."""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_GODOT = r"D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe"
BUILDS = ["barrage", "control", "ash", "fortress", "solar", "swarm", "gold"]
# Override only the copied resources, never the user's campaign or live registry.
VARIANTS = {
    "baseline": (2.9, 36, 100), "kernel": (2.65, 36, 100),
    "jar": (2.9, 30, 100), "both": (2.65, 30, 100),
    "cheap": (2.9, 36, 75), "cheap_jar": (2.9, 30, 75),
}


def link_asset(source, target):
    # Same-volume hard links avoid duplicating the art and import cache.
    if not os.path.exists(target):
        os.link(source, target)
    elif not os.path.samefile(source, target):
        raise RuntimeError(f"Stale simulation cache at {target}. Use a fresh workspace.")


OPENING_VARIANTS = {
    "opening_baseline": (325, 125),
    "opening_access": (300, 100),
}


def prepare(index, variant, workspace_offset=10):
    if not (ROOT / "tmp/.gdignore").is_file():
        raise RuntimeError("Missing tmp/.gdignore")
    project = ROOT / "tmp" / f"campaign_bot_{workspace_offset + index}"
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
    settings = settings.replace('config/name="PVZ_Roguelike"', f'config/name="PVZ_Campaign_Bot_{workspace_offset + index}"')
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
            seed, floor, kind, won, lives, seconds, mowers, plants, kills, gold, _ = json.loads(line[6:])
            battles.setdefault(seed, []).append(dict(floor=floor, kind=kind, won=won, lives=lives,
                seconds=seconds, mowers=mowers, plants=plants, kills=kills, gold=gold))
        elif line.startswith("RESULT "):
            build, seed, status, floor, lives, kills, buys, plants = json.loads(line[7:])
            runs.append(dict(build=build, seed=seed, status=status, floor=floor, lives=lives,
                             kills=kills, purchases=buys, plants=plants, battles=battles.pop(seed, [])))
    return runs


def run(index, args):
    project = prepare(index, args.variant, args.workspace_offset)
    log = ROOT / "tmp" / f"bot_{args.label}_{index}.log"
    command = [os.getenv("GODOT_BIN") or DEFAULT_GODOT, "--headless", "--path", str(project),
               "--fixed-fps", "12", "--max-fps", "0", "res://tools/campaign_bot.tscn", "--",
               str(index), str(args.seed), str(args.count)]
    # Each build/variant starts without unlocks or saves from an earlier sample batch.
    with tempfile.TemporaryDirectory(prefix="pvz-campaign-profile-") as profile:
        env = dict(os.environ, APPDATA=profile, XDG_DATA_HOME=profile)
        with log.open("w", encoding="utf8") as output:
            subprocess.run(command, cwd=project, env=env, stdout=output,
                           stderr=subprocess.STDOUT, check=True,
                           timeout=max(1800, args.count * 1200))
    traces = read_runs(log)
    if ("SCRIPT ERROR:" in log.read_text(encoding="utf8") or len(traces) != args.count
            or any(t["status"] not in ("win", "loss") for t in traces)):
        raise RuntimeError(f"Incomplete simulation. Check {log}")
    wins = sum(t["status"] == "win" for t in traces)
    print(f"{BUILDS[index]} {wins}/{len(traces)} floors {[t['floor'] for t in traces]}", flush=True)
    if [r["seed"] for r in traces] != list(range(args.seed, args.seed + args.count)):
        raise RuntimeError("Unexpected seed sequence")
    for trace in traces:
        battles = trace["battles"]
        if not battles or trace["build"] != BUILDS[index]:
            raise RuntimeError("Missing battles or incorrect build")
        end = battles[-1]
        if trace["status"] == "win":
            if not (end["won"] and end["kind"] == 4 and end["floor"] == 36):
                raise RuntimeError("Incomplete final boss")
        elif end["won"] or trace["lives"] != 0:
            raise RuntimeError("Unexpected loss")
    return traces


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label", help="Output prefix under tmp/")
    parser.add_argument("seed", type=int)
    parser.add_argument("count", type=int)
    parser.add_argument("builds", nargs="+", type=int, choices=range(7))
    parser.add_argument("--variant", choices=["current", *VARIANTS, *OPENING_VARIANTS], default="current")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--workspace-offset", type=int, default=10, help="Separate shadow workspace range for concurrent batches")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", args.label) or args.jobs < 1 or args.workspace_offset < 10:
        parser.error("Invalid label or job count")
    if args.count < 1 or args.seed < 1 or len(set(args.builds)) != len(args.builds):
        parser.error("Use positive seed/count and distinct build IDs")
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        results = list(pool.map(lambda i: run(i, args), args.builds))
    (ROOT / "tmp" / f"bot_{args.label}.json").write_text(
        json.dumps(dict(config=vars(args), runs=sum(results, [])), indent=2), encoding="utf8")


if __name__ == "__main__":
    main()
