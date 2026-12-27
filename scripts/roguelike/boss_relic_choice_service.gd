extends RefCounted
class_name BossRelicChoiceService

const ROUTES: Dictionary = {
	"relic_butter_crown": "control", "relic_ash_core": "ash", "relic_bastion_heart": "fortress",
	"relic_barrage_storm": "barrage", "relic_star_emblem": "barrage",
	"relic_mycelium_heart": "swarm", "relic_sun_vault": "solar",
}

const EXTRA_DRAWBACK_RELICS: Array[Dictionary] = [
	{"id": "relic_no_retreat", "name": "背水一战", "category": "drawback", "desc": "初阳+180，伤害+22% ｜ 代价：铲除触发全卡3.5s冷却、阳光铲失效且手套CD翻倍", "rarity": "legend", "accent": Color(1.0, 0.40, 0.24), "icon_path": "res://assets/ui/shovel.png", "stat_mods": {"damage_pct": 0.22}, "sun_bonus": 180},
	{"id": "relic_scorch_edge", "name": "焦土契约", "category": "drawback", "desc": "产阳+40%，初阳+140 ｜ 代价：最右 2 列永久禁种", "rarity": "legend", "accent": Color(1.0, 0.56, 0.20), "icon_path": "res://assets/ui/sun_bank.png", "stat_mods": {"sun_efficiency": 0.40}, "sun_bonus": 140, "scorch_right_cols": 2},
	{"id": "relic_fixed_roster", "name": "精兵简政", "category": "drawback", "desc": "卡槽上限+2，全卡CD-25% ｜ 代价：战后不再提供免费植物3选1", "rarity": "legend", "accent": Color(0.56, 0.84, 1.0), "icon_path": "res://assets/ui/icon_upgrade.png", "slot_bonus": 2, "no_battle_plant_draft": true},
	{"id": "relic_dark_harvest", "name": "禁忌丰收", "category": "drawback", "desc": "攻速+18%，初阳+60 ｜ 代价：永久无自然天降阳光", "rarity": "legend", "accent": Color(0.84, 0.52, 1.0), "icon_path": "res://assets/ui/ui_weather.png", "stat_mods": {"attack_speed_pct": 0.18}, "sun_bonus": 60, "forced_night": true},
	{"id": "relic_black_market_seal", "name": "黑市密令", "category": "drawback", "desc": "立即+120G，商店全品永久75折 ｜ 代价：商店禁刷新且精英掉金-20%", "rarity": "legend", "accent": Color(1.0, 0.84, 0.28), "icon_path": "res://assets/ui/moneybag.png", "gold_bonus": 120, "shop_discount_seal": 0.75, "disable_shop_reroll": true},
]


static func all_relics(base_catalog: Array) -> Array:
	var out: Array = base_catalog.duplicate()
	for er: Dictionary in EXTRA_DRAWBACK_RELICS:
		out.append(er)
	return out


static func find_extra(relic_id: String) -> Dictionary:
	for er: Dictionary in EXTRA_DRAWBACK_RELICS:
		if str(er["id"]) == relic_id:
			return er.duplicate(true)
	return {}


static func apply_extra_flags(rd: Node, relic: Dictionary) -> void:
	if rd == null or relic.is_empty():
		return
	if relic.has("scorch_right_cols"):
		RunModifierHelper.set_mod(rd, "scorch_right_cols", int(relic["scorch_right_cols"]))
	if bool(relic.get("no_battle_plant_draft", false)):
		RunModifierHelper.set_mod(rd, "no_battle_plant_draft", true)
	if bool(relic.get("disable_shop_reroll", false)):
		RunModifierHelper.set_mod(rd, "disable_shop_reroll", true)
	if relic.has("shop_discount_seal"):
		RunModifierHelper.set_mod(rd, "shop_price_mult", RunModifierHelper.get_shop_price_mult(rd) * float(relic["shop_discount_seal"]))


static func roll(catalog: Array, owned: Array, count: int, rng: RandomNumberGenerator, rd: Node) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var drawbacks: Array[Dictionary] = []
	var mechanisms: Array[Dictionary] = []
	var general: Array[Dictionary] = []
	for src: Dictionary in catalog:
		if str(src["id"]) in owned or not UnlockService.is_relic_unlocked(str(src["id"])):
			continue
		var relic: Dictionary = src.duplicate(true)
		pool.append(relic)
		if str(relic.get("category", "")) == "drawback":
			drawbacks.append(relic)
		elif ROUTES.has(str(relic["id"])):
			mechanisms.append(relic)
		else:
			general.append(relic)
	if pool.size() < count:
		for src: Dictionary in catalog:
			if str(src["id"]) in owned:
				pool.append(src.duplicate(true))
	var out: Array[Dictionary] = []
	if count >= 3:
		RunRngService.shuffle_array(drawbacks, rng)
		RunRngService.shuffle_array(general, rng)
		if not drawbacks.is_empty():
			out.append(drawbacks[0])
		if not mechanisms.is_empty():
			var primary: String = str(BuildArchetypeService.detect_archetype(rd)["primary_id"]) if rd != null else ""
			out.append(pick_mechanism(mechanisms, primary, rng))
		if not general.is_empty():
			out.append(general[0])
	RunRngService.shuffle_array(pool, rng)
	for relic: Dictionary in pool:
		if out.size() >= count:
			break
		var found: bool = false
		for chosen: Dictionary in out:
			if chosen["id"] == relic["id"]:
				found = true
				break
		if not found:
			out.append(relic)
	RunRngService.shuffle_array(out, rng)
	return out


static func pick_mechanism(pool: Array[Dictionary], primary: String, rng: RandomNumberGenerator) -> Dictionary:
	var groups: Dictionary = {}
	for relic: Dictionary in pool:
		var route: String = str(ROUTES[str(relic["id"])])
		if not groups.has(route):
			groups[route] = []
		(groups[route] as Array).append(relic)
	var total: float = 0.0
	for route: String in groups:
		total += 2.5 if route == primary else 1.0
	var ticket: float = rng.randf() * total
	var picked_route: String = str(groups.keys().back())
	for route: String in groups:
		ticket -= 2.5 if route == primary else 1.0
		if ticket < 0.0:
			picked_route = route
			break
	var candidates: Array = groups[picked_route]
	return (candidates[rng.randi_range(0, candidates.size() - 1)] as Dictionary).duplicate(true)
