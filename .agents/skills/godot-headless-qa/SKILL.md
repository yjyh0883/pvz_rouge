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
# Daily fast QA (skips slow campaign/stress/soak & auto-skips import if no asset changes)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode fast

# Targeted suite/tag filter (e.g. ui, map, combat, shop, balance, roguelike, data)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Suite ui,map

# Full milestone QA (all suites including 4-theme campaign, stress, and 30s soak)
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode full
```

Optional flags:

- `-Mode fast|full`: `fast` skips `slow`-tagged suites (`campaign`, `stress`, `soak`); `full` (default) runs everything.
- `-Suite "<csv>"`: Run only matching suite names/tags (e.g. `ui,map`, `combat`) and skip Steps 2-4 unless `-ForceImport` is passed.
- `-ForceImport`: Force headless `--import` even when no asset/import file changes are detected in `git status`.
- `-SkipImport`: Always skip headless `--import`.
- `-SkipTests`: Run static constraints, import, data validation, and scene smoke only (skip `test_runner.tscn`).
- `-SkipSmoke`: Skip `game.tscn` parse and `main_menu.tscn` 30-frame smoke check.
- `-TimeoutSec <sec>`: Override per-step watchdog timeout (default: import 90s, validate 60s, smoke 45s, parse pre-check 30s, suite 90s/fast 120s/full 240s).
- `-GodotBin "<path>"`: Override Godot console executable path (defaults to `$env:GODOT_BIN` -> `D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe` -> `D:\dev\godot\Godot_v4.7-stable_win64_console.exe` -> `godot_console` on `PATH`).

## 5 Validation Stages & Pass Criteria

1. `[1/5]` **Static constraints**:
   - Every `scripts/**/*.gd` file MUST be `<= 300` lines (`Split("`n").Count`); files in `285..300` emit `[WARN]`.
   - `scripts/core/event_bus.gd` MUST declare `1..15` `signal ` lines.
   - If `tmp/` exists, `tmp/.gdignore` MUST exist.
2. `[2/5]` **Headless import** (`--headless --import`):
   - Automatically skipped when `.godot/imported` exists and `git status` has no asset/shader/import changes (or in `-Suite` mode); refreshes `.uid` / import cache with exit code `0` and zero `ERROR:` / `SCRIPT ERROR:` when triggered.
3. `[3/5]` **Data integrity** (`--script res://tools/validate_data.gd`):
   - Exit code `0`, stdout contains `[validate_data] PASS`, zero stderr errors.
4. `[4/5]` **Headless parse & smoke**:
   - `res://scenes/game.tscn --quit` and `res://scenes/main_menu.tscn --quit-after 30` exit `0` with zero stderr errors.
5. `[5/5]` **Test suite with `--parse-only` pre-check & watchdog** (`res://tools/tests/test_runner.tscn --fixed-fps 60`):
   - Runs a 30s `--parse-only` pre-check first to fail fast on GDScript compile errors without hanging; then executes selected suites with `[TIMING]` Top 5 breakdown, requiring exit code `0`, zero `[FAIL]` lines, zero `SCRIPT ERROR:`, and zero `ObjectDB instances leaked` / `RID allocations` leaks.

## Resources

- Acceptance runner: [scripts/qa_check.ps1](./scripts/qa_check.ps1)
- Recurring failure fixes: [references/troubleshooting.md](./references/troubleshooting.md)
