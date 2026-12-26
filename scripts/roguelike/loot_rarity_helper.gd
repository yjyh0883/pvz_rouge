extends RefCounted
class_name LootRarityHelper



const PITY_KEY: = "plant_rarity_pity"
const PITY_STEP: = 0.03
const PITY_CAP: = 0.3
const PLANT_TIERS: Array[String] = ["common", "rare", "epic", "legend"]
const ITEM_TIERS: Array[String] = ["common", "rare", "epic", "legend"]


static func get_plant_pity(rd: Node) -> float:
	if rd == null:
		return 0.0
	return clampf(float(RunModifierHelper.get_mods(rd).get(PITY_KEY, 0.0)), 0.0, PITY_CAP)


static func record_plant_loot_pity(rd: Node, offered_rarities: Array[String], wave: int) -> void :
	if rd == null or wave < 4:
		return
	if ("epic" in offered_rarities) or ("legend" in offered_rarities):
		RunModifierHelper.set_mod(rd, PITY_KEY, 0.0)
	else:
		RunModifierHelper.set_mod(rd, PITY_KEY, minf(PITY_CAP, get_plant_pity(rd) + PITY_STEP))


static func get_plant_rarity_weights(wave: int, is_elite: bool, pity: float = 0.0, has_upgrade_base: bool = false) -> Dictionary:
	var w: = {"common": 0.28, "rare": 0.38, "epic": 0.25, "legend": 0.09}
	if wave <= 3:
		w = {"common": 0.72, "rare": 0.28, "epic": 0.05 if is_elite else 0.0, "legend": 0.0}
	elif wave <= 7:
		w = {"common": 0.56, "rare": 0.34, "epic": 0.1, "legend": 0.03 if has_upgrade_base else 0.0}
	elif wave <= 14:
		w = {"common": 0.4, "rare": 0.38, "epic": 0.18, "legend": 0.04}
	if is_elite and wave >= 4:
		w["epic"] = float(w["epic"]) * 1.6
		w["legend"] = float(w["legend"]) * 1.6
	if wave >= 4 and pity > 0.0:
		if float(w["legend"]) > 0.0:
			w["epic"] = float(w["epic"]) + pity * 0.8
			w["legend"] = float(w["legend"]) + pity * 0.2
		else:
			w["epic"] = float(w["epic"]) + pity
		w["common"] = maxf(0.05, float(w["common"]) - pity)
	return w


static func get_plant_tier2_chance(wave: int, is_elite: bool) -> float:
	if wave <= 3:
		return 0.0
	if wave <= 7:
		return 0.08
	if wave <= 14:
		return 0.3 if is_elite else 0.18
	return 0.42 if is_elite else 0.28


static func get_item_rarity_weights(wave: int, is_elite: bool) -> Dictionary:
	var w: = {"common": 0.28, "rare": 0.42, "epic": 0.22, "legend": 0.08}
	if wave <= 2:
		w = {"common": 1.0, "rare": 0.0, "epic": 0.0, "legend": 0.0}
	elif wave <= 4:
		w = {"common": 0.65, "rare": 0.35, "epic": 0.0, "legend": 0.0}
	elif wave <= 7:
		w = {"common": 0.45, "rare": 0.4, "epic": 0.15, "legend": 0.0}
	elif wave <= 10:
		w = {"common": 0.42, "rare": 0.38, "epic": 0.14, "legend": 0.06}
	if is_elite:
		if wave >= 3:
			w["rare"] = float(w["rare"]) + 0.1
			w["common"] = maxf(0.1, float(w["common"]) - 0.1)
		if wave >= 5:
			w["epic"] = float(w["epic"]) + 0.1
			w["common"] = maxf(0.1, float(w["common"]) - 0.1)
		if wave >= 8:
			w["legend"] = float(w["legend"]) + 0.04
	return w


static func is_plant_eligible_for_wave(pd: PlantData, wave: int, owned_tiers: Dictionary) -> bool:
	if pd == null:
		return false
	var r: = StarterShopService.get_plant_rarity(pd)
	if r == "legend" and wave <= 3:
		return false
	if pd.upgrade_from != "" and not owned_tiers.has(pd.upgrade_from):
		return false
	return true


