extends RefCounted
class_name PostBattleLootHelper




const ELITE_SKIP_GOLD: = 35
const UNIQUE_UTILITY_ITEMS: Array[String] = ["dave_taco", "garden_rake", "gold_watering_can", "tree_wisdom_food", "zen_watering_can", "zen_wheelbarrow", "zen_bug_spray", "zen_fertilizer", "brain_magnet", "living_trowel", "bugle_pocketwatch", "parabolic_rangefinder", "lawn_engine_badge", "emp_armor_core", "amber_lure", "anchor_amulet", "lotus_cradle", "spore_bell", "lucky_dice", "hail_anvil"]


static func is_unique_item(item_id: String) -> bool:
	return BuildArchetypeService.ITEM_MECHANICS.has(item_id) or WeatherTrinketHelper.is_weather_trinket(item_id) or EnvAdaptItemEffects.is_env_adapt_item(item_id) or (item_id in UNIQUE_UTILITY_ITEMS) or PowerCurseItemEffects.is_unique_power_or_curse(item_id) or HeavyOrdnanceService.is_heavy_item(item_id) or ItemPoolPolicy.is_unique_filler(item_id) or VitalityItemEffects.is_vitality_item(item_id) or VitalityCombatEffects.is_unique_vitality_combat_item(item_id)


static func can_offer_item(it: ItemData, owned_items: Array, allow_vitality_repeat: bool = false) -> bool:
	if PowerCurseItemEffects.is_pool_excluded(it):
		return false
	if allow_vitality_repeat and VitalityItemEffects.is_repeatable_fallback_item(it.item_id):
		return true
	if it.slot_bonus > 0:
		return true
	var cnt: = 0
	for ov in owned_items:
		if str(ov) == it.item_id:
			cnt += 1
	if VitalityItemEffects.is_repeatable_fallback_item(it.item_id):
		var vcap: int = VitalityItemEffects.get_normal_repeat_cap(it.item_id)
		return true if vcap < 0 else cnt < vcap
	var ccap: int = VitalityCombatEffects.get_repeat_cap(it.item_id)
	if ccap > 0:
		return cnt < ccap
	return cnt == 0 if is_unique_item(it.item_id) else cnt < 2


