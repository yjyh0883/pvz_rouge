extends RefCounted
class_name EarlyBossRewards

static func grant(rd: Node, node: MapNode, settle: Dictionary, lives: int, start_lives: int, mowers: int) -> void:
	if rd == null or node == null or not node.is_early_boss(): return
	var phase: String = str(node.wave_mod["boss_tier"])
	var key: String = "%d:%d" % [node.act_index, node.col]
	var mods: Dictionary = RunModifierHelper.get_mods(rd)
	var claims: Dictionary = mods.get("early_boss_claims", {})
	settle["early_boss_tier"] = phase
	if claims.has(key):
		settle["early_reward_stage"] = "done"; return
	claims[key] = true; mods["early_boss_claims"] = claims
	var rng: RandomNumberGenerator = RunRngService.next_for_run(rd, "early_boss_reward", node.wave_num)
	settle["early_plants"] = PostBattleLootHelper.roll_battle_plant_rewards(rd, true, 3, rng, [], ["rare", "epic"])
	settle["early_reward_stage"] = "plant"
	if phase == "early_boss_t1":
		settle["early_slot_gain"] = int(rd.call("add_card_slots", 1))
		var items: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(rd, 1, rng, ["common"])
		if not items.is_empty():
			var item: ItemData = _get_item(str(items[0]["item_id"]))
			if item != null: rd.call("acquire_item", item); settle["early_item_granted"] = items[0]
		else: rd.call("add_gold", 20); settle["early_item_gold"] = 20
		return
	if phase == "early_boss_mid":
		settle["early_slot_gain"] = int(rd.call("add_card_slots", 1))
	settle["early_items"] = PostBattleLootHelper.roll_elite_item_rewards(rd, 2, rng, ["rare"], true)
	var clean: bool = mowers == 0 and lives >= start_lives
	settle["early_curse_exempt"] = clean and BossCurseService.should_apply_boss_curse(rd)
	var curse: String = str(node.wave_mod.get("boss_curse", ""))
	if BossCurseService.should_apply_boss_curse(rd) and not clean and curse != "" and not curse in (rd.get("owned_items") as Array):
		var it: ItemData = _get_item(curse)
		if it != null:
			rd.call("acquire_item", it)
			settle["early_curse_granted"] = curse
			RunModifierHelper.set_mod(rd, "last_boss_curse_info", {"boss_variant_id":node.wave_mod.get("boss_variant_id",""),"curse_id":curse,"overflow_hp":false})
static func _get_item(id: String) -> ItemData:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = ml.root.get_node_or_null("DataRegistry") if ml else null
	return dr.call("get_item", id) as ItemData if dr else null
static func save_pick(rd: Node, stage: String, picked: String) -> void:
	var st: Dictionary = rd.get("last_wave_settlement") as Dictionary
	if not EarlyBossCatalog.is_early_phase(str(st.get("early_boss_tier", ""))): return
	st["early_" + stage + "_pick"] = picked
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
static func move_to_item(rd: Node) -> bool:
	var st: Dictionary = rd.get("last_wave_settlement") as Dictionary
	if not (str(st.get("early_boss_tier", "")) in ["early_boss_mid", "early_boss_t2"]) or str(st.get("early_reward_stage", "")) != "plant": return false
	st["early_reward_stage"] = "item"
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	return true
