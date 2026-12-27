extends RefCounted
class_name DifficultyConfig

## 难度分级配置（休闲 / 标准 / 困难 / 噩梦）
## 控制敌军预算、血量、移速、刷怪间隔、初始阳光偏移与脑细胞经验倍率

const TIERS: Array[Dictionary] = [
	{
		"id": "casual", "name": "休闲", "tag": "轻松割草",
		"color": Color(0.36, 0.86, 0.45), "budget_mult": 0.78, "hp_mult": 0.78,
		"speed_mult": 0.88, "interval_mult": 1.20, "sun_bonus": 50, "exp_mult": 1.0,
		"gold_bonus": 15, "gold_mult": 1.0, "starting_lives": 5,
		"desc": "敌血78% · 5命 · 开局+50☀/+15G · 轻松体验",
	},
	{
		"id": "normal", "name": "标准", "tag": "推荐平衡",
		"color": Color(0.35, 0.78, 1.0), "budget_mult": 1.00, "hp_mult": 1.00,
		"speed_mult": 1.00, "interval_mult": 1.00, "sun_bonus": 0, "exp_mult": 1.0,
		"gold_bonus": 0, "gold_mult": 1.0, "starting_lives": 4,
		"desc": "敌血100% · 4命 · 标准平衡",
	},
	{
		"id": "hard", "name": "困难", "tag": "高压博弈",
		"color": Color(0.98, 0.62, 0.20), "budget_mult": 1.18, "hp_mult": 1.20,
		"speed_mult": 1.08, "interval_mult": 0.90, "sun_bonus": -25, "exp_mult": 1.20,
		"gold_bonus": 0, "gold_mult": 1.12, "starting_lives": 3,
		"desc": "敌血120% · 3命 · 开局-25☀ · 经验+20%/金+12%",
	},
	{
		"id": "nightmare", "name": "噩梦", "tag": "极限尸潮",
		"color": Color(0.94, 0.24, 0.28), "budget_mult": 1.38, "hp_mult": 1.42,
		"speed_mult": 1.15, "interval_mult": 0.82, "sun_bonus": -25, "exp_mult": 1.40,
		"gold_bonus": -10, "gold_mult": 1.25, "starting_lives": 3,
		"desc": "敌血142% · 3命 · 开局-25☀/-10G · 经验+40%/金+25%",
	},
]


static func get_all_tiers() -> Array[Dictionary]:
	return TIERS


static func get_tier(diff_id: String) -> Dictionary:
	for t in TIERS:
		if str(t["id"]) == diff_id:
			return t
	return TIERS[1]


static func get_tier_name(diff_id: String) -> String:
	return str(get_tier(diff_id).get("name", "标准"))


static func is_casual(diff_id: String) -> bool:
	return diff_id == "casual"


static func is_ranked_for_ascension(diff_id: String) -> bool:
	return diff_id != "casual"


static func legacy_diff_to_ascension(diff_id: String) -> int:
	if diff_id == "hard":
		return 8
	if diff_id == "nightmare":
		return 14
	return 0