static func _get_data_registry() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func roll_battle_plant_rewards(run_data: Node, is_elite: bool, count: int = 3, rng: RandomNumberGenerator = null, exclude_ids: Array = [], rarities: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dr: = _get_data_registry()
	if dr == null:
		return out
	var theme_id: = str(run_data.get("selected_theme_id")) if run_data != null else "day_frontyard"
	var wave: = int(run_data.get("current_wave")) if run_data != null else 1
	var r: = rng if rng != null else RunRngService.next_for_run(run_data, "battle_loot", wave)
	var theme: = dr.call("get_theme", theme_id) as ThemeData
	var tags: Array[String] = theme.plant_pool_tags if theme != null else (["common"] as Array[String])
	var raw_plants: Array = dr.call("query_plants_by_tags", tags)
	if raw_plants.is_empty():
		raw_plants = dr.call("query_plants_by_tags", ["common"] as Array[String])

	var deck: Array = (run_data.get("deck") as Array) if (run_data != null and run_data.get("deck") is Array) else []
	var owned_tiers: Dictionary = {}
	var owned_exps: Dictionary = {}
	var owned_idx_map: Dictionary = {}
	for idx in range(deck.size()):
		var slot: Dictionary = PlantGrowthService.normalize_slot(deck[idx] as Dictionary)
		var spid: = str(slot["plant_id"])
		owned_tiers[spid] = int(slot["star"])
		owned_exps[spid] = int(slot["exp"])
		owned_idx_map[spid] = idx

	var up_tags: Array = MapGenerator.get_upcoming_counter_tags(run_data.call("get_current_map_node") as MapNode, 3) if (run_data != null and run_data.has_method("get_current_map_node")) else []
	var is_pool: = TravelRunService.is_active(run_data) and str(TravelRunService.get_state(run_data).get("scene_id", "")) in ["pool_canal", "moonlit_pool"]
	var sea_ok: = ItemRelicBonusHelper.is_sea_shroom_offer_allowed(run_data, theme_id, up_tags, is_pool)
	var cands: Array[PlantData] = []
	for pv in raw_plants:
		var pd: = pv as PlantData
		if pd == null or BrainTraitService.is_plant_banned(run_data, pd) or not UnlockService.is_plant_unlocked(pd.plant_id) or (pd.plant_id == "sea_shroom" and not sea_ok):
			continue
		if int(owned_tiers.get(pd.plant_id, 0)) >= PlantGrowthService.MAX_TIER:
			continue
		if not LootRarityHelper.is_plant_eligible_for_wave(pd, wave, owned_tiers):
			continue
		cands.append(pd)

	if deck.size() >= LoadoutService.MAX_ROSTER_SIZE:
		var owned_only: Array[PlantData] = []
		for pd in cands:
			if owned_idx_map.has(pd.plant_id):
				owned_only.append(pd)
		if not owned_only.is_empty():
			cands = owned_only

	var arch_det: = BuildArchetypeService.detect_archetype(run_data)
	var core_plants: Array = arch_det.get("core_plants", [])
	var pity: = LootRarityHelper.get_plant_pity(run_data)
	var picked_ids: Dictionary = {}
	var excl_map: Dictionary = {}
	for ev in exclude_ids:
		excl_map[str(ev)] = true
	var rolled_rarities: Array[String] = []

	var act_i: int = int(run_data.get("current_act")) if run_data != null else 1
	var has_offense: bool = false
	for sp_k: Variant in owned_tiers:
		if ItemPoolPolicy.is_offensive_plant(dr.call("get_plant", str(sp_k)) as PlantData):
			has_offense = true; break
	var need_offense_pity: bool = (act_i == 1 and wave <= 3 and not has_offense)
	for _i in range(count):
		var rem_cands: Array[PlantData] = []
		var fresh_cands: Array[PlantData] = []
		for pd in cands:
			if not picked_ids.has(pd.plant_id):
				rem_cands.append(pd)
				if not excl_map.has(pd.plant_id):
					fresh_cands.append(pd)
		var use_pool: Array[PlantData] = fresh_cands if not fresh_cands.is_empty() else rem_cands
		if _i == 0 and need_offense_pity:
			var off_pool: Array[PlantData] = use_pool.filter(func(p: PlantData) -> bool: return ItemPoolPolicy.is_offensive_plant(p))
			if not off_pool.is_empty(): use_pool = off_pool
		elif rarities.is_empty() and _i == 0:
			var counter_pool: Array[PlantData] = ShopCounterHelper.filter_post_battle_counter_pool(run_data, use_pool, 2)
			if not counter_pool.is_empty(): use_pool = counter_pool
		elif not rarities.is_empty():
			var preferred := use_pool.filter(func(p: PlantData)->bool: return StarterShopService.get_plant_rarity(p) in rarities)
			if not preferred.is_empty(): use_pool.assign(preferred)
		var chosen: = LootRarityHelper.pick_weighted_plant(use_pool, owned_tiers, core_plants, wave, is_elite, pity, r, run_data, true, up_tags)
		if chosen == null:
			break
		picked_ids[chosen.plant_id] = true
		rolled_rarities.append(StarterShopService.get_plant_rarity(chosen))
		var star: = 2 if r.randf() < LootRarityHelper.get_plant_tier2_chance(wave, is_elite) else 1
		var pid: = chosen.plant_id
		var o_idx: = int(owned_idx_map.get(pid, -1))
		out.append({
			"plant_id": pid, 
			"name": chosen.plant_name, 
			"star": star, 
			"exp_gain": PlantGrowthService.get_card_exp_value(star), 
			"rarity": StarterShopService.get_plant_rarity(chosen), 
			"desc": chosen.description, 
			"sun_cost": chosen.sun_cost, 
			"is_owned": o_idx >= 0, 
			"owned_tier": int(owned_tiers.get(pid, 0)), 
			"owned_exp": int(owned_exps.get(pid, 0)), 
		})
	LootRarityHelper.record_plant_loot_pity(run_data, rolled_rarities, wave)
	return out


static func apply_on_sale_tag(offers: Array[Dictionary], rng: RandomNumberGenerator = null) -> void :
	var valid: Array[int] = []
	for i in range(offers.size()):
		var o: Dictionary = offers[i]
		if bool(o.get("on_sale", false)):
			return
		if not bool(o.get("sold", false)):
			valid.append(i)
	if valid.is_empty():
		return
	var r: = rng if rng != null else RunRngService.next_for_run(null, "shop_sale")
	var idx: int = valid[r.randi() % valid.size()]
	var picked: Dictionary = offers[idx]
	var cur_price: = int(picked.get("price", 25))
	var orig_p: = maxi(int(picked.get("orig_price", cur_price)), cur_price)
	picked["on_sale"] = true
	picked["orig_price"] = orig_p
	picked["price"] = maxi(10, EconomyService.round_to_5(float(cur_price) * 0.65))


static func roll_elite_item_rewards(run_data: Node, count: int = 2, rng: RandomNumberGenerator = null, rarities: Array = [], guarantee_core: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dr: = _get_data_registry()
	if dr == null:
		return out
	var wave: = int(run_data.get("current_wave")) if run_data != null else 1
	var cur_slots: = int(run_data.get("card_slots")) if run_data != null else LoadoutService.BASE_CARD_SLOTS
	var owned_items: Array = (run_data.get("owned_items") as Array) if (run_data != null and run_data.get("owned_items") is Array) else []
	var r: = rng if rng != null else RunRngService.next_for_run(run_data, "elite_loot", wave)
	var all_items: Array = dr.call("get_all_items")
	var cands: Array[ItemData] = []
	for iv in all_items:
		var it: = iv as ItemData
		if it == null or (not rarities.is_empty() and not it.rarity in rarities):
			continue
		if it.slot_bonus > 0 and cur_slots >= RunMetaHelper.get_card_slot_cap(run_data):
			continue
		if not can_offer_item(it, owned_items) or not UnlockService.is_item_unlocked(it.item_id) or not ItemPoolPolicy.can_drop_outside_shop(it.item_id) or ItemPoolPolicy.is_shop_only_item(it):
			continue
		if ItemPoolPolicy.is_filler(it.item_id):
			continue
		if it.rarity == "epic" and wave < 5:
			continue
		cands.append(it)
	if cands.is_empty():
		cands = VitalityItemEffects.collect_fallback_items(all_items)
	var core_items: Array = BuildArchetypeService.detect_archetype(run_data).get("core_items", [])
	var owned_core_count: int = 0
	for cid_v in core_items:
		if str(cid_v) in owned_items:
			owned_core_count += 1
	var do_guarantee: bool = guarantee_core or (wave >= 7 and owned_core_count == 0 and count >= 2)
	var up_tags: Array = MapGenerator.get_upcoming_counter_tags(run_data.call("get_current_map_node") as MapNode, 3) if (run_data != null and run_data.has_method("get_current_map_node")) else []
	var deck: Array = (run_data.get("deck") as Array) if (run_data != null and run_data.get("deck") is Array) else []
	var near_syn_tags: Array[String] = ShopWeightHelper.collect_near_synergy_tags(deck, owned_items)
	var picked: Dictionary = {}
	for _i in range(count):
		var rem_it: Array[ItemData] = []
		for it in cands:
			if not picked.has(it.item_id):
				rem_it.append(it)
		var chosen: ItemData = null
		if _i == 0 and do_guarantee and not core_items.is_empty():
			var core_cands: Array[ItemData] = []
			for it in rem_it:
				if it.item_id in core_items:
					core_cands.append(it)
			if core_cands.is_empty():
				for iv_fb in all_items:
					var it_fb: ItemData = iv_fb as ItemData
					if it_fb != null and (it_fb.item_id in core_items) and can_offer_item(it_fb, owned_items) and UnlockService.is_item_unlocked(it_fb.item_id) and not picked.has(it_fb.item_id):
						core_cands.append(it_fb)
			if not core_cands.is_empty():
				chosen = core_cands[r.randi() % core_cands.size()]
		if chosen == null:
			chosen = LootRarityHelper.pick_weighted_item(rem_it, owned_items, core_items, wave, true, r, 0.15, up_tags, near_syn_tags)
		if chosen == null:
			break
		picked[chosen.item_id] = true
		out.append({
			"kind": "item", "item_id": chosen.item_id, "name": chosen.item_name, "rarity": chosen.rarity, 
			"desc": chosen.description, "icon_path": chosen.icon_path, "is_owned": chosen.item_id in owned_items, 
		})
	return out
