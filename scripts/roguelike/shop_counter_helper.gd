extends RefCounted
class_name ShopCounterHelper

## 防死局对策筛选器：高危硬机制缺口优先于普通环境提示，且有对策后恢复正常随机
## 注意：零静态 Autoload 引用，兼容 tools/validate_data.gd 独立编译边界

const CRITICAL_COUNTER_TAGS: Array[String] = [
	"flying", "digger", "fog", "ice_vehicle", "siege", "aquatic", "web_control",
]

const PREF_PLANTS: Dictionary = {
	"fog": ["plantern", "blover", "torchwood", "fume_shroom", "gloom_shroom", "cactus"],
	"rain": ["lily_pad", "cattail", "sea_shroom", "umbrella_leaf"],
	"thunder": ["magnet_shroom", "plantern", "lily_pad"],
	"hail": ["umbrella_leaf", "flower_pot", "pumpkin", "wallnut"],
	"heat": ["umbrella_leaf", "flower_pot", "sunflower"],
	"ice": ["jalapeno", "flower_pot", "torchwood", "snow_pea", "winter_melon"],
	"pool": ["lily_pad", "cattail", "sea_shroom", "threepeater", "tangle_kelp"],
	"roof": ["flower_pot", "cabbage_pult", "kernel_pult", "melon_pult", "winter_melon"],
	"night": ["sun_shroom", "puff_shroom", "sea_shroom", "plantern", "gloom_shroom"],
}

const OWNED_COUNTER_PLANTS: Dictionary = {
	"flying": ["blover", "cattail", "starfruit", "cactus"],
	"digger": ["fume_shroom", "gloom_shroom", "starfruit", "magnet_shroom", "potato_mine", "spikeweed"],
	"fog": ["plantern", "blover", "torchwood", "fume_shroom", "gloom_shroom", "cattail", "cactus"],
	"ice_vehicle": ["spikeweed", "spikerock", "jalapeno", "squash", "cherry_bomb"],
	"siege": ["umbrella_leaf", "spikeweed", "spikerock", "squash", "cherry_bomb", "jalapeno"],
	"aquatic": ["cattail", "lily_pad", "sea_shroom", "tangle_kelp", "threepeater", "tall_nut"],
	"web_control": ["tall_nut", "fume_shroom", "gloom_shroom", "cherry_bomb", "jalapeno"],
	"metal": ["magnet_shroom", "fume_shroom", "gloom_shroom", "spikeweed", "spikerock"],
	"rush": ["tall_nut", "snow_pea", "winter_melon", "potato_mine", "squash"],
	"summon": ["fume_shroom", "gloom_shroom", "cherry_bomb", "jalapeno", "ice_shroom"],
	"giant_siege": ["cherry_bomb", "jalapeno", "doom_shroom", "squash", "snow_pea", "winter_melon", "cob_cannon"],
	"chaos": ["ice_shroom", "snow_pea", "winter_melon", "cherry_bomb", "squash"],
	"pool": ["lily_pad", "cattail", "sea_shroom", "tangle_kelp"],
	"roof": ["flower_pot"],
	"rain": ["lily_pad", "cattail", "sea_shroom", "umbrella_leaf"],
	"thunder": ["magnet_shroom", "plantern", "lily_pad"],
	"hail": ["umbrella_leaf", "pumpkin"],
	"heat": ["umbrella_leaf", "flower_pot"],
	"ice": ["jalapeno", "torchwood", "snow_pea", "winter_melon", "spikeweed"],
	"night": ["sun_shroom", "puff_shroom", "sea_shroom", "plantern", "gloom_shroom"],
}

const OWNED_COUNTER_ITEMS: Dictionary = {
	"flying": ["newton_gravity_apple"],
}

const LABEL_MAP: Dictionary = {
	"fog": "★ 破雾对策", "rain": "★ 治涝水生", "thunder": "★ 引雷对策",
	"hail": "★ 防雹护伞", "heat": "★ 隔热遮阴", "ice": "★ 融冰对策",
	"pool": "★ 运河水生", "roof": "★ 屋顶高地", "night": "★ 夜战对策",
}


static func _get_counter_plant_ids(tag: String) -> Array:
	if PREF_PLANTS.has(tag):
		return PREF_PLANTS[tag] as Array
	if BiomeEnvCatalog.COUNTER_PREF.has(tag):
		return BiomeEnvCatalog.COUNTER_PREF[tag] as Array
	return EncounterSquadCatalog.MECHANIC_COUNTERS.get(tag, []) as Array


