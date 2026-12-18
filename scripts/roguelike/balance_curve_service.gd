extends RefCounted
class_name BalanceCurveService

## P3 纯数值曲线：不引用 Autoload、场景树或实体，供真实结算与独立抽样共用。

const LAYERS_PER_ACT := 7
const ACT_GOLD_MULTS := {1: 1.00, 2: 1.25, 3: 1.50}
const ACT_EXP_MULTS := {1: 1.00, 2: 1.25, 3: 1.55}
const LATE_NORMAL_WAVE_CAP_ENABLED := true


static func get_floor_dmg_mult(act_index: int, global_floor: int, base_act_dmg: float) -> float:
	var act := clampi(act_index, 1, 3)
	var local_col := global_floor - (act - 1) * LAYERS_PER_ACT
	if act == 2 and local_col >= 1 and local_col <= 2:
		return minf(base_act_dmg, 1.45)
	if act == 3 and local_col >= 1 and local_col <= 2:
		return minf(base_act_dmg, 2.15)
	return base_act_dmg


static func adjust_late_normal_pacing(global_floor: int, is_normal_battle: bool, base_sub_waves: int, budget: int, enabled: bool = LATE_NORMAL_WAVE_CAP_ENABLED) -> Dictionary:
	if enabled and is_normal_battle and global_floor >= 17 and global_floor <= 20 and base_sub_waves > 6:
		var capped_sub := 6
		var scaled_budget := int(round(float(budget) * float(capped_sub) / float(base_sub_waves)))
		return {"sub_waves": capped_sub, "budget": scaled_budget, "compressed": true}
	return {"sub_waves": base_sub_waves, "budget": budget, "compressed": false}


static func get_act_gold_mult(act: int) -> float:
	return float(ACT_GOLD_MULTS.get(clampi(act, 1, 3), 1.0))


static func get_act_exp_mult(act: int) -> float:
	return float(ACT_EXP_MULTS.get(clampi(act, 1, 3), 1.0))


static func get_grade(lives: int, start_lives: int, mowers_used: int) -> String:
	if lives >= start_lives and start_lives > 0:
		return "S" if mowers_used == 0 else "A"
	return "B"


static func get_base_gold(wave: int, mod_id: String, diff_mult: float = 1.0, pricing_wave: int = -1) -> int:
	var w := maxi(1, wave)
	var pw := pricing_wave if pricing_wave > 0 else w
	var raw_base := 28.0 + float(mini(pw, 24) - 1) * 5.0
	if mod_id == "boss":
		raw_base = ceil(raw_base * 1.90)
	elif mod_id in ["elite", "horde"]:
		raw_base = ceil(raw_base * 1.45)
	return int(round(raw_base * diff_mult))


static func get_performance_gold(base_gold: int, grade: String) -> int:
	var mult := 0.20 if grade == "S" else (0.10 if grade == "A" else 0.0)
	return int(round(float(base_gold) * mult))


const WAVE_MOD_EXP_MULTS := {
	"calm": 1.0,
	"energy_surge": 1.10,
	"grave_ambush": 1.25,
	"horde": 1.25,
	"rush": 1.30,
	"treasure": 1.35,
	"conveyor": 1.40,
	"elite": 1.45,
	"boss": 1.85,
}


static func get_wave_mod_exp_mult(mod_id: String, is_boss: bool = false, is_elite: bool = false) -> float:
	if is_boss or mod_id == "boss":
		return float(WAVE_MOD_EXP_MULTS["boss"])
	if is_elite or mod_id == "elite":
		return float(WAVE_MOD_EXP_MULTS["elite"])
	return float(WAVE_MOD_EXP_MULTS.get(mod_id, 1.0))


static func get_base_exp(wave: int, mod_id: String, is_boss: bool = false, is_elite: bool = false) -> int:
	var w := maxi(1, wave)
	var normal_base := (52 + (w - 1) * 14) if w <= 7 else (136 + (w - 7) * 8)
	var mult := get_wave_mod_exp_mult(mod_id, is_boss, is_elite)
	var scaled := int(round(float(normal_base) * mult))
	if is_boss or mod_id == "boss":
		return maxi(260, scaled)
	return scaled


static func get_performance_exp(base_exp: int, env_bonus: int, grade: String) -> int:
	var mult := 0.20 if grade == "S" else (0.10 if grade == "A" else 0.0)
	return int(round(float(base_exp + env_bonus) * mult))


static func get_rest_heal(_act: int, max_lives: int, ascension_level: int = 0) -> int:
	return mini(max_lives, 1 if ascension_level >= 5 else 2)


static func get_rest_cells(act: int) -> int:
	return 120 + 60 * (clampi(act, 1, 3) - 1)


static func get_treasure_rewards(act: int) -> Dictionary:
	var a := clampi(act, 1, 3)
	return {"gold": 85, "cells": 140 + 70 * (a - 1)}
