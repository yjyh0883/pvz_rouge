extends RefCounted
class_name TravelDifficultyService

## 旅行无尽模式精兵化难度曲线服务（分阶段平缓增长 + 数量/移速硬封顶，零 Autoload 静态引用）

const MAX_ZOMBIE_SPEED := 1.60
const MAX_ALIVE_CAP := 28
const MAX_TOTAL_CAP := 48
const MAX_BUDGET_CAP := 4800


static func get_round_profile(round_idx: int, difficulty_id: String, contracts: Array[String] = []) -> Dictionary:
	var r := maxi(1, round_idx)
	var rf := float(r - 1)
	var cycle := (r - 1) / 6 + 1
	var slot := (r - 1) % 6 + 1
	var d_cfg := DifficultyConfig.get_tier(difficulty_id)

	var base_hp := 6.80 + rf * 0.50
	if r > 36:
		base_hp = minf(90.0, 34.56 + float(r - 36) * 1.10)
	elif r > 18:
		base_hp = 17.46 + float(r - 18) * 0.95
	elif r > 6:
		base_hp = 9.30 + float(r - 6) * 0.68
	var hp_mult := base_hp * float(d_cfg["hp_mult"])

	var raw_budget := int(round((1150.0 + rf * 165.0) * float(d_cfg["budget_mult"])))
	var budget := mini(MAX_BUDGET_CAP, raw_budget)
	if raw_budget > budget:
		hp_mult *= 1.0 + float(raw_budget - budget) / 3000.0

	var max_total := mini(MAX_TOTAL_CAP, 22 + r + (4 if slot == 6 else 0))
	var sub_waves := 4 if (slot == 6 or slot == 3 or slot == 5) else 3
	var speed_mult := minf(1.48, (1.18 + minf(rf, 30.0) * 0.008) * float(d_cfg["speed_mult"]))
	var dmg_mult := minf(4.20, 2.50 + rf * 0.06)
	var boss_hp_mult := 14.0 + minf(float(cycle - 1), 10.0) * 2.5
	var spawn_interval := maxf(0.55, (1.35 - minf(rf, 24.0) * 0.025) * float(d_cfg["interval_mult"]))

	if "elite_doctrine" in contracts:
		max_total = maxi(10, int(round(float(max_total) * 0.65)))
		hp_mult *= 1.45
		dmg_mult *= 1.15
	if "swift_march" in contracts:
		speed_mult = minf(MAX_ZOMBIE_SPEED, speed_mult * 1.10)

	return {
		"round": r,
		"cycle": cycle,
		"slot": slot,
		"budget": budget,
		"max_total_zombies": max_total,
		"max_alive_zombies": MAX_ALIVE_CAP,
		"sub_waves": sub_waves,
		"hp_mult": hp_mult,
		"speed_mult": minf(MAX_ZOMBIE_SPEED, speed_mult),
		"dmg_mult": dmg_mult,
		"boss_hp_mult": boss_hp_mult,
		"spawn_interval": spawn_interval,
	}
