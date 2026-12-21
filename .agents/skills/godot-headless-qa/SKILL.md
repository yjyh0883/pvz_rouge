---
name: godot-headless-qa
description: >-
  Use when verifying GDScript, scene (.tscn), resource (.tres), shader (.gdshader),
  or asset changes in pvz_rouge, running Godot 4.7 headless import/validation/tests
  on Windows PowerShell, or diagnosing parse errors, script errors, test flakes,
  or ObjectDB leaks.
---

# Godot Headless QA

Run the 5-stage Windows PowerShell headless validation pipeline for `pvz_rouge` and diagnose common Godot 4.7 headless failures.

## Quick Commands

```powershell
# Incremental QA mapped from git diff (falls back to -Mode fast for shared/core changes)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Changed

# Daily fast QA (skips slow suites, embeds scene_smoke, runs validate_data + test_runner in parallel)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode fast

# Targeted suite/tag filter (e.g. ui, map, combat, shop, balance, roguelike, data)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Suite ui,map

# Full milestone QA (all suites including slow/full sampling + standalone smoke processes)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode full
```

Optional flags:

- `-Changed`: Auto-map modified/untracked files to the minimal `-Suite` filter (falls back to `-Mode fast` for `scripts/core/*`, `project.godot`, unknown shared files, or `>10` changed files).
- `-Mode fast|full`: `fast` skips `slow`-tagged suites (`campaign`, `stress`, `soak`), uses fast sampling tiers in `balance_v2_p2` / `sts_shop_flow`, and relies on inline `scene_smoke`; `full` (default) runs everything plus standalone smoke checks.
- `-Suite "<csv>"`: Run only matching suite names/tags (e.g. `ui,map`, `combat`) and skip Steps 2-4 unless `-ForceImport` is passed.
- `-StandaloneSmoke`: Force separate headless `game.tscn` and `main_menu.tscn` cold-start smoke processes even in `-Mode fast` (run in parallel).
- `-ForceImport`: Force headless `--import` even when no asset/uid changes are detected in `git status`.
- `-SkipImport`: Always skip headless `--import`.
- `-SkipTests`: Run static constraints, import, data validation, and standalone smoke (if enabled) only.
- `-SkipSmoke`: Skip standalone `game.tscn` / `main_menu.tscn` smoke checks.
- `-TimeoutSec <sec>`: Override per-step watchdog timeout (default: import 90s, validate 60s, smoke 45s, suite 90s/fast 120s/full 240s).
- `-GodotBin "<path>"`: Override Godot console executable path (defaults to `$env:GODOT_BIN` -> `D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe` -> `D:\dev\godot\Godot_v4.7-stable_win64_console.exe` -> `godot_console` on `PATH`).

## 5 Validation Stages & Pass Criteria

1. `[1/5]` **Static constraints**:
   - Every `scripts/**/*.gd` file MUST be `<= 300` lines (`Split("`n").Count`); files in `285..300` emit `[WARN]`.
   - `scripts/core/event_bus.gd` MUST declare `1..15` `signal ` lines.
   - If `tmp/` exists, `tmp/.gdignore` MUST exist.
2. `[2/5]` **Headless import** (`--headless --import`):
   - Automatically skipped when `.godot/imported` exists and `git status` has no new/updated media assets or missing `.gd.uid`/`.gdshader.uid` files (editing `.gdshader` content does NOT trigger import).
3. `[3/5]` **Data integrity** (`--script res://tools/validate_data.gd`, runs **in parallel** with `[5/5]`):
   - Exit code `0`, stdout contains `[validate_data] PASS`, zero stderr errors.
4. `[4/5]` **Standalone parse & smoke** (`-Mode full` or `-StandaloneSmoke`, runs in parallel):
   - `res://scenes/game.tscn --quit` and `res://scenes/main_menu.tscn --quit-after 30` exit `0` with zero stderr errors. In `-Mode fast`, equivalent coverage runs inside `test_runner.tscn`'s `scene_smoke` suite to save 2 cold starts.
5. `[5/5]` **Test suite with live error abort & watchdog** (`res://tools/tests/test_runner.tscn --fixed-fps 60`, runs **in parallel** with `[3/5]`):
   - Streams stderr probes every 150ms to abort early on `Parse Error:` / `Compile Error:` / `Failed to load script`; prints `[TIMING]` Top 10 breakdown (`[SLOW]` flags suites `> 4.0s` in `--fast`), requiring exit code `0`, zero `[FAIL]` lines, zero `SCRIPT ERROR:`, and zero `ObjectDB instances leaked` / `RID allocations` leaks.

## Resources

- Acceptance runner: [scripts/qa_check.ps1](./scripts/qa_check.ps1)
- Recurring failure fixes: [references/troubleshooting.md](./references/troubleshooting.md)
