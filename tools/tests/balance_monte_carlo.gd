extends SceneTree

## 可复现的 P3/V2-P0 数值抽样：godot --headless --path . --script res://tools/tests/balance_monte_carlo.gd -- --samples=1000 --seed=20261217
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


func _accumulate_battle(row: Dictionary, wave: int, local_col: int, mod_id: String, grade: String, act_gold_mult: float, act_exp_mult: float) -> void:
	var base_gold := BalanceCurveService.get_base_gold(wave, mod_id, 1.0, local_col)
	var perf_gold := BalanceCurveService.get_performance_gold(base_gold, grade)
	var is_boss := mod_id == "boss"
	var is_elite := mod_id == "elite"
	var base_exp := BalanceCurveService.get_base_exp(wave, mod_id, is_boss, is_elite)
	var perf_exp := BalanceCurveService.get_performance_exp(base_exp, 0, grade)
	row["samples"] = int(row["samples"]) + 1
	row["base_gold"] = float(row["base_gold"]) + float(base_gold)
	row["perf_gold"] = float(row["perf_gold"]) + float(perf_gold)
	row["total_gold"] = float(row["total_gold"]) + float(int(round(float(base_gold + perf_gold) * act_gold_mult)))
	row["exp"] = float(row["exp"]) + float(int(round(float(base_exp + perf_exp) * act_exp_mult)))


