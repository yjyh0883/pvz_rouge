extends RefCounted
class_name MapEventRewardHelper





static func _get_data_registry() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func apply_plant_pick(run_data: Node, effect_type: String, slot_idx: int, amount: int = 1, gold_cost: int = 0, rng: RandomNumberGenerator = null, rarity_exp_bonus: bool = false) -> Dictionary:
	if run_data == null:
		return {"summary": "未产生任何变化。", "gained_levels": 0, "ok": false}
	var deck: Array = run_data.get("deck")
	var dr: = _get_data_registry()
	var max_t: = ProgressionGateService.get_pod_tier_cap(run_data) if effect_type == "upgrade_plant_tier_pick" else PlantGrowthService.MAX_TIER
	var indices: Array[int] = []
	var has_under_global_max: = false
	for i in range(deck.size()):
		var st: = int((deck[i] as Dictionary).get("star", 1))
		if st < PlantGrowthService.MAX_TIER:
			has_under_global_max = true
		if st < max_t:
			indices.append(i)
	if indices.is_empty() and has_under_global_max and effect_type == "upgrade_plant_tier_pick":
		return {"summary": "当前幕植物已达催熟上限（%d阶），未消耗金币。" % max_t, "gained_levels": 0, "ok": false}
	var target_idx: = -1 if indices.is_empty() else (slot_idx if (slot_idx in indices) else (indices[rng.randi() % indices.size()] if rng != null else indices[0]))
	var eff_cost: = (40 if target_idx < 0 else PlantGrowthService.get_pod_upgrade_cost(int((deck[target_idx] as Dictionary).get("star", 1)), str((deck[target_idx] as Dictionary).get("plant_id", "")))) if gold_cost < 0 else gold_cost
	if eff_cost > 0 and not bool(run_data.call("spend_gold", eff_cost)):
		return {"summary": "金币不足（需要 %dG），交易取消。" % eff_cost, "gained_levels": 0, "ok": false}
	if indices.is_empty():
		var pct: = 0.18 if effect_type == "upgrade_plant_tier_pick" else 0.12
		run_data.call("apply_stat_deltas", {"damage_pct": pct})
		return {"summary": "全植物均已满阶！转化为全队植物伤害 +%d%%！" % int(round(pct * 100.0)), "gained_levels": 0, "ok": true}
	var slot: = PlantGrowthService.normalize_slot(deck[target_idx] as Dictionary)
	var pid: = str(slot["plant_id"])
	var old_t: = int(slot["star"])
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
	var pname: = pd.plant_name if pd else pid
	if effect_type == "grant_plant_exp_pick":
		var actual_amount: = maxi(1, amount) + (1 if rarity_exp_bonus and pd != null and StarterShopService.get_plant_rarity(pd) in ["common", "rare"] else 0)
		var sim: = PlantGrowthService.simulate_exp_gain(old_t, int(slot["exp"]), actual_amount, pid)
		slot["star"] = int(sim["tier"]);slot["exp"] = int(sim["exp"])
		deck[target_idx] = slot
		if int(sim["tier"]) > old_t:
			TriggerItemEffects.on_plant_tier_upgraded(run_data, pid)
		var up_txt: = ("并晋升至 %d阶！" % int(sim["tier"])) if int(sim["tier"]) > old_t else ("（现 %d阶 %s）" % [int(sim["tier"]), PlantGrowthService.format_exp_text(int(sim["tier"]), int(sim["exp"]), pid)])
		return {"summary": "特训完成！【%s】获得 +%d 经验，%s" % [pname, actual_amount, up_txt], "gained_levels": 0, "ok": true}
	deck[target_idx] = PlantGrowthService.upgrade_slot_tier(slot, 1)
	TriggerItemEffects.on_plant_tier_upgraded(run_data, pid)
	return {"summary": "超频催熟成功！【%s】晋升至 %d阶！" % [pname, int((deck[target_idx] as Dictionary)["star"])], "gained_levels": 0, "ok": true}


static func upgrade_random_deck_card(run_data: Node, rng: RandomNumberGenerator = null) -> String:
	var deck: Array = run_data.get("deck")
	var dr: = _get_data_registry()
	var indices: Array[int] = []
	for i in range(deck.size()):
		if int(deck[i].get("star", 1)) < PlantGrowthService.MAX_TIER:
			indices.append(i)
	if indices.is_empty():
		run_data.call("apply_stat_deltas", {"damage_pct": 0.2})
		return "全植物均已满阶！转化为全队植物伤害 +20%！"
	var r_idx: = (rng.randi() % indices.size()) if rng != null else (randi() % indices.size())
	var pick_idx: = indices[r_idx]
	deck[pick_idx] = PlantGrowthService.upgrade_slot_tier(deck[pick_idx], 1)
	var new_tier: = int(deck[pick_idx].get("star", 1))
	var pid: = str(deck[pick_idx].get("plant_id", ""))
	TriggerItemEffects.on_plant_tier_upgraded(run_data, pid)
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
	var pname: = pd.plant_name if pd else pid
	return "进阶成功！【%s】晋升至 %d阶！" % [pname, new_tier]


