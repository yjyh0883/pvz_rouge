extends SceneTree

## 可复现的 12 层数值抽样：godot --headless --path . --script res://tools/tests/balance_monte_carlo.gd -- --samples=1000 --seed=20261217
## 仅依赖 BalanceCurveService / CombatPoolHelper / BrainExpService 纯函数，可在无 Autoload 的 --script 环境运行。

const LAYERS := BalanceCurveService.LAYERS_PER_ACT
const MID_TREASURE_COL := 6
const REST_COL := LAYERS - 1
const ACT_HP_MULTS := {1: 1.00, 2: 1.32, 3: 1.62}
const EASY_POOL_LAST_COL := {1: 3, 2: 2, 3: 2}
const ELITE_MIN_LAYER := {1: 5, 2: 4, 3: 4}


static func _is_hard_combat(act: int, col: int, mod_id: String) -> bool:
	if mod_id == "boss" or mod_id == "elite":
		return false
	return col > int(EASY_POOL_LAST_COL.get(clampi(act, 1, 3), 2))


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


func _accumulate_battle(row: Dictionary, act: int, wave: int, local_col: int, mod_id: String, grade: String, act_gold_mult: float, act_exp_mult: float) -> void:
	var hard_rew: float = 1.12 if _is_hard_combat(act, local_col, mod_id) else 1.0
	var base_gold := BalanceCurveService.get_base_gold(wave, mod_id, 1.0, local_col)
	var perf_gold := BalanceCurveService.get_performance_gold(base_gold, grade)
	var is_boss := mod_id == "boss"
	var is_elite := mod_id == "elite"
	var base_exp := BalanceCurveService.get_base_exp(wave, mod_id, is_boss, is_elite)
	var perf_exp := BalanceCurveService.get_performance_exp(base_exp, 0, grade)
	row["samples"] = int(row["samples"]) + 1
	row["base_gold"] = float(row["base_gold"]) + float(base_gold)
	row["perf_gold"] = float(row["perf_gold"]) + float(perf_gold)
	row["total_gold"] = float(row["total_gold"]) + float(int(round(float(base_gold + perf_gold) * act_gold_mult * hard_rew)))
	row["exp"] = float(row["exp"]) + float(int(round(float(base_exp + perf_exp) * act_exp_mult * hard_rew)))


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
	var normal_mods: Array[String] = ["calm", "horde", "energy_surge", "treasure", "grave_ambush", "rush"]
	var early_mods: Array[String] = ["calm", "energy_surge", "treasure"]
	var elite_min: int = int(ELITE_MIN_LAYER.get(clampi(act, 1, 3), 4))
	var combats: Array[Dictionary] = []
	# col 1 fixed battle
	combats.append({"col": 1, "mod_id": "calm" if act == 1 else early_mods[rng.randi() % early_mods.size()]})
	var combat_streak := 1
	# col 2: 60% battle / 40% event
	if rng.randf() < 0.60:
		combats.append({"col": 2, "mod_id": early_mods[rng.randi() % early_mods.size()] if act == 1 else normal_mods[rng.randi() % normal_mods.size()]})
		combat_streak = 2
	else:
		combat_streak = 0
	var prev_elite := false
	var has_elite := false
	for col in range(3, REST_COL):
		if col == MID_TREASURE_COL:
			combat_streak = 0
			prev_elite = false
			continue
		var avoid_e := (col < elite_min) or prev_elite or (combat_streak >= 2)
		var avoid_cb := combat_streak >= 2
		var roll := rng.randf()
		if avoid_cb:
			combat_streak = 0
			prev_elite = false
		elif roll < 0.44:
			combats.append({"col": col, "mod_id": early_mods[rng.randi() % early_mods.size()] if (act == 1 and col <= 3) else normal_mods[rng.randi() % normal_mods.size()]})
			combat_streak += 1
			prev_elite = false
		elif roll < 0.70 and not avoid_e:
			combats.append({"col": col, "mod_id": "elite"})
			combat_streak += 1
			prev_elite = true
			has_elite = true
		else:
			combat_streak = 0
			prev_elite = false
	if not has_elite:
		var promo_col: int = maxi(elite_min, 5)
		var replaced := false
		for i in range(combats.size()):
			if int((combats[i] as Dictionary)["col"]) == promo_col:
				combats[i] = {"col": promo_col, "mod_id": "elite"}
				replaced = true
				break
		if not replaced:
			combats.append({"col": promo_col, "mod_id": "elite"})
	combats.append({"col": LAYERS, "mod_id": "boss"})
	return combats


func _project_brain_level(total_exp: float) -> Dictionary:
	var lv := 1
	var rem := total_exp
	while lv < 30:
		var need := float(BrainExpService.get_exp_to_next_level(lv))
		if rem < need:
			break
		rem -= need
		lv += 1
	return {"level": lv, "rem_exp": int(round(rem))}


