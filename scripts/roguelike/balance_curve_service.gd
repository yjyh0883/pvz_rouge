extends RefCounted
class_name BalanceCurveService

## P3 纯数值曲线：不引用 Autoload、场景树或实体，供真实结算与独立抽样共用。

const LAYERS_PER_ACT := 12
const ACT_GOLD_MULTS := {1: 1.00, 2: 1.25, 3: 1.50}
const ACT_EXP_MULTS := {1: 1.00, 2: 1.25, 3: 1.55}
const LATE_NORMAL_WAVE_CAP_ENABLED := true
const BATTLE_DURATION_BY_DIFFICULTY := {
	"casual": 1.15, "normal": 1.20, "hard": 1.42, "nightmare": 1.65,
}


static func get_progress_floor(global_floor: int) -> float:
	var g := maxi(1, global_floor)
	if LAYERS_PER_ACT == 7:
		return float(g)
	var total := 3 * LAYERS_PER_ACT
	if g > total:
		return 21.0 + float(g - total)
	var act := clampi((g - 1) / LAYERS_PER_ACT + 1, 1, 3)
	var local := clampi(g - (act - 1) * LAYERS_PER_ACT, 1, LAYERS_PER_ACT)
	var seg_start := float((act - 1) * 7 + 1)
	if local == 1:
		return seg_start
	if local == 2 and act == 1:
		return 2.0
	return seg_start + (float(local - 1) / float(maxi(1, LAYERS_PER_ACT - 1))) * 6.0


static func get_node_base_budget(act_index: int, col: int, gf: float) -> float:
	if act_index == 1:
		match col:
			1: return 135.0
			2: return 180.0
			3: return 225.0
			4: return 275.0
			5: return 335.0
			6: return 395.0
			7: return 445.0
			_:
				if col <= 0:
					return 135.0
	return 220.0 + gf * 82.0


static func get_battle_duration_mult(difficulty_id: String = "normal", global_floor: int = 1) -> float:
	## 关卡时长随难度与进度适度拉长：难度基础倍率 + 层数渐进（封顶 +24%）
	var base := float(BATTLE_DURATION_BY_DIFFICULTY.get(difficulty_id, 1.20))
	var progress := clampf(maxf(0.0, get_progress_floor(global_floor) - 1.0) * 0.012, 0.0, 0.24)
	return base + progress


static func get_battle_spawn_pace_mult(difficulty_id: String = "normal", global_floor: int = 1) -> float:
	## 出怪间隔公式已内置 DifficultyConfig.interval_mult，这里折算为统一时长倍率
	var tier := DifficultyConfig.get_tier(difficulty_id)
	var interval_mult := maxf(0.5, float(tier.get("interval_mult", 1.0)))
	return get_battle_duration_mult(difficulty_id, global_floor) / interval_mult


static func get_act_entry_hp_mult(act_index: int, global_floor: int) -> float:
	if act_index != 2 and act_index != 3:
		return 1.0
	var layer: int = global_floor - (act_index - 1) * LAYERS_PER_ACT
	return 0.90 if layer == 1 else (0.95 if layer == 2 else 1.0)


static func get_floor_dmg_mult(act_index: int, global_floor: int, base_act_dmg: float) -> float:
	var act := clampi(act_index, 1, 3)
	var local_col := global_floor - (act - 1) * LAYERS_PER_ACT
	if act == 2 and local_col >= 1 and local_col <= 2:
		return minf(base_act_dmg, 1.45)
	if act == 3 and local_col >= 1 and local_col <= 2:
		return minf(base_act_dmg, 2.15)
	return base_act_dmg


static func adjust_late_normal_pacing(global_floor: int, is_normal_battle: bool, base_sub_waves: int, budget: int, enabled: bool = LATE_NORMAL_WAVE_CAP_ENABLED) -> Dictionary:
	var late_start := 3 * LAYERS_PER_ACT - 4
	var late_end := 3 * LAYERS_PER_ACT - 1
	if enabled and is_normal_battle and global_floor >= late_start and global_floor <= late_end and base_sub_waves > 6:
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
	"conveyor": 1.18,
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
	var ew := get_progress_floor(w)
	var normal_base := int(round(52.0 + (ew - 1.0) * 14.0)) if ew <= 7.0 else int(round(136.0 + (ew - 7.0) * 8.0))
	var mult := get_wave_mod_exp_mult(mod_id, is_boss, is_elite)
	var scaled := int(round(float(normal_base) * mult))
	if is_boss or mod_id == "boss":
		return maxi(260, scaled)
	return scaled


static func get_performance_exp(base_exp: int, env_bonus: int, grade: String) -> int:
	var mult := 0.20 if grade == "S" else (0.10 if grade == "A" else 0.0)
	return int(round(float(base_exp + env_bonus) * mult))


static func get_rest_heal(_act: int, max_lives: int, ascension_level: int = 0) -> int:
	var cap: int = maxi(1, max_lives)
	var raw: int = maxi(1, int(floor(float(cap) * 0.10))) if ascension_level >= 5 else maxi(2, int(floor(float(cap) * 0.15)))
	return mini(cap, raw)


static func get_rest_cells(act: int) -> int:
	return 120 + 60 * (clampi(act, 1, 3) - 1)


static func get_treasure_rewards(act: int) -> Dictionary:
	var a := clampi(act, 1, 3)
	return {"gold": 85, "cells": 140 + 70 * (a - 1)}
