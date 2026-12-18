extends SceneTree

## 可复现的 P3 数值抽样：godot --headless --path . --script res://tools/tests/balance_monte_carlo.gd -- --samples=1000 --seed=20261217
## 仅依赖 BalanceCurveService 纯函数，可在没有 Autoload 的 --script 环境运行。


func _initialize() -> void:
	var samples := 1000
	var seed_val := 20261217
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--samples="):
			samples = clampi(arg.trim_prefix("--samples=").to_int(), 10, 100000)
		elif arg.begins_with("--seed="):
			seed_val = arg.trim_prefix("--seed=").to_int()
	call_deferred("_run", samples, seed_val)


func _row() -> Dictionary:
	return {"samples": 0, "base_gold": 0.0, "perf_gold": 0.0, "total_gold": 0.0, "exp": 0.0}


func _run(samples: int, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var rating_rows: Array[Dictionary] = []
	var event_rows: Array[Dictionary] = []
	var mods: Array[String] = ["calm", "elite", "boss"]
	var act_gold_mults := [1.0, 1.35, 1.65, 1.95]
	var act_exp_mults := [1.0, 1.0, 1.2, 1.4]
	for act in range(1, 4):
		var treasure := BalanceCurveService.get_treasure_rewards(act)
		event_rows.append({
			"act": act,
			"rest_heal_at_5_lives": BalanceCurveService.get_rest_heal(act, 5),
			"rest_cells": BalanceCurveService.get_rest_cells(act),
			"treasure_gold": int(treasure["gold"]),
			"treasure_cells": int(treasure["cells"]),
		})
		var grades := {"S": _row(), "A": _row(), "B": _row()}
		var act_gold_mult: float = act_gold_mults[act]
		var act_exp_mult: float = act_exp_mults[act]
		for _sample in range(samples):
			var local_wave := rng.randi_range(1, 7)
			var wave := (act - 1) * 7 + local_wave
			var mod_id := mods[rng.randi_range(0, mods.size() - 1)]
			for grade in ["S", "A", "B"]:
				var base_gold := BalanceCurveService.get_base_gold(wave, mod_id)
				var perf_gold := BalanceCurveService.get_performance_gold(base_gold, grade)
				var base_exp := BalanceCurveService.get_base_exp(wave, mod_id)
				var perf_exp := BalanceCurveService.get_performance_exp(base_exp, 0, grade)
				var row: Dictionary = grades[grade]
				row["samples"] = int(row["samples"]) + 1
				row["base_gold"] = float(row["base_gold"]) + float(base_gold)
				row["perf_gold"] = float(row["perf_gold"]) + float(perf_gold)
				row["total_gold"] = float(row["total_gold"]) + float(base_gold + perf_gold) * act_gold_mult
				row["exp"] = float(row["exp"]) + float(base_exp + perf_exp) * act_exp_mult
		for grade in ["S", "A", "B"]:
			var row: Dictionary = grades[grade]
			var count := float(maxi(1, int(row["samples"])))
			rating_rows.append({
				"act": act, "grade": grade, "samples": int(row["samples"]),
				"avg_base_gold": snappedf(float(row["base_gold"]) / count, 0.01),
				"avg_perf_gold": snappedf(float(row["perf_gold"]) / count, 0.01),
				"avg_combat_gold": snappedf(float(row["total_gold"]) / count, 0.01),
				"avg_exp": snappedf(float(row["exp"]) / count, 0.01),
				"supply_picks": 3,
			})
	print(JSON.stringify({"schema": "balance_p3_v1", "seed": seed_val, "samples_per_act": samples, "events": event_rows, "ratings": rating_rows}, "  "))
	quit()
