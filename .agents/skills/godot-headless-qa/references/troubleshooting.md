# Godot 4.7 Headless QA Troubleshooting (`pvz_rouge`)

Fast lookup for recurring failures seen in `qa_check.ps1` and headless test runs.

| Symptom | Root Cause | Fix |
|---|---|---|
| `Identifier not found: DataRegistry` (or `RunData`/`EventBus`) during `validate_data.gd` | `--script` runs a standalone `SceneTree` before Autoload singletons exist. If `PlantData`/`ZombieData`/`StatPipeline` statically references a class (e.g. `FeedbackFX` -> `GameManager`) that references an Autoload, compilation breaks. | Remove static class dependencies on `GameManager` / Autoloads from utility helpers loaded by resources. Use `node.is_in_group("game_manager")` or dynamic `get_tree().get_first_node_in_group(...)`. |
| `Cannot infer the type of "..." variable` | Using `:=` on an expression whose static base type is too broad (e.g. calling `to_local()` on `CanvasItem` instead of `Node2D`, or `Dictionary.get()` returning `Variant`). | Annotate the parameter as `Node2D` (or specific subclass) and write explicit `var x: Type = ...`. |
| `Nonexistent function '...' in base 'previously freed'` | Accessing a node or child controller after `die()` / `queue_free()` and an `await` frame. | Check `is_instance_valid(node)` first, or read synchronous state (e.g. `defeated` flag) before `await`. |
| `ObjectDB instances leaked at exit` / `RID allocations of type ...` | Reference cycles among `RefCounted` objects (e.g. state machine <-> state holding parent ref) or dynamically spawned test nodes never freed. | Implement `dispose()` to clear references in `_exit_tree()` (see `BossStateMachine.dispose()`), and `queue_free()` temporary nodes created inside test helpers. |
| Flaky test checking `_process()` side effects after `await get_tree().process_frame` | In Godot 4, `SceneTree.process_frame` fires **before** `Node._process()` executes for that frame. | Await **two** `process_frame`s after mutating state driven by `_process()`, or call `process` logic deterministically. |
| `Scripts exceeding 300 lines` | `scripts/**/*.gd` hard limit enforced by both `qa_check.ps1` and `test_runner.gd` `_suite_data()`. | Extract pure math, visual/shader setup, or trait handlers into a new `RefCounted` helper class in the same subsystem folder. |
| PowerShell 5.1 command syntax errors (`&&` not supported, native stderr errors) | Windows PowerShell 5.1 lacks `&&`/`||`, and invoking native executables directly can mis-handle stderr/exit codes. | Use `;` and check `$LASTEXITCODE`, or run via `.agents/skills/godot-headless-qa/scripts/qa_check.ps1` which uses `Start-Process` + stream redirection. |
