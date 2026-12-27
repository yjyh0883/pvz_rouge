extends RefCounted
class_name RunDataDeckHelper




static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func apply_stat_deltas(rd: Node, mods: Dictionary) -> void :
	if rd == null or mods.is_empty():
		return
	var stats: Dictionary = rd.get("stats") as Dictionary
	for k in mods:
		if str(k) == "all":
			var v: = float(mods[k])
			for ak in ["damage_pct", "attack_speed_pct", "plant_hp_pct", "sun_efficiency"]:
				stats[ak] = float(stats.get(ak, 0.0)) + v
		else:
			stats[k] = float(stats.get(k, 0.0)) + float(mods[k])


static func add_card_slots(rd: Node, delta: int, base_slots: int, max_slots: int) -> int:
	if rd == null or delta <= 0:
		return 0
	var before: = int(rd.get("card_slots"))
	var cap: = RunMetaHelper.get_card_slot_cap(rd)
	var after: = clampi(before + delta, mini(base_slots, cap), cap)
	rd.set("card_slots", after)
	var gained: = after - before
	if gained > 0:
		var deck: Array = rd.get("deck") as Array
		var lo: Array = rd.get("battle_loadout") as Array
		rd.set("battle_loadout", LoadoutService.sanitize_loadout(deck, lo, after))
		rd.call("record_buff_acquired", "卡槽扩容 +%d" % gained, "出战卡槽上限提升至 %d/%d" % [after, max_slots], "slot")
	return gained


static func acquire_item(rd: Node, it: ItemData) -> int:
	if rd == null or it == null:
		return 0
	(rd.get("owned_items") as Array).append(it.item_id)
	UnlockService.mark_discovered("item", it.item_id, true, false)
	apply_stat_deltas(rd, it.stat_mods)
	ItemPoolPolicy.apply_on_acquire(rd, it.item_id)
	var gained: int = int(rd.call("add_card_slots", it.slot_bonus))
	rd.call("record_buff_acquired", it.item_name, it.description, "item")
	return gained


static func add_plant_card(rd: Node, plant_id: String, star: int, max_roster: int) -> String:
	if rd == null:
		return "full"
	var deck: Array = rd.get("deck") as Array
	var res: = PlantGrowthService.apply_card_to_deck(deck, plant_id, star, max_roster)
	var cells: = int(res.get("brain_cells", 0))
	if cells > 0:
		rd.call("add_brain_cells", cells)
	var st: = str(res.get("status", "full"))
	if st == "max_overflow":
		rd.call("add_gold", EconomyService.MAX_OVERFLOW_GOLD)
	elif st in ["added", "upgraded", "exp_added"]:
		if st == "upgraded":
			TriggerItemEffects.on_plant_tier_upgraded(rd, plant_id)
		UnlockService.mark_discovered("plant", plant_id, true, false)
		var fg: int = ItemPoolPolicy.get_card_acquire_gold(rd)
		if st == "added" and fg > 0 and rd.has_method("add_gold"):
			rd.call("add_gold", fg)
		var dr: = _dr()
		var pd: = dr.call("get_plant", plant_id) as PlantData if dr else null
		rd.call("record_buff_acquired", pd.plant_name if pd else plant_id, "植物收集/进阶", "plant")
	var lo: Array = rd.get("battle_loadout") as Array
	rd.set("battle_loadout", LoadoutService.on_plant_added(deck, lo, plant_id, int(rd.get("card_slots"))))
	rd.call("_sync_unlocked_plants")
	return st


static func calc_slot_refund_gold(slot: Dictionary) -> int:
	var dr: = _dr()
	var pd: = dr.call("get_plant", str(slot.get("plant_id", ""))) as PlantData if dr else null
	var base_p: = pd.shop_price if pd != null else 28
	return EconomyService.get_plant_refund_gold(base_p, int(slot.get("star", 1)), int(slot.get("exp", 0)))