func _base_hp_mult(global_floor: int) -> float:
	var act := clampi((global_floor - 1) / LAYERS + 1, 1, 3)
	var gf := BalanceCurveService.get_progress_floor(global_floor) - 1.0
	var act_hp := float(ACT_HP_MULTS.get(act, 1.0)) * BalanceCurveService.get_act_entry_hp_mult(act, global_floor)
	return snappedf(act_hp * (1.0 + gf * 0.085 + gf * gf * 0.0038), 0.001)


func _build_deterministic_checks() -> Dictionary:
	var hp_curve: Dictionary = {}
	for gf: int in [1, 3, 12, 13, 15, 24, 25, 27, 36]:
		hp_curve["F%d" % gf] = _base_hp_mult(gf)
	var act_sample_totals: Dictionary = {}
	for act in range(1, 4):
		var g_mult := BalanceCurveService.get_act_gold_mult(act)
		var b_list: Array[int] = []
		var s_list: Array[int] = []
		var b_sum := 0
		var s_sum := 0
		for pair in [[1, "calm"], [2, "calm"], [5, "elite"], [LAYERS, "boss"]]:
			var col := int(pair[0])
			var mod_id := str(pair[1])
			var wave := (act - 1) * LAYERS + col
			var hard_rew: float = 1.12 if _is_hard_combat(act, col, mod_id) else 1.0
			var bg := BalanceCurveService.get_base_gold(wave, mod_id, 1.0, col)
			var bg_b := int(round(float(bg + BalanceCurveService.get_performance_gold(bg, "B")) * g_mult * hard_rew))
			var bg_s := int(round(float(bg + BalanceCurveService.get_performance_gold(bg, "S")) * g_mult * hard_rew))
			b_list.append(bg_b)
			s_list.append(bg_s)
			b_sum += bg_b
			s_sum += bg_s
		act_sample_totals[str(act)] = {"cols": [1, 2, 5, LAYERS], "b_list": b_list, "b_sum": b_sum, "s_list": s_list, "s_sum": s_sum}
	return {
		"layers_per_act": LAYERS,
		"normal_hp_curve_a0": hp_curve,
		"act_four_battles": act_sample_totals,
	}


func _run(samples: int, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var rating_rows: Array[Dictionary] = []
	var uniform_rows: Array[Dictionary] = []
	var event_rows: Array[Dictionary] = []
	var act_route_totals: Array[Dictionary] = []
	var mods: Array[String] = ["calm", "elite", "boss"]
	var cum_exp_a := 0.0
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
				var wave := (act - 1) * LAYERS + col
				var mid := str(cb["mod_id"])
				for grade in ["S", "A", "B"]:
					_accumulate_battle(route_grades[grade] as Dictionary, act, wave, col, mid, grade, act_gold_mult, act_exp_mult)

			var local_wave := rng.randi_range(1, LAYERS)
			var u_wave := (act - 1) * LAYERS + local_wave
			var u_mod := mods[rng.randi() % mods.size()]
			for grade in ["S", "A", "B"]:
				_accumulate_battle(uniform_grades[grade] as Dictionary, act, u_wave, local_wave, u_mod, grade, act_gold_mult, act_exp_mult)

		var avg_combats := float(total_combats) / float(maxi(1, samples))
		var r_a: Dictionary = route_grades["A"]
		var cnt_a := float(maxi(1, int(r_a["samples"])))
		var act_gold_a := (float(r_a["total_gold"]) / cnt_a) * avg_combats
		var act_exp_a := (float(r_a["exp"]) / cnt_a) * avg_combats + float(treasure["cells"])
		cum_exp_a += act_exp_a
		var lv_proj := _project_brain_level(cum_exp_a)
		act_route_totals.append({
			"act": act,
			"avg_combats": snappedf(avg_combats, 0.01),
			"avg_act_gold_grade_a": snappedf(act_gold_a, 0.1),
			"avg_act_exp_grade_a": snappedf(act_exp_a, 0.1),
			"cum_exp_grade_a": snappedf(cum_exp_a, 0.1),
			"projected_brain_level": int(lv_proj["level"]),
		})
		rating_rows.append_array(_summarize_grades(act, route_grades, {"avg_combats_per_act": snappedf(avg_combats, 0.01)}))
		uniform_rows.append_array(_summarize_grades(act, uniform_grades))

	var payload := {
		"schema": "balance_12layer_v1",
		"layers_per_act": LAYERS,
		"seed": seed_val,
		"samples_per_act": samples,
		"events": event_rows,
		"act_route_totals": act_route_totals,
		"ratings": rating_rows,
		"uniform_ratings": uniform_rows,
		"deterministic_checks": _build_deterministic_checks(),
	}
	print(JSON.stringify(payload, "  "))
	quit()