static func _get_counter_label(tag: String) -> String:
	if LABEL_MAP.has(tag):
		return str(LABEL_MAP[tag])
	if BiomeEnvCatalog.COUNTER_LABELS.has(tag):
		return str(BiomeEnvCatalog.COUNTER_LABELS[tag])
	return str(EncounterSquadCatalog.MECHANIC_LABELS.get(tag, "★ 环境对策"))


static func has_counter_for_tag(deck: Array, owned_items: Array, tag: String) -> bool:
	var owned_pids: Dictionary = {}
	for i: int in range(deck.size()):
		var eff: Dictionary = PlantGrowthService.resolve_slot_effective(deck, i)
		var pid: String = str(eff.get("plant_id", ""))
		if pid != "":
			owned_pids[pid] = true
	var p_list: Array = OWNED_COUNTER_PLANTS.get(tag, _get_counter_plant_ids(tag)) as Array
	for pv: Variant in p_list:
		if owned_pids.has(str(pv)):
			return true
	var extra_items: Array = OWNED_COUNTER_ITEMS.get(tag, []) as Array
	for iv: Variant in extra_items:
		if str(iv) in owned_items:
			return true
	var w_items: Array = WeatherTrinketHelper.get_counter_item_ids(tag)
	for wv: Variant in w_items:
		if str(wv) in owned_items:
			return true
	return false


static func collect_missing_counter_tags(rd: Node, from_node: MapNode, max_depth: int = 3) -> Dictionary:
	var all_upcoming: Array = MapGenerator.get_upcoming_counter_tags(from_node, max_depth) if from_node != null else []
	var missing_critical: Array[String] = []
	var missing_other: Array[String] = []
	var deck: Array = (rd.get("deck") as Array) if (rd != null and rd.get("deck") is Array) else []
	var owned_items: Array = (rd.get("owned_items") as Array) if (rd != null and rd.get("owned_items") is Array) else []
	for tv: Variant in all_upcoming:
		var tg: String = str(tv)
		if tg == "" or has_counter_for_tag(deck, owned_items, tg):
			continue
		if tg in CRITICAL_COUNTER_TAGS:
			missing_critical.append(tg)
		else:
			missing_other.append(tg)
	return {
		"missing_critical": missing_critical,
		"missing_other": missing_other,
		"all_upcoming": all_upcoming,
	}


static func collect_missing_for_single_node(deck: Array, owned_items: Array, node: MapNode) -> Array[String]:
	var out: Array[String] = []
	if node == null or not node.is_combat_node():
		return out
	var tags: Array[String] = []
	var hid: String = str(node.env_hazard.get("id", "clear"))
	var fc: String = str(node.env_hazard.get("forecast_short", ""))
	if hid in ["fog", "light_fog", "fog_lightning", "haze_fog", "dense_fog"] or "雾" in fc:
		tags.append("fog")
	for mt_v: Variant in (node.wave_mod.get("mechanic_tags", []) as Array):
		var mt: String = str(mt_v)
		if mt in CRITICAL_COUNTER_TAGS and not (mt in tags):
			tags.append(mt)
	for zp_v: Variant in node.zombie_preview:
		var hm: String = SquadPoolExtended.get_hard_mechanic(str((zp_v as Dictionary).get("id", "")), EncounterSquadCatalog.HARD_MECHANIC_OF)
		if hm in CRITICAL_COUNTER_TAGS and not (hm in tags):
			tags.append(hm)
	for tg: String in tags:
		if not has_counter_for_tag(deck, owned_items, tg):
			out.append(tg)
	return out


