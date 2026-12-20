extends RefCounted
class_name UnlockCatalog

## 图鉴与零数值肝度解锁目录（8 植物 / 12 饰品 / 5 Boss 圣物，零永久属性增益，零 Autoload 静态引用）

const RULES: Array[Dictionary] = [
	# === 植物（初始解锁 27 / 35，可解锁 8 株）===
	{"kind": "plant", "id": "melon_pult", "name": "西瓜投手", "desc": "通关第 I 幕（任意大脑）", "stat": "max_act_cleared", "target": 1, "icon": "res://assets/cards/card_melon_pult.png"},
	{"kind": "plant", "id": "winter_melon", "name": "冰瓜", "desc": "已解锁西瓜投手，且携带 ≥2 株冰/控植物通关第 II 幕", "stat": "act2_ice_clear", "target": 1, "prereq_kind": "plant", "prereq_id": "melon_pult", "icon": "res://assets/cards/card_winter_melon.png"},
	{"kind": "plant", "id": "gloom_shroom", "name": "忧郁蘑菇", "desc": "在夜战或迷雾地形赢得 3 场战斗", "stat": "night_wins", "target": 3, "icon": "res://assets/cards/card_gloom_shroom.png"},
	{"kind": "plant", "id": "cattail", "name": "猫尾草", "desc": "累计击杀 10 只水路或飞行僵尸", "stat": "water_air_kills", "target": 10, "icon": "res://assets/cards/card_cattail.png"},
	{"kind": "plant", "id": "starfruit", "name": "杨桃", "desc": "累计完成 1 次三幕远征通关", "stat": "total_clears", "target": 1, "icon": "res://assets/cards/card_starfruit.png"},
	{"kind": "plant", "id": "pumpkin", "name": "南瓜头", "desc": "单场同时在场 ≥4 株防御类植物并获胜", "stat": "fortress_wins", "target": 1, "icon": "res://assets/cards/card_pumpkin.png"},
	{"kind": "plant", "id": "marigold", "name": "金盏花", "desc": "局内累计赚取金币达 500G", "stat": "total_gold_earned", "target": 500, "icon": "res://assets/cards/card_marigold.png"},
	{"kind": "plant", "id": "imitater", "name": "模仿者", "desc": "使用至少 2 种不同大脑各通关一次", "stat": "cleared_brains_count", "target": 2, "icon": "res://assets/cards/card_imitater.png"},

	# === 饰品（初始解锁 35 / 47，可解锁 12 件）===
	{"kind": "item", "id": "gold_watering_can", "name": "黄金水壶", "desc": "在暴雨/寒潮/雷暴/冰雹下赢得 1 场战斗", "stat": "extreme_weather_wins", "target": 1, "icon": "res://assets/ui/zen_tools/watering_can_gold.png"},
	{"kind": "item", "id": "lucky_dice", "name": "戴夫的灌铅骰子", "desc": "累计在商店刷新货架 12 次", "stat": "total_shop_rerolls", "target": 12, "icon": "res://assets/items/generated/lucky_dice.png"},
	{"kind": "item", "id": "dave_taco", "name": "戴夫的墨西哥卷饼", "desc": "剩余生命 ≤ 1 时逆转赢得 1 场战斗", "stat": "clutch_wins", "target": 1, "icon": "res://assets/items/pvz/taco.png"},
	{"kind": "item", "id": "dave_toolbox", "name": "戴夫的战备腰带", "desc": "单局内卡槽上限达到 9 格", "stat": "max_card_slots", "target": 9, "icon": "res://assets/items/pvz/car_keys.png"},
	{"kind": "item", "id": "mycelium_network", "name": "菌丝网络", "desc": "累计种植菌菇类植物 25 株", "stat": "mushrooms_placed", "target": 25, "icon": "res://assets/items/generated/mycelium_network.png"},
	{"kind": "item", "id": "ricochet_pod", "name": "弹射豆荚", "desc": "累计触发暴击 30 次", "stat": "total_crits", "target": 30, "icon": "res://assets/items/generated/ricochet_pod.png"},
	{"kind": "item", "id": "aegis_resonator", "name": "铁壁共振核", "desc": "累计完成 3 场零推车受损战斗", "stat": "flawless_wins", "target": 3, "icon": "res://assets/items/generated/aegis_resonator.png"},
	{"kind": "item", "id": "cryo_crystal", "name": "凝霜晶簇", "desc": "累计减速或冻结僵尸 80 次", "stat": "total_cc_hits", "target": 80, "icon": "res://assets/items/generated/cryo_crystal.png"},
	{"kind": "item", "id": "hail_anvil", "name": "寒霜锻铁砧", "desc": "累计击杀 10 只精英僵尸", "stat": "total_elites_killed", "target": 10, "icon": "res://assets/items/generated/hail_anvil.png"},
	{"kind": "item", "id": "terrarium_orb", "name": "温室生态球", "desc": "累计完成 4 种不同天气的战斗", "stat": "seen_weathers_count", "target": 4, "icon": "res://assets/items/weather/terrarium_orb.png"},
	{"kind": "item", "id": "barometer_dial", "name": "气象气压计", "desc": "在暴雨/寒潮/雷暴/冰雹下赢得 3 场战斗", "stat": "extreme_weather_wins", "target": 3, "icon": "res://assets/items/weather/barometer_dial.png"},
	{"kind": "item", "id": "tree_wisdom_food", "name": "智慧树养料", "desc": "累计刻录 3 次基因铭文", "stat": "total_inscriptions", "target": 3, "icon": "res://assets/items/pvz/tree_food.png"},

	# === Boss 圣物（初始解锁 12 / 17，可解锁 5 件）===
	{"kind": "relic", "id": "relic_star_emblem", "name": "星轨圣徽", "desc": "累计击杀 3 名首领 Boss", "stat": "total_bosses_killed", "target": 3, "icon": "res://assets/ui/icon_trophy.png"},
	{"kind": "relic", "id": "relic_mycelium_heart", "name": "菌脉之心", "desc": "使用「暗夜菇农」通关任意一幕或完成第 II 幕", "stat": "mycelium_clear", "target": 1, "icon": "res://assets/ui/icon_gift.png"},
	{"kind": "relic", "id": "relic_burn_bridges", "name": "破釜沉舟", "desc": "完成 1 次三幕远征通关", "stat": "total_clears", "target": 1, "icon": "res://assets/ui/icon_upgrade.png"},
	{"kind": "relic", "id": "relic_overfertilize", "name": "过度施肥", "desc": "在困难或噩梦难度赢得第 I 幕 Boss 战", "stat": "hard_act1_boss_wins", "target": 1, "icon": "res://assets/ui/icon_upgrade.png"},
	{"kind": "relic", "id": "relic_eternal_night", "name": "永夜怀表", "desc": "无尽旅行到达第 6 轮或困难通关", "stat": "eternal_night_prog", "target": 6, "icon": "res://assets/ui/icon_trophy.png"},
]

const KIND_LABELS := {"plant": "植物", "item": "饰品", "relic": "圣物"}


static func get_all_rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RULES:
		out.append((r as Dictionary).duplicate(true))
	return out


static func get_rules_for_kind(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RULES:
		if str((r as Dictionary).get("kind", "")) == kind:
			out.append((r as Dictionary).duplicate(true))
	return out


static func get_rule(kind: String, id: String) -> Dictionary:
	for r in RULES:
		var d := r as Dictionary
		if str(d.get("kind", "")) == kind and str(d.get("id", "")) == id:
			return d.duplicate(true)
	return {}


static func is_gated(kind: String, id: String) -> bool:
	return not get_rule(kind, id).is_empty()


static func get_kind_label(kind: String) -> String:
	return str(KIND_LABELS.get(kind, kind))
