extends RefCounted


static func run(r: Node) -> void:
	var old_bypass := UnlockService.bypass_for_test
	UnlockService.bypass_for_test = false
	CheatPanel.execute_command("unlock_normal")
	RunData.start_brain_run("ocd", ["wallnut", "sunflower"], "day_frontyard", "normal", 872)
	var before := UnlockService.snapshot_state()
	var unlocked := CheatPanel.execute_command("unlock_all")
	var all := true
	for id in DataRegistry.get_all_plant_ids():
		all = all and UnlockService.is_plant_unlocked(id)
	r.call("_ok", all and unlocked.contains("临时") and UnlockService.snapshot_state()["unlocked"] == before["unlocked"], "CHEAT-1: all plants unlocked temporarily without writing permanent flags")
	r.call("_ok", CheatLoadoutTools.selection_deck(RunData).size() >= DataRegistry.get_all_plant_ids().size(), "CHEAT-2: actual free chooser sees every plant")
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "CHEAT-3: battle startup")
		UnlockService.bypass_for_test = old_bypass
		return
	var sp := gm.zombie_spawner
	sp.set_process(false)
	var result := CheatPanel.execute_command("cards set peashooter:4 sunflower wallnut")
	r.call("_ok", result.contains("peashooter") and RunData.battle_loadout == ["peashooter", "sunflower", "wallnut"] and RunData.resolve_battle_slot(0)["star"] == 4 and gm.hud.plant_cards.size() == 3, "CHEAT-3: direct stars/loadout and live battle HUD")
	CheatPanel.execute_command("cards add jalapeno")
	r.call("_ok", RunData.battle_loadout.has("jalapeno") and gm.hud.plant_cards.size() == 4, "CHEAT-4: add any plant to battle")
	CheatPanel.execute_command("cards remove sunflower")
	r.call("_ok", not RunData.battle_loadout.has("sunflower") and gm.hud.plant_cards.size() == 3, "CHEAT-5: remove selected card and rebuild HUD")
	var invalid_before := RunData.battle_loadout.duplicate()
	CheatPanel.execute_command("cards set non_existing_plant")
	r.call("_ok", RunData.battle_loadout == invalid_before, "CHEAT-6: invalid ID cannot corrupt deck")
	var chooser := SeedChooserOverlay.open_for_node(gm, null, Callable(), true)
	r.call("_ok", chooser._deck_map().size() >= DataRegistry.get_all_plant_ids().size(), "CHEAT-7: real graphical chooser is unrestricted")
	chooser.queue_free()
	var item: ItemData = null
	var slot_item: ItemData = null
	for it in DataRegistry.get_all_items():
		if item == null and not it.stat_mods.is_empty() and it.slot_bonus == 0:
			item = it
		if slot_item == null and it.slot_bonus > 0:
			slot_item = it
	var stat_before := RunData.stats.duplicate(true)
	var n_before := RunData.owned_items.size()
	var original_count := RunData.owned_items.count(item.item_id)
	CheatPanel.execute_command("item add %s 2" % item.item_id)
	var added := RunData.owned_items.count(item.item_id) == original_count + 2
	CheatPanel.execute_command("item remove %s 2" % item.item_id)
	var exact := true
	for k in stat_before:
		exact = exact and is_equal_approx(float(RunData.stats.get(k, 0)), float(stat_before[k]))
	r.call("_ok", added and exact and RunData.owned_items.size() == n_before, "CHEAT-8: add/remove item count and reverse stat changes exactly")
	var slots := RunData.card_slots
	CheatPanel.execute_command("item add %s 1" % slot_item.item_id)
	var gained := RunData.card_slots > slots
	CheatPanel.execute_command("item remove %s 1" % slot_item.item_id)
	r.call("_ok", gained and RunData.card_slots == slots, "CHEAT-9: slot accessory removal restores actual granted capacity")
	CheatPanel.execute_command("unlock_normal")
	r.call("_ok", not CheatLoadoutTools.can_use_free_cards() and not UnlockService.debug_unlock_plants, "CHEAT-10: temporary unlock can be disabled")
	await r.call("_free_game",gm)
	RunData.reset_run()
	UnlockService.bypass_for_test = old_bypass