static func pick_counter_offer(
	rd: Node,
	wave: int,
	plants: Array,
	owned_tiers: Dictionary,
	discount_mult: float,
	items: Array,
	owned_items: Array,
	rng: RandomNumberGenerator,
	build_plant_fn: Callable,
	build_item_fn: Callable
) -> Dictionary:
	if rd == null:
		return {}
	var cur_node: MapNode = rd.call("get_current_map_node") as MapNode if rd.has_method("get_current_map_node") else null
	var info: Dictionary = collect_missing_counter_tags(rd, cur_node, 3)
	var all_upcoming: Array = info["all_upcoming"] as Array
	if all_upcoming.is_empty():
		return {}
	var missing_critical: Array[String] = info["missing_critical"] as Array[String]
	var missing_other: Array[String] = info["missing_other"] as Array[String]
	var use_r: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "shop_counter", wave)

	if missing_critical.is_empty():
		var end_cp: Dictionary = EndingBiomeRules.get_counter_plants_for_act(int(rd.get("current_act")), rd)
		if not end_cp.is_empty() and use_r.randf() < 0.5:
			var ecands: Array[PlantData] = []
			for item_e: Variant in plants:
				if item_e is PlantData:
					var epd: PlantData = item_e as PlantData
					if epd.plant_id in (end_cp["plants"] as Array) and int(owned_tiers.get(epd.plant_id, 0)) < PlantGrowthService.MAX_TIER and LootRarityHelper.is_plant_eligible_for_wave(epd, wave, owned_tiers):
						ecands.append(epd)
			if not ecands.is_empty():
				var epick: PlantData = ecands[use_r.randi() % ecands.size()]
				var estar: int = 2 if use_r.randf() < LootRarityHelper.get_plant_tier2_chance(wave, false) else 1
				return build_plant_fn.call(epick, estar, wave, discount_mult, str(end_cp["label"])) as Dictionary

	if missing_critical.is_empty() and missing_other.is_empty():
		return {}

	var is_urgent: bool = not missing_critical.is_empty()
	var pick_pool: Array[String] = missing_critical if is_urgent else missing_other
	var chosen_tag: String = pick_pool[use_r.randi() % pick_pool.size()]
	if not is_urgent and wave >= 2 and not items.is_empty() and use_r.randf() < 0.35 and not EncounterSquadCatalog.MECHANIC_COUNTERS.has(chosen_tag):
		var wish_ids: Array = WeatherTrinketHelper.get_counter_item_ids(chosen_tag)
		for it_v: Variant in items:
			var it: ItemData = it_v as ItemData
			if it != null and it.item_id in wish_ids and not (it.item_id in owned_items):
				return build_item_fn.call(it, wave, discount_mult, "★ 气象对策") as Dictionary

	var target_ids: Array = _get_counter_plant_ids(chosen_tag)
	var cands: Array[PlantData] = []
	var fallback_high: Array[PlantData] = []
	for item: Variant in plants:
		if item is PlantData:
			var pd: PlantData = item as PlantData
			if pd.plant_id in target_ids and int(owned_tiers.get(pd.plant_id, 0)) < PlantGrowthService.MAX_TIER and LootRarityHelper.is_plant_eligible_for_wave(pd, wave, owned_tiers):
				if wave <= 3 and StarterShopService.get_plant_rarity(pd) in ["epic", "legend"]:
					fallback_high.append(pd)
				else:
					cands.append(pd)
	if cands.is_empty() and is_urgent:
		cands = fallback_high
	if cands.is_empty():
		return {}

	var chosen_pd: PlantData = _pick_affordable_plant(cands, rd, wave, discount_mult, use_r)
	var star: int = 2 if (not is_urgent and use_r.randf() < LootRarityHelper.get_plant_tier2_chance(wave, false)) else 1
	var offer: Dictionary = build_plant_fn.call(chosen_pd, star, wave, discount_mult, _get_counter_label(chosen_tag)) as Dictionary
	offer["urgent_counter"] = is_urgent
	return offer


static func _pick_affordable_plant(cands: Array[PlantData], rd: Node, wave: int, discount_mult: float, rng: RandomNumberGenerator) -> PlantData:
	var gold: int = int(rd.get("gold")) if (rd != null and rd.get("gold") != null) else 0
	if gold <= 0 or cands.size() <= 1:
		return cands[rng.randi() % cands.size()]
	var affordable: Array[PlantData] = []
	var cheapest: PlantData = cands[0]
	var cheapest_p: int = EconomyService.get_plant_offer_price(cheapest, 1, wave, discount_mult)
	for pd: PlantData in cands:
		var p: int = EconomyService.get_plant_offer_price(pd, 1, wave, discount_mult)
		if p <= gold:
			affordable.append(pd)
		if p < cheapest_p:
			cheapest = pd
			cheapest_p = p
	if not affordable.is_empty():
		return affordable[rng.randi() % affordable.size()]
	return cheapest


static func filter_post_battle_counter_pool(rd: Node, use_pool: Array[PlantData], max_depth: int = 2) -> Array[PlantData]:
	if rd == null or use_pool.is_empty():
		return []
	var cur_node: MapNode = rd.call("get_current_map_node") as MapNode if rd.has_method("get_current_map_node") else null
	var missing_critical: Array[String] = collect_missing_counter_tags(rd, cur_node, max_depth)["missing_critical"] as Array[String]
	if missing_critical.is_empty():
		return []
	var wanted: Dictionary = {}
	for tg: String in missing_critical:
		for pv: Variant in _get_counter_plant_ids(tg):
			wanted[str(pv)] = true
	var out: Array[PlantData] = []
	for pd: PlantData in use_pool:
		if pd != null and wanted.has(pd.plant_id):
			out.append(pd)
	return out
