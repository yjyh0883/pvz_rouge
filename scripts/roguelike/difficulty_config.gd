extends RefCounted
class_name DifficultyConfig

## 难度分级配置（休闲 / 标准 / 困难 / 噩梦）
## 控制敌军预算、血量、移速、刷怪间隔、初始阳光偏移与脑细胞经验倍率

const TIERS: Array[Dictionary] = [
	{
		"id": "casual", "name": "休闲", "tag": "轻松割草",
		"color": Color(0.36, 0.86, 0.45), "budget_mult": 0.68, "hp_mult": 0.78,
		"speed_mult": 0.62, "interval_mult": 1.25, "sun_bonus": 75, "exp_mult": 1.0,
		"gold_bonus": 15, "gold_mult": 1.0,
		"desc": "敌军血量78% · 慢速从容 · 开局+75☀/+15G · 轻松体验",
	},
	{
		"id": "normal", "name": "标准", "tag": "推荐平衡",
		"color": Color(0.35, 0.78, 1.0), "budget_mult": 0.85, "hp_mult": 0.88,
		"speed_mult": 0.70, "interval_mult": 1.15, "sun_bonus": 50, "exp_mult": 1.0,
		"gold_bonus": 0, "gold_mult": 1.0,
		"desc": "敌军血量88% · 原版节奏 · 开局+50☀ · 经典平衡",
	},
	{
		"id": "hard", "name": "困难", "tag": "高压博弈",
		"color": Color(0.98, 0.62, 0.20), "budget_mult": 1.08, "hp_mult": 1.05,
		"speed_mult": 0.82, "interval_mult": 0.98, "sun_bonus": 0, "exp_mult": 1.20,
		"gold_bonus": 0, "gold_mult": 1.15,
		"desc": "敌军血量105% · 尸潮密集 · 经验+20% · 金币+15%",
	},
	{
		"id": "nightmare", "name": "噩梦", "tag": "极限尸潮",
		"color": Color(0.94, 0.24, 0.28), "budget_mult": 1.28, "hp_mult": 1.25,
		"speed_mult": 0.94, "interval_mult": 0.88, "sun_bonus": -25, "exp_mult": 1.45,
		"gold_bonus": -10, "gold_mult": 1.30,
		"desc": "敌军血量125% · 极速压境 · 开局-25☀/-10G · 经验+45% · 金币+30%",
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