func _summarize_grades(act: int, grades: Dictionary, extra: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for grade in ["S", "A", "B"]:
		var row: Dictionary = grades[grade]
		var count := float(maxi(1, int(row["samples"])))
		var entry := {
			"act": act, "grade": grade, "samples": int(row["samples"]),
			"avg_base_gold": snappedf(float(row["base_gold"]) / count, 0.01),
			"avg_perf_gold": snappedf(float(row["perf_gold"]) / count, 0.01),
			"avg_combat_gold": snappedf(float(row["total_gold"]) / count, 0.01),
			"avg_exp": snappedf(float(row["exp"]) / count, 0.01),
			"supply_picks": 3,
		}
		for k in extra:
			entry[k] = extra[k]
		out.append(entry)
	return out


func _roll_map_route_combats(act: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var normal_mods: Array[String] = ["calm", "horde", "energy_surge", "treasure", "grave_ambush", "rush", "conveyor"]
	var early_mods: Array[String] = ["calm", "energy_surge", "treasure"]
	var combats: Array[Dictionary] = []
	combats.append({"col": 1, "mod_id": early_mods[rng.randi() % early_mods.size()]})
	if rng.randf() < 0.60:
		combats.append({"col": 2, "mod_id": early_mods[rng.randi() % early_mods.size()] if act == 1 else normal_mods[rng.randi() % normal_mods.size()]})
	var prev_elite := false
	var has_elite := false
	for col in range(3, 6):
		var roll := rng.randf()
		if roll < 0.40:
			combats.append({"col": col, "mod_id": normal_mods[rng.randi() % normal_mods.size()]})
			prev_elite = false
		elif roll < 0.64 and not prev_elite:
			combats.append({"col": col, "mod_id": "elite"})
			prev_elite = true
			has_elite = true
		else:
			prev_elite = false
	if not has_elite:
		var replaced := false
		for i in range(combats.size()):
			if int((combats[i] as Dictionary)["col"]) == 4:
				combats[i] = {"col": 4, "mod_id": "elite"}
				replaced = true
				break
		if not replaced:
			combats.append({"col": 4, "mod_id": "elite"})
	combats.append({"col": 7, "mod_id": "boss"})
	return combats


func _build_deterministic_checks() -> Dictionary:
	var f18_base := BalanceCurveService.get_base_gold(18, "calm", 1.0, 4)
	var f18_perf := BalanceCurveService.get_performance_gold(f18_base, "B")
	var a3_mult := BalanceCurveService.get_act_gold_mult(3)
	var f18_total := int(round(float(f18_base + f18_perf) * a3_mult))
	var act_four_battle_totals: Dictionary = {}
	for act in range(1, 4):
		var g_mult := BalanceCurveService.get_act_gold_mult(act)
		var b_list: Array[int] = []
		var s_list: Array[int] = []
		var b_sum := 0
		var s_sum := 0
		for pair in [[1, "calm"], [2, "calm"], [4, "elite"], [7, "boss"]]:
			var col := int(pair[0])
			var mod_id := str(pair[1])
			var wave := (act - 1) * BalanceCurveService.LAYERS_PER_ACT + col
			var bg := BalanceCurveService.get_base_gold(wave, mod_id, 1.0, col)
			var bg_b := int(round(float(bg + BalanceCurveService.get_performance_gold(bg, "B")) * g_mult))
			var bg_s := int(round(float(bg + BalanceCurveService.get_performance_gold(bg, "S")) * g_mult))
			b_list.append(bg_b)
			s_list.append(bg_s)
			b_sum += bg_b
			s_sum += bg_s
		act_four_battle_totals[str(act)] = {"b_list": b_list, "b_sum": b_sum, "s_list": s_list, "s_sum": s_sum}
	return {
		"f18_col4_calm_b": {"base_gold": f18_base, "act_gold_mult": a3_mult, "total_gold": f18_total},
		"act_four_battles": act_four_battle_totals,
	}


func _run(samples: int, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var rating_rows: Array[Dictionary] = []
	var uniform_rows: Array[Dictionary] = []
	var event_rows: Array[Dictionary] = []
	var mods: Array[String] = ["calm", "elite", "boss"]
	for act in range(1, 4):
		var act_gold_mult := BalanceCurveService.get_act_gold_mult(act)
		var act_exp_mult := BalanceCurveService.get_act_exp_mult(act)
		var treasure := BalanceCurveService.get_treasure_rewards(act)
		event_rows.append({
			"act": act,
			"rest_heal_at_5_lives": BalanceCurveService.get_rest_heal(act, 5),
			"rest_cells": BalanceCurveService.get_rest_cells(act),
			"treasure_gold": int(treasure["gold"]),
			"treasure_cells": int(treasure["cells"]),
		})
		var route_grades := {"S": _row(), "A": _row(), "B": _row()}
		var uniform_grades := {"S": _row(), "A": _row(), "B": _row()}
		var total_combats := 0
		for _sample in range(samples):
			var route_combats := _roll_map_route_combats(act, rng)
			total_combats += route_combats.size()
			for cb in route_combats:
				var col := int(cb["col"])
				var wave := (act - 1) * BalanceCurveService.LAYERS_PER_ACT + col
				var mid := str(cb["mod_id"])
				for grade in ["S", "A", "B"]:
					_accumulate_battle(route_grades[grade] as Dictionary, wave, col, mid, grade, act_gold_mult, act_exp_mult)

			var local_wave := rng.randi_range(1, 7)
			var u_wave := (act - 1) * BalanceCurveService.LAYERS_PER_ACT + local_wave
			var u_mod := mods[rng.randi() % mods.size()]
			for grade in ["S", "A", "B"]:
				_accumulate_battle(uniform_grades[grade] as Dictionary, u_wave, local_wave, u_mod, grade, act_gold_mult, act_exp_mult)

		var avg_combats := snappedf(float(total_combats) / float(maxi(1, samples)), 0.01)
		rating_rows.append_array(_summarize_grades(act, route_grades, {"avg_combats_per_act": avg_combats}))
		uniform_rows.append_array(_summarize_grades(act, uniform_grades))

	var payload := {
		"schema": "balance_p3_v2",
		"seed": seed_val,
		"samples_per_act": samples,
		"events": event_rows,
		"ratings": rating_rows,
		"uniform_ratings": uniform_rows,
		"deterministic_checks": _build_deterministic_checks(),
	}
	print(JSON.stringify(payload, "  "))
	quit()
