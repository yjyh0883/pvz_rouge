extends RefCounted
class_name PostBattleLootHelper

## 战后免费植物三选一战利品与商店 65 折特价签辅助服务
## 注意：不静态引用 Autoload 全局符号，以兼容 --script 数据校验


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func roll_battle_plant_rewards(run_data: Node, is_elite: bool, count: int = 3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dr := _get_data_registry()
	if dr == null:
		return out
	var theme_id := str(run_data.get("selected_theme_id")) if run_data != null else "day_frontyard"
	var wave := int(run_data.get("current_wave")) if run_data != null else 1
	var theme := dr.call("get_theme", theme_id) as ThemeData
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
		var spid := str(slot["plant_id"])
		owned_tiers[spid] = int(slot["star"])
		owned_exps[spid] = int(slot["exp"])
		owned_idx_map[spid] = idx

	var cands: Array[PlantData] = []
	for pv in raw_plants:
		var pd := pv as PlantData
		if pd == null:
			continue
		if BrainTraitService.is_plant_banned(run_data, pd):
			continue
		if int(owned_tiers.get(pd.plant_id, 0)) >= PlantGrowthService.MAX_TIER:
			continue
		if pd.upgrade_from != "" and wave < 3 and not owned_tiers.has(pd.upgrade_from):
			continue
		cands.append(pd)

	if deck.size() >= LoadoutService.MAX_ROSTER_SIZE:
		var owned_only: Array[PlantData] = []
		for pd in cands:
			if owned_idx_map.has(pd.plant_id):
				owned_only.append(pd)
		if not owned_only.is_empty():
			cands = owned_only

	var arch_det := BuildArchetypeService.detect_archetype(run_data)
	var core_plants: Array = arch_det.get("core_plants", [])
	var picked_ids: Dictionary = {}

	for _i in range(count):
		var pool: Array[PlantData] = []
		var weights: Array[float] = []
		var total_w := 0.0
		for pd in cands:
			if picked_ids.has(pd.plant_id):
				continue
			var w := 2.4 if (pd.plant_id in core_plants) else (1.8 if owned_idx_map.has(pd.plant_id) else 1.0)
			pool.append(pd)
			weights.append(w)
			total_w += w
		if pool.is_empty():
			break
		var roll := randf() * total_w
		var acc := 0.0
		var chosen: PlantData = pool[pool.size() - 1]
		for k in range(pool.size()):
			acc += weights[k]
			if roll <= acc:
				chosen = pool[k]
				break
		picked_ids[chosen.plant_id] = true
		var star := 2 if ((is_elite and randf() < 0.35) or (wave >= 5 and randf() < 0.25) or (wave >= 3 and randf() < 0.12)) else 1
		var pid := chosen.plant_id
		var o_idx := int(owned_idx_map.get(pid, -1))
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
	return out


static func apply_on_sale_tag(offers: Array[Dictionary]) -> void:
	var valid: Array[int] = []
	for i in range(offers.size()):
		var o: Dictionary = offers[i]
		if bool(o.get("on_sale", false)):
			return
		if not bool(o.get("sold", false)):
			valid.append(i)
	if valid.is_empty():
		return
	var idx: int = valid[randi() % valid.size()]
	var picked: Dictionary = offers[idx]
	var cur_price := int(picked.get("price", 25))
	var orig_p := maxi(int(picked.get("orig_price", cur_price)), cur_price)
	picked["on_sale"] = true
	picked["orig_price"] = orig_p
	picked["price"] = maxi(10, EconomyService.round_to_5(float(cur_price) * 0.65))