static func pick_allowed_plant_id(run_data: Node, candidates: Array, rng: RandomNumberGenerator = null) -> String:
	var dr: = _get_data_registry()
	var allowed: Array[String] = []
	for pid_v in candidates:
		var pid: = str(pid_v)
		if pid == "":
			continue
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr != null else null
		if pd != null and (BrainTraitService.is_plant_banned(run_data, pd) or not LootRarityHelper.has_upgrade_base_in_run(run_data, pd) or not ProgressionGateService.is_plant_rarity_allowed(run_data, StarterShopService.get_plant_rarity(pd))):
			continue
		allowed.append(pid)
	if allowed.is_empty() and dr != null:
		var fallback: Array = dr.call("query_plants_by_tags", ["common"] as Array[String])
		for pv in fallback:
			var fpd: = pv as PlantData
			if fpd != null and not BrainTraitService.is_plant_banned(run_data, fpd) and LootRarityHelper.has_upgrade_base_in_run(run_data, fpd):
				allowed.append(fpd.plant_id)
	if allowed.is_empty():
		return "peashooter"
	var r: = rng if rng != null else RunRngService.next_for_run(run_data, "event_plant")
	return allowed[r.randi() % allowed.size()]


static func try_give_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	var dr: = _get_data_registry()
	var pd: PlantData = dr.call("get_plant", plant_id) as PlantData if dr else null
	var pname: = pd.plant_name if pd else plant_id
	if pd != null and BrainTraitService.is_plant_banned(run_data, pd):
		var comp_g: = 25 * maxi(1, tier)
		var comp_c: = 40 * maxi(1, tier)
		run_data.call("add_gold", comp_g)
		run_data.call("add_brain_cells", comp_c)
		return "当前大脑禁用【%s】，已折算为 +%dG 与 +%d 脑细胞" % [pname, comp_g, comp_c]
	var res: = str(run_data.call("add_plant_card", plant_id, tier, true))
	match res:
		"upgraded": return "【%s】吸收经验完成进阶" % pname
		"exp_added": return "【%s】植物经验 +%d" % [pname, PlantGrowthService.get_card_exp_value(tier)]
		"max_overflow": return "【%s】已满阶，溢出转化为 +%d 脑细胞与 +%dG" % [pname, PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS, EconomyService.MAX_OVERFLOW_GOLD]
		"added": return "【%s】加入植物库" % pname
	run_data.call("add_brain_cells", 45)
	return "植物库已满，【%s】分解为 +45 脑细胞" % pname


static func grant_random_item(run_data: Node, rng: RandomNumberGenerator = null) -> String:
	var dr: = _get_data_registry()
	if dr == null:
		run_data.call("add_brain_cells", 120)
		return "研究所转化 +120 脑细胞。"
	var items: Array = dr.call("get_all_items")
	var owned: Array = run_data.get("owned_items")
	var cur_slots: = int(run_data.get("card_slots"))
	var pool: Array = []
	var fallback_pool: Array = []
	for it in items:
		if it is ItemData and not PowerCurseItemEffects.is_pool_excluded(it as ItemData) and not (it.item_id in owned) and UnlockService.is_item_unlocked((it as ItemData).item_id) and not ItemPoolPolicy.is_shop_only_item(it as ItemData):
			if it.slot_bonus > 0 and cur_slots >= RunMetaHelper.get_card_slot_cap(run_data):
				continue
			fallback_pool.append(it)
			if ProgressionGateService.is_item_rarity_allowed(run_data, (it as ItemData).rarity):
				pool.append(it)
	if pool.is_empty():
		pool = fallback_pool
	if pool.is_empty():
		for it_f in items:
			var itd: = it_f as ItemData
			if itd != null and UnlockService.is_item_unlocked(itd.item_id) and not ItemPoolPolicy.is_shop_only_item(itd) and not (itd.slot_bonus > 0 and cur_slots >= RunMetaHelper.get_card_slot_cap(run_data)) and PostBattleLootHelper.can_offer_item(itd, owned):
				pool.append(itd)
	if pool.is_empty():
		pool = VitalityItemEffects.collect_fallback_items(items)
	if pool.is_empty():
		run_data.call("add_brain_cells", 120)
		return "转化 +120 脑细胞。"
	var p_idx: = (rng.randi() % pool.size()) if rng != null else (randi() % pool.size())
	var picked: ItemData = pool[p_idx]
	if run_data.has_method("acquire_item"):
		run_data.call("acquire_item", picked)
	else:
		owned.append(picked.item_id)
		run_data.call("apply_stat_deltas", picked.stat_mods)
	return "获得战备饰品【%s】！（%s）" % [picked.item_name, picked.description]