static func has_upgrade_base_in_run(rd: Node, pd: PlantData) -> bool:
	if pd == null or pd.upgrade_from == "" or rd == null:
		return pd == null or pd.upgrade_from == ""
	var deck: Variant = rd.get("deck")
	if deck is Array:
		for sv in (deck as Array):
			if sv is Dictionary and str((sv as Dictionary).get("plant_id", "")) == pd.upgrade_from:
				return true
	return false


static func _pick_bucketed(buckets: Dictionary, tier_order: Array[String], tier_weights: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var active: Array[String] = []
	var total_tw: = 0.0
	for t: String in tier_order:
		var arr: Array = buckets.get(t, []) as Array
		var tw: = float(tier_weights.get(t, 0.0))
		if not arr.is_empty() and tw > 0.0:
			active.append(t)
			total_tw += tw
	var chosen_t: = ""
	if not active.is_empty():
		var roll_t: = rng.randf() * total_tw
		var acc_t: = 0.0
		chosen_t = active[active.size() - 1]
		for t: String in active:
			acc_t += float(tier_weights.get(t, 0.0))
			if roll_t <= acc_t:
				chosen_t = t
				break
	else:
		for t: String in tier_order:
			if not (buckets.get(t, []) as Array).is_empty():
				chosen_t = t
				break
	if chosen_t == "":
		return null
	var chosen_arr: Array = buckets[chosen_t] as Array
	var sum_w: = 0.0
	for entry_v in chosen_arr:
		sum_w += float((entry_v as Dictionary)["w"])
	var roll_e: = rng.randf() * sum_w
	var acc_e: = 0.0
	var picked: Variant = (chosen_arr[chosen_arr.size() - 1] as Dictionary)["item"]
	for entry_v in chosen_arr:
		var ed: = entry_v as Dictionary
		acc_e += float(ed["w"])
		if roll_e <= acc_e:
			picked = ed["item"]
			break
	return picked


static func pick_weighted_plant(cands: Array[PlantData], owned_tiers: Dictionary, core_plants: Array, wave: int, is_elite: bool, pity: float, rng: RandomNumberGenerator, rd: Node = null, use_usage_weight: bool = false, upcoming_tags: Array = []) -> PlantData:
	var has_base: = false
	var buckets: Dictionary = {}
	for pd in cands:
		if not is_plant_eligible_for_wave(pd, wave, owned_tiers):
			continue
		var r: = StarterShopService.get_plant_rarity(pd)
		if r == "legend" and pd.upgrade_from != "" and owned_tiers.has(pd.upgrade_from):
			has_base = true
		var w: = 1.0
		if use_usage_weight:
			w = (1.45 if (pd.plant_id in core_plants) else (1.3 if owned_tiers.has(pd.plant_id) else 1.0)) * PlantUsageTracker.get_plant_weight_mult(rd, pd.plant_id)
		else:
			w = 1.45 if (pd.plant_id in core_plants) else (1.75 if (pd.upgrade_from != "" and owned_tiers.has(pd.upgrade_from)) else (1.25 if owned_tiers.has(pd.plant_id) else 1.0))
		if not upcoming_tags.is_empty():
			w *= SeasonMapDirector.get_upcoming_carrier_boost_mult(pd.plant_id, upcoming_tags)
		w *= SecretSeedService.get_plant_weight_mult(rd, pd.plant_id)
		if not buckets.has(r):
			buckets[r] = []
		(buckets[r] as Array).append({"item": pd, "w": w})
	return _pick_bucketed(buckets, PLANT_TIERS, get_plant_rarity_weights(wave, is_elite, pity, has_base), rng) as PlantData


static func pick_weighted_item(cands: Array[ItemData], owned_items: Array, core_items: Array, wave: int, is_elite: bool, rng: RandomNumberGenerator, owned_mult: float = 0.35, upcoming_tags: Array = [], near_synergy_tags: Array = []) -> ItemData:
	var buckets: Dictionary = {}
	for it in cands:
		if it == null:
			continue
		var r: = it.rarity if (it.rarity in ITEM_TIERS) else "common"
		var owned: = it.item_id in owned_items
		var w: = ShopWeightHelper.get_item_weight(it, owned, it.item_id in core_items, owned_mult, upcoming_tags, near_synergy_tags) * SecretSeedService.get_item_weight_mult(null, it)
		if not buckets.has(r):
			buckets[r] = []
		(buckets[r] as Array).append({"item": it, "w": w})
	return _pick_bucketed(buckets, ITEM_TIERS, get_item_rarity_weights(wave, is_elite), rng) as ItemData
