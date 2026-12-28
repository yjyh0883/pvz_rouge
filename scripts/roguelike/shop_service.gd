extends RefCounted
class_name ShopService



const WAVE_MODS: = ShopCatalog.WAVE_MODS
const LEVEL_UP_POOL: = ShopCatalog.LEVEL_UP_POOL


static func roll_wave_mod(wave: int, _theme_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if wave == 1:
		return WAVE_MODS[0].duplicate()
	if wave == 5:
		return {"id": "elite", "name": "精英围城", "desc": "第5波精英大潮，高额脑细胞回报", "count_mult": 1.45, "exp_mult": 1.45, "speed_mult": 1.08}
	if wave >= RunData.max_waves:
		return {"id": "boss", "name": "终极尸潮", "desc": "最终决战，守住防线即可通关", "count_mult": 1.7, "exp_mult": 1.85, "speed_mult": 1.12}
	var r: = rng if rng != null else RunRngService.next_for_run(null, "wave_mod", wave)
	return (WAVE_MODS[r.randi() % WAVE_MODS.size()] as Dictionary).duplicate()


static func get_reroll_cost(reroll_count: int, _wave: int = 1) -> int:
	return EconomyService.get_reroll_cost(reroll_count)


static func roll_shop_offers(wave: int, theme_id: String, count: int = 4, discount_mult: float = 1.0, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var theme: = DataRegistry.get_theme(theme_id)
	var tags: Array[String] = theme.plant_pool_tags if theme != null else ["common"]
	var plants: = DataRegistry.query_plants_by_tags(tags)
	var items: = DataRegistry.query_items_by_tags(tags)
	if plants.is_empty():
		plants = DataRegistry.query_plants_by_tags(["common"])
	if items.is_empty():
		items = DataRegistry.get_all_items()
	var loop: = Engine.get_main_loop() as SceneTree
	var rd: = loop.root.get_node_or_null("RunData") if loop else null
	var up_tags: Array = MapGenerator.get_upcoming_counter_tags(rd.call("get_current_map_node") as MapNode, 3) if (rd != null and rd.has_method("get_current_map_node")) else []
	var is_pool: = TravelRunService.is_active(rd) and str(TravelRunService.get_state(rd).get("scene_id", "")) in ["pool_canal", "moonlit_pool"]
	var sea_ok: = ItemRelicBonusHelper.is_sea_shroom_offer_allowed(rd, theme_id, up_tags, is_pool)
	var allowed_plants: Array[PlantData] = []
	for pv in plants:
		var pd: = pv as PlantData
		if pd != null and not BrainTraitService.is_plant_banned(rd, pd) and UnlockService.is_plant_unlocked(pd.plant_id) and ((pd.plant_id != "sea_shroom" and pd.plant_id != "tangle_kelp") or sea_ok):
			allowed_plants.append(pd)
	if allowed_plants.is_empty():
		for pv_f in DataRegistry.query_plants_by_tags(["common"]):
			if pv_f is PlantData: allowed_plants.append(pv_f as PlantData)
	plants = allowed_plants
	var cur_slots: = int(rd.get("card_slots")) if rd else LoadoutService.BASE_CARD_SLOTS
	var owned_items: Array = (rd.get("owned_items") as Array) if (rd != null and rd.get("owned_items") is Array) else []
	var filtered_items: Array[ItemData] = []
	for it_v in items:
		var it: ItemData = it_v
		if it.slot_bonus > 0 and cur_slots >= RunMetaHelper.get_card_slot_cap(rd):
			continue
		if not PostBattleLootHelper.can_offer_item(it, owned_items) or not UnlockService.is_item_unlocked(it.item_id) or not ItemPoolPolicy.can_offer_in_shop(it.item_id): continue
		if it.rarity == "common" or (it.rarity == "rare" and wave >= 3) or (it.rarity == "epic" and wave >= 5) or (it.rarity == "legend" and wave >= 8):
			filtered_items.append(it)
	var vitality_fallback: bool = false
	if filtered_items.is_empty():
		filtered_items = VitalityItemEffects.collect_fallback_items(DataRegistry.get_all_items())
		vitality_fallback = not filtered_items.is_empty()
	items = filtered_items

	var owned_tiers: Dictionary = {}
	if rd != null and rd.get("deck") is Array:
		for s in (rd.get("deck") as Array):
			owned_tiers[str((s as Dictionary).get("plant_id", ""))] = int((s as Dictionary).get("star", 1))
	var arch_det: = BuildArchetypeService.detect_archetype(rd)
	var core_plants: Array = arch_det.get("core_plants", [])
	var core_items: Array = arch_det.get("core_items", [])

	var r: = rng if rng != null else RunRngService.next_for_run(rd, "shop", wave)
	var pity: = LootRarityHelper.get_plant_pity(rd)
	var near_syn_tags: Array[String] = ShopWeightHelper.collect_near_synergy_tags(rd.get("deck") as Array, owned_items) if (rd != null and rd.get("deck") is Array) else []
	var offers: Array[Dictionary] = []
	var offered_plants: Dictionary = {}
	var offered_items: Dictionary = {}
	var sim_owned: Array = owned_items.duplicate()
	var has_item_slot0: bool = false
	var counter_pick: = _pick_counter_plant_offer(wave, plants, owned_tiers, discount_mult, items, owned_items, r)
	if rd != null and bool(RunModifierHelper.get_mods(rd).get("coronation_rare_guaranteed", false)):
		var pow_it: = BossCurseService.roll_unowned_power_item(rd, r)
		if pow_it != null:
			RunModifierHelper.set_mod(rd, "coronation_rare_guaranteed", false)
			counter_pick = _build_item_offer(pow_it, wave, discount_mult, "加冕稀世")
	if str(counter_pick.get("counter_tag", "")) != "加冕稀世" and rd != null and bool(RunModifierHelper.get_mods(rd).get("f12_core_item_guaranteed", false)):
		for cid_v in core_items:
			var core_it: ItemData = DataRegistry.get_item(str(cid_v))
			if core_it != null and PostBattleLootHelper.can_offer_item(core_it, owned_items) and UnlockService.is_item_unlocked(core_it.item_id):
				RunModifierHelper.set_mod(rd, "f12_core_item_guaranteed", false)
				counter_pick = _build_item_offer(core_it, wave, discount_mult * 0.65, "流派保底")
				break
	if counter_pick.is_empty():
		counter_pick = _pick_archetype_starter_offer(plants, items, core_plants, core_items, owned_tiers, owned_items, wave, discount_mult)
	if counter_pick.is_empty() and wave <= 2:
		counter_pick = _pick_early_defense_offer(plants, wave, owned_tiers, discount_mult)
	for i in range(count):
		if i == 0 and not counter_pick.is_empty():
			offers.append(counter_pick)
			if str(counter_pick.get("kind", "")) == "plant": offered_plants[str(counter_pick.get("plant_id", ""))] = true
			elif str(counter_pick.get("kind", "")) == "item":
				sim_owned.append(str(counter_pick.get("item_id", "")))
				offered_items[str(counter_pick.get("item_id", ""))] = true
				has_item_slot0 = true
			continue
		var force_item: bool = (count >= 3 and i == 2 and not items.is_empty() and not has_item_slot0)
		var pick_plant: bool = false if force_item else ((i < 2) or items.is_empty() or (r.randf() < 0.55))
		var pd: PlantData = _pick_weighted_plant(plants, wave, owned_tiers, offered_plants, core_plants, r, pity, up_tags) if (pick_plant and plants.size() > 0) else null
		var it: ItemData = _pick_weighted_item(items, core_items, sim_owned, wave, r, up_tags, near_syn_tags, vitality_fallback, offered_items) if (pd == null and items.size() > 0) else null
		if pd == null and it == null and not pick_plant and plants.size() > 0:
			pd = _pick_weighted_plant(plants, wave, owned_tiers, offered_plants, core_plants, r, pity, up_tags)
		if pd != null:
			offered_plants[pd.plant_id] = true
			var star: = 2 if r.randf() < LootRarityHelper.get_plant_tier2_chance(wave, false) else 1
			offers.append(_build_plant_offer(pd, star, wave, discount_mult, "流派核心" if (pd.plant_id in core_plants) else ""))
		elif it != null:
			sim_owned.append(it.item_id); offered_items[it.item_id] = true; offers.append(_build_item_offer(it, wave, discount_mult, "流派核心" if (it.item_id in core_items) else ""))
	return offers


static func _pick_weighted_plant(plants: Array, wave: int, owned_tiers: Dictionary, offered_plants: Dictionary, core_plants: Array = [], rng: RandomNumberGenerator = null, pity: float = 0.0, upcoming_tags: Array = []) -> PlantData:
	var cands: Array[PlantData] = []
	for p_v in plants:
		var pd: = p_v as PlantData
		if pd == null or offered_plants.has(pd.plant_id) or (wave <= 1 and pd.plant_id == "imitater") or int(owned_tiers.get(pd.plant_id, 0)) >= PlantGrowthService.MAX_TIER:
			continue
		cands.append(pd)
	if cands.is_empty(): return null
	var use_r: = rng
	if use_r == null: use_r = RandomNumberGenerator.new();use_r.randomize()
	return LootRarityHelper.pick_weighted_plant(cands, owned_tiers, core_plants, wave, false, pity, use_r, null, false, upcoming_tags)


static func _pick_weighted_item(items: Array, core_items: Array, owned_items: Array, wave: int = 1, rng: RandomNumberGenerator = null, upcoming_tags: Array = [], near_synergy_tags: Array = [], allow_repeat: bool = false, offered_ids: Dictionary = {}) -> ItemData:
	var cands: Array[ItemData] = []
	for it_v in items:
		var it: = it_v as ItemData
		if it != null and not offered_ids.has(it.item_id) and PostBattleLootHelper.can_offer_item(it, owned_items, allow_repeat):
			cands.append(it)
	if cands.is_empty(): return null
	var use_r: = rng
	if use_r == null: use_r = RandomNumberGenerator.new();use_r.randomize()
	return LootRarityHelper.pick_weighted_item(cands, owned_items, core_items, wave, false, use_r, 0.35, upcoming_tags, near_synergy_tags)


static func _pick_archetype_starter_offer(plants: Array, items: Array, core_plants: Array, core_items: Array, owned_tiers: Dictionary, owned_items: Array, wave: int, discount_mult: float) -> Dictionary:
	if wave > 2: return {}
	for pid in core_plants:
		if not owned_tiers.has(str(pid)):
			for p_v in plants:
				var pd: = p_v as PlantData
				if pd != null and pd.plant_id == str(pid) and not (StarterShopService.get_plant_rarity(pd) in ["epic", "legend"]):
					return _build_plant_offer(pd, 1, wave, discount_mult, "流派核心")
	for iid in core_items:
		if not (str(iid) in owned_items):
			for it_v in items:
				if it_v is ItemData and (it_v as ItemData).item_id == str(iid):
					return _build_item_offer(it_v as ItemData, wave, discount_mult, "流派核心")
	return {}


static func _build_plant_offer(pd: PlantData, star: int, wave: int, discount_mult: float = 1.0, counter_tag: String = "") -> Dictionary:
	var price: = EconomyService.get_plant_offer_price(pd, star, wave, discount_mult)
	var orig: = EconomyService.get_plant_offer_price(pd, star, wave, 1.0)
	var d: = {
		"kind": "plant", "plant_id": pd.plant_id, "star": star, "rarity": StarterShopService.get_plant_rarity(pd), 
		"exp_gain": PlantGrowthService.get_card_exp_value(star), "price": price, "orig_price": orig, 
		"name": "%s (%s)" % [pd.plant_name, StatPipeline.get_star_text(star)], 
		"desc": _format_plant_shop_desc(pd), 
		"locked": false, 
		"sold": false, 
	}
	if counter_tag != "":
		d["counter_tag"] = counter_tag
	return d


static func _build_item_offer(it: ItemData, wave: int, discount_mult: float = 1.0, counter_tag: String = "") -> Dictionary:
	var tag_prefix: = ""
	for st in it.synergy_tags:
		tag_prefix += "[%s]" % str(StatPipeline.TAG_NAMES.get(st, st))
	var full_desc: = ("%s · %s" % [tag_prefix, it.description]) if tag_prefix != "" else it.description
	var price: = EconomyService.get_item_offer_price(it, wave, discount_mult)
	var orig: = EconomyService.get_item_offer_price(it, wave, 1.0)
	var d: = {
		"kind": "item", "item_id": it.item_id, "price": price, "orig_price": orig, 
		"name": it.item_name, "desc": full_desc, "rarity": it.rarity, "icon_path": it.icon_path, 
		"locked": false, "sold": false, 
	}
	if counter_tag != "": d["counter_tag"] = counter_tag
	return d


static func _pick_counter_plant_offer(wave: int, plants: Array, owned_tiers: Dictionary, discount_mult: float, items: Array = [], owned_items: Array = [], rng: RandomNumberGenerator = null) -> Dictionary:
	var loop: = Engine.get_main_loop() as SceneTree
	var rd: = loop.root.get_node_or_null("RunData") if loop else null
	if rd == null:
		return {}
	var tags: Array = MapGenerator.get_upcoming_counter_tags(rd.call("get_current_map_node") as MapNode, 3)
	if tags.is_empty():
		return {}
	var pref: Dictionary = {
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
	for bk in BiomeEnvCatalog.COUNTER_PREF: pref[bk] = BiomeEnvCatalog.COUNTER_PREF[bk]
	var label_map: Dictionary = {
		"fog": "★ 破雾对策", "rain": "★ 治涝水生", "thunder": "★ 引雷对策", 
		"hail": "★ 防雹护伞", "heat": "★ 隔热遮阴", "ice": "★ 融冰对策", 
		"pool": "★ 运河水生", "roof": "★ 屋顶高地", "night": "★ 夜战对策", 
	}
	for bl in BiomeEnvCatalog.COUNTER_LABELS: label_map[bl] = BiomeEnvCatalog.COUNTER_LABELS[bl]
	var mech_tags: Array[String] = []
	for tg_v in tags:
		if EncounterSquadCatalog.MECHANIC_COUNTERS.has(str(tg_v)):
			mech_tags.append(str(tg_v))
	var use_r: = rng if rng != null else RunRngService.next_for_run(rd, "shop_counter", wave)
	var end_cp: = EndingBiomeRules.get_counter_plants_for_act(int(rd.get("current_act")), rd)
	if not end_cp.is_empty() and use_r.randf() < 0.5:
		var ecands: Array[PlantData] = []
		for item_e in plants:
			if item_e is PlantData:
				var epd: = item_e as PlantData
				if epd.plant_id in (end_cp["plants"] as Array) and int(owned_tiers.get(epd.plant_id, 0)) < PlantGrowthService.MAX_TIER and LootRarityHelper.is_plant_eligible_for_wave(epd, wave, owned_tiers):
					ecands.append(epd)
		if not ecands.is_empty():
			var epick: = ecands[use_r.randi() % ecands.size()]
			return _build_plant_offer(epick, 2 if use_r.randf() < LootRarityHelper.get_plant_tier2_chance(wave, false) else 1, wave, discount_mult, str(end_cp["label"]))
	var pick_pool: Array = mech_tags if ( not mech_tags.is_empty() and use_r.randf() < 0.65) else tags
	var chosen_tag: = str(pick_pool[use_r.randi() % pick_pool.size()])
	if wave >= 2 and not items.is_empty() and use_r.randf() < 0.35 and not EncounterSquadCatalog.MECHANIC_COUNTERS.has(chosen_tag):
		var wish_ids: = WeatherTrinketHelper.get_counter_item_ids(chosen_tag)
		for it_v in items:
			var it: = it_v as ItemData
			if it != null and it.item_id in wish_ids and not (it.item_id in owned_items):
				return _build_item_offer(it, wave, discount_mult, "★ 气象对策")
	var target_ids: Array = pref.get(chosen_tag, EncounterSquadCatalog.MECHANIC_COUNTERS.get(chosen_tag, []))
	var cands: Array[PlantData] = []
	for item in plants:
		if item is PlantData:
			var pd: = item as PlantData
			if pd.plant_id in target_ids and int(owned_tiers.get(pd.plant_id, 0)) < PlantGrowthService.MAX_TIER and not (wave <= 3 and StarterShopService.get_plant_rarity(pd) in ["epic", "legend"]) and LootRarityHelper.is_plant_eligible_for_wave(pd, wave, owned_tiers):
				cands.append(pd)
	if cands.is_empty():
		return {}
	var pd: PlantData = cands[use_r.randi() % cands.size()]
	var star: = 2 if use_r.randf() < LootRarityHelper.get_plant_tier2_chance(wave, false) else 1
	var lbl: = str(label_map.get(chosen_tag, EncounterSquadCatalog.MECHANIC_LABELS.get(chosen_tag, "★ 环境对策")))
	return _build_plant_offer(pd, star, wave, discount_mult, lbl)


static func _pick_early_defense_offer(plants: Array, wave: int, owned_tiers: Dictionary, discount_mult: float) -> Dictionary:
	for pid in ["wallnut", "snow_pea", "spikeweed", "repeater", "cherry_bomb"]:
		if owned_tiers.has(pid):
			continue
		for item in plants:
			if item is PlantData and (item as PlantData).plant_id == pid:
				var pd: = item as PlantData
				if wave <= 3 and StarterShopService.get_plant_rarity(pd) in ["epic", "legend"]: continue
				return _build_plant_offer(pd, 1, wave, discount_mult, "★ 防线补强")
	return {}


static func _format_plant_shop_desc(pd: PlantData) -> String:
	var tag_str: = ""
	for t in pd.tags:
		var cname: = str(StatPipeline.TAG_NAMES.get(t, t))
		tag_str += "[%s]" % cname
	var upg: = ""
	if pd.upgrade_from != "":
		var bpd: = DataRegistry.get_plant(pd.upgrade_from)
		upg = " · ↑需%s" % (bpd.plant_name if bpd else pd.upgrade_from)
	return "%s · 阳光:%d%s\n%s" % [tag_str, pd.sun_cost, upg, pd.description]


static func roll_level_up_choices(count: int = 4, wave: int = -1, player_lv: int = -1, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var loop: = Engine.get_main_loop() as SceneTree
	var rd: = loop.root.get_node_or_null("RunData") if loop else null
	var eff_wave: = wave if wave >= 0 else (int(rd.get("current_wave")) if rd else 1)
	var eff_lv: = player_lv if player_lv >= 0 else (int(rd.get("player_level")) if rd else 1)
	var r_rng: = rng if rng != null else RunRngService.next_for_run(rd, "level_up", eff_wave)

	return LevelUpChoiceService.roll(rd, count, eff_wave, eff_lv, r_rng)
