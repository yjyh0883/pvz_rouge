extends RefCounted
class_name TravelDifficultyService

## 旅行无尽模式精兵化难度曲线服务（分阶段平缓增长 + 数量/移速硬封顶，零 Autoload 静态引用）

const MAX_ZOMBIE_SPEED := 1.60
const MAX_ALIVE_CAP := 32
const MAX_ALIVE_BOSS_CAP := 36
const MAX_TOTAL_CAP := 80
const MAX_BUDGET_CAP := 4800
const CAP_ROUND := 18
const MAX_BASE_HP_MULT := 17.46
const MAX_BOSS_HP_MULT := 19.0
const MAX_NORMAL_COMP := 2.2
const MAX_BOSS_BODY_COMP := 1.4


static func resolve_comp_mults(round_idx: int, budget_comp: float, trim_comp: float) -> Dictionary:
	var t := clampf(trim_comp, 1.0, MAX_NORMAL_COMP)
	if round_idx > CAP_ROUND:
		var merged := maxf(budget_comp, t)
		return {"normal": minf(MAX_NORMAL_COMP, merged), "boss_body": minf(MAX_BOSS_BODY_COMP, merged)}
	var legacy := budget_comp * t
	return {"normal": legacy, "boss_body": legacy}


static func get_round_profile(round_idx: int, difficulty_id: String, contracts: Array[String] = []) -> Dictionary:
	var r := maxi(1, round_idx)
	var rf := float(r - 1)
	var cycle := (r - 1) / 6 + 1
	var slot := (r - 1) % 6 + 1
	var d_cfg := DifficultyConfig.get_tier(difficulty_id)

	var base_hp := 6.80 + rf * 0.50
	if r >= CAP_ROUND:
		base_hp = MAX_BASE_HP_MULT
	elif r > 6:
		base_hp = 9.30 + float(r - 6) * 0.68
	var base_hp_mult := base_hp * float(d_cfg["hp_mult"])

	var growth := rf if r <= 36 else 35.0 + 2.0 * (sqrt(float(r - 35)) - 1.0)
	var raw_budget := int(round((1150.0 + growth * 165.0) * float(d_cfg["budget_mult"])))
	var budget := mini(MAX_BUDGET_CAP, raw_budget)
	var budget_comp := 1.0 + float(maxi(0, raw_budget - budget)) / 3000.0
	var capped := r > CAP_ROUND
	var comps := resolve_comp_mults(r, budget_comp, 1.0)
	var normal_comp := float(comps["normal"])
	var boss_body_comp := float(comps["boss_body"])

	var total_cap := MAX_TOTAL_CAP if slot == 6 else (74 if (slot == 3 or slot == 5) else 68)
	var base_total := (44 if slot == 6 else (40 if (slot == 3 or slot == 5) else 34)) + r * 2
	var max_total := mini(total_cap, base_total)
	var sub_waves := (9 if cycle >= 2 else 8) if slot == 6 else (7 if (slot == 3 or slot == 5) else (5 if r <= 3 else 6))
	var alive_cap := MAX_ALIVE_BOSS_CAP if slot == 6 else MAX_ALIVE_CAP
	var speed_mult := minf(1.48, (1.18 + minf(rf, 30.0) * 0.008) * float(d_cfg["speed_mult"]))
	var dmg_mult := minf(4.20, 2.50 + rf * 0.06)
	var raw_boss_hp := 14.0 + minf(float(cycle - 1), 10.0) * 2.5
	var boss_hp_mult := minf(MAX_BOSS_HP_MULT, raw_boss_hp) if capped else raw_boss_hp
	var spawn_interval := maxf(0.55, (1.35 - minf(rf, 24.0) * 0.025) * float(d_cfg["interval_mult"]))

	var contract_hp_mult := 1.0
	if "elite_doctrine" in contracts:
		max_total = maxi(10, int(round(float(max_total) * 0.65)))
		contract_hp_mult = 1.45
		dmg_mult *= 1.15
	if "swift_march" in contracts:
		speed_mult = minf(MAX_ZOMBIE_SPEED, speed_mult * 1.10)

	var hp_mult := base_hp_mult * normal_comp * contract_hp_mult
	var boss_base_hp_mult := base_hp_mult * boss_body_comp * contract_hp_mult

	return {
		"round": r,
		"cycle": cycle,
		"slot": slot,
		"budget": budget,
		"raw_budget": raw_budget,
		"max_total_zombies": max_total,
		"max_alive_zombies": alive_cap,
		"sub_waves": sub_waves,
		"base_hp_mult": base_hp_mult,
		"budget_comp": budget_comp,
		"normal_comp": normal_comp,
		"boss_body_comp": boss_body_comp,
		"contract_hp_mult": contract_hp_mult,
		"hp_mult": hp_mult,
		"boss_base_hp_mult": boss_base_hp_mult,
		"capped": capped,
		"speed_mult": minf(MAX_ZOMBIE_SPEED, speed_mult),
		"dmg_mult": dmg_mult,
		"boss_hp_mult": boss_hp_mult,
		"spawn_interval": spawn_interval,
	}
