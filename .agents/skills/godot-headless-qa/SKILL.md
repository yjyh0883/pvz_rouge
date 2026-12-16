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

## Quick Full Check

```powershell
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
```

Optional flags:

- `-SkipImport`: Fast re-check for pure `.gd` edits when no new assets, `.tres`, `.tscn`, or `.uid` files were added.
- `-SkipTests`: Run static constraints, import, data validation, and scene smoke only (skip full `test_runner.tscn`).
- `-SkipSmoke`: Skip `game.tscn` parse and `main_menu.tscn` 3s smoke check.
- `-GodotBin "<path>"`: Override Godot console executable path (defaults to `$env:GODOT_BIN` -> `D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe` -> `godot_console` on `PATH`).

## 5 Validation Stages & Pass Criteria

1. `[1/5]` **Static constraints**:
   - Every `scripts/**/*.gd` file MUST be `<= 300` lines (`Split("`n").Count`); files in `285..300` emit `[WARN]`.
   - `scripts/core/event_bus.gd` MUST declare `1..15` `signal ` lines.
   - If `tmp/` exists, `tmp/.gdignore` MUST exist.
2. `[2/5]` **Headless import** (`--headless --import`):
   - Refreshes `.uid` / import cache with exit code `0` and zero `ERROR:` / `SCRIPT ERROR:`.
3. `[3/5]` **Data integrity** (`--script res://tools/validate_data.gd`):
   - Exit code `0`, stdout contains `[validate_data] PASS`, zero stderr errors.
4. `[4/5]` **Headless parse & smoke**:
   - `res://scenes/game.tscn --quit` and `res://scenes/main_menu.tscn --quit-after 180` exit `0` with zero stderr errors.
5. `[5/5]` **Full test suite** (`res://tools/tests/test_runner.tscn --fixed-fps 60`):
   - Exit code `0`, stdout has zero `[FAIL]` lines, zero `SCRIPT ERROR:`, zero `ObjectDB instances leaked` / `RID allocations` leaks.

## Resources

- Acceptance runner: [scripts/qa_check.ps1](./scripts/qa_check.ps1)
- Recurring failure fixes: [references/troubleshooting.md](./references/troubleshooting.md)