static func replace_plant_slot(rd: Node, replace_idx: int, plant_id: String, star: int = 1) -> Dictionary:
	var deck: Array = rd.get("deck") as Array
	if replace_idx < 0 or replace_idx >= deck.size():
		return {"ok": false}
	var old_gold: = calc_slot_refund_gold(deck[replace_idx] as Dictionary)
	var res: = PlantGrowthService.replace_slot_in_deck(deck, replace_idx, plant_id, star)
	if not bool(res.get("ok", false)):
		return res
	var refund: = int(res.get("refund", 0))
	rd.set("battle_loadout", LoadoutService.sanitize_loadout(deck, rd.get("battle_loadout") as Array, int(rd.get("card_slots"))))
	rd.call("_sync_unlocked_plants")
	if old_gold > 0:
		rd.call("add_gold", old_gold)
	res["gold_refund"] = old_gold
	res["exp_refund"] = refund
	if refund > 0:
		res["exp_result"] = rd.call("add_brain_cells", refund)
	return res


static func decompose_deck_slot(rd: Node, idx: int) -> Dictionary:
	var deck: Array = rd.get("deck") as Array
	if deck.size() <= 1 or idx < 0 or idx >= deck.size():
		return {}
	var slot: Dictionary = deck[idx] as Dictionary
	var gain: = PlantGrowthService.get_decompose_exp(int(slot.get("star", 1)), int(slot.get("exp", 0)))
	var gold_gain: = calc_slot_refund_gold(slot)
	deck.remove_at(idx)
	PlantGrowthService.sanitize_imitater_targets(deck)
	rd.set("battle_loadout", LoadoutService.sanitize_loadout(deck, rd.get("battle_loadout") as Array, int(rd.get("card_slots"))))
	rd.call("_sync_unlocked_plants")
	if gold_gain > 0:
		rd.call("add_gold", gold_gain)
	var res: = rd.call("add_brain_cells", gain) as Dictionary
	res["gold_refund"] = gold_gain
	res["exp_refund"] = gain
	return res


static func ensure_map_initialized(rd: Node) -> Array:
	var cmap: Dictionary = rd.get("current_map") as Dictionary
	if cmap.is_empty():
		var rs: = int(rd.get("run_seed"))
		var base_seed: = rs if rs > 0 else RunRngService.reset_run_rng(rd, 0)
		var act_i: = int(rd.get("current_act"))
		var map_seed: = RunRngService.derive_seed(base_seed, "map", act_i, 0, 0)
		var layers: = MapGenerator.generate_run_map(str(rd.get("selected_theme_id")), map_seed, str(rd.get("difficulty_id")), act_i, RunMetaHelper.build_map_gen_opts(rd))
		RunMetaHelper.sync_act_boss_from_map(rd, layers)
		if layers.size() > 0 and (layers[0] as Array).size() > 0:
			var start_node: MapNode = (layers[0] as Array)[0] as MapNode
			start_node.is_visited = true
			cmap = {"layers": layers, "current_layer": 0, "current_node": start_node, "pending_node": null}
			rd.set("current_map", cmap)
			rd.set("path_history", [start_node])
	return cmap.get("layers", []) as Array


static func select_pending_node(rd: Node, node: MapNode) -> void :
	ensure_map_initialized(rd)
	var cmap: Dictionary = rd.get("current_map") as Dictionary
	cmap["pending_node"] = node
	var _fw: = EndingRouteService.get_global_floor(maxi(1, node.act_index), node.col)
	rd.set("current_wave", maxi(1, node.wave_num if (node.wave_num > 0 and (node.is_combat_node() or node.wave_num == _fw or node.col <= 0)) else _fw))
	if not node.wave_mod.is_empty():
		rd.set("next_wave_mod", node.wave_mod.duplicate(true))
	if not node.env_hazard.is_empty():
		rd.set("next_env_hazard", node.env_hazard.duplicate(true))
	(rd.get("visited_nodes") as Array).append(node)


static func complete_pending_node(rd: Node) -> bool:
	var cmap: Dictionary = rd.get("current_map") as Dictionary
	var pending: = cmap.get("pending_node", null) as MapNode
	if pending == null:
		return false
	pending.is_visited = true
	pending.is_available = false
	cmap["current_node"] = pending
	cmap["current_layer"] = pending.col
	cmap["pending_node"] = null
	(rd.get("path_history") as Array).append(pending)
	rd.set("current_node_index", int(rd.get("current_node_index")) + 1)
	RunTimeService.advance_node(rd, pending)
	RunMetaHelper.record_node_completed(rd, pending)
	return true
