extends RefCounted

static func run(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "lily_pad", "plantern"], "day_frontyard", "normal", 10224)
	rd.deck.assign([{"plant_id":"peashooter","star":1,"exp":0}, {"plant_id":"lily_pad","star":3,"exp":0}, {"plant_id":"plantern","star":2,"exp":1}])
	rd.call("set_battle_loadout", ["peashooter", "lily_pad", "plantern"])
	var counts := StatPipeline.get_tag_counts(rd.deck, [])
	r.call("_ok", int(counts.get("carrier",0)) == 2, "P3 utility tier3 double count")
	var pre := CardInheritService.preview(rd, 1, 0)
	r.call("_ok", bool(pre.get("ok",false)) and int(pre.get("exp",0)) == 2, "P3 75 percent floor, utility thresholds")
	var before_gold: int = rd.gold
	var choice := false
	for ch in CampRestService.build_event(rd).get("choices", []):
		if str(ch.get("effect_type","")) == "inherit_card" and not bool(ch.get("disabled",true)): choice = true
	r.call("_ok", choice, "P3 camp exposes eligible inheritance")
	var callback_result: Array[String] = []
	CardInheritModal.open(r, rd, func(summary: String) -> void: callback_result.append(summary))
	var dialog := r.get_node_or_null("CardInheritDialog") as CardInheritModal
	r.call("_ok", dialog != null and not dialog.get_ok_button().disabled, "P3 inheritance modal has valid donor and receiver")
	if dialog != null: dialog.confirmed.emit()
	r.call("_ok", callback_result.size() == 1 and rd.deck.size() == 2 and int(rd.deck[0].star)==2 and int(rd.deck[0].exp)==1 and not "lily_pad" in rd.battle_loadout and rd.gold == before_gold, "P3 atomic transfer and sanitization")
	r.call("_ok", not bool(CardInheritService.transfer(rd,1,0).get("ok",false)), "P3 once per act")
	rd.current_act += 1
	r.call("_ok", not CardInheritService.used(rd), "P3 next act resets")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 10225)
	var node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act":1,"terrain_preset":"pool","time_of_day":"day","weather":"blizzard"})
	rd.call("select_pending_node", node)
	var gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(gm)
	gm.zombie_spawner.debug_pause_spawning = true
	gm.wave_director.debug_pause_spawning = true
	await r.get_tree().process_frame
	var rafts: Array = []
	for p in gm.grid_manager.get_all_plants():
		if bool(p.get_meta("map_fallback_raft", false)): rafts.append(p)
	var rafts_left := true
	for rv in rafts:
		if (rv as PlantBase).grid_pos.x > 1 or bool(rv.get_meta("temp_carrier", false)): rafts_left = false
	r.call("_ok", rafts.size() == 2 and rafts_left, "P3 pool spawns two left-side regular lily pads")
	if rafts.size() == 2:
		var raft := rafts[0] as LilyPad
		var gp := raft.grid_pos
		r.call("_ok", raft.current_health == 300.0 and gm.grid_manager.can_place_at(gp.y,gp.x,DataRegistry.get_plant("peashooter")), "P3 opening lily pad usable")
	if rafts.size() == 2:
		var first := rafts[0] as LilyPad
		var where := first.grid_pos
		var top := DebugActions.place_plant_at(gm, where, "peashooter", 1, false)
		r.call("_ok", top != null and top.carrier_id == "lily_pad" and not bool(first.get_meta("temp_carrier", false)) and bool(first.get_meta("free_event_plant", false)), "P3 actual placement on opening lily pad")
		first.die()
		gm.wave_director.sub_index = 1
		MapFallbackHelper.on_flag(gm); MapFallbackHelper.on_flag(gm)
		var live := 0
		for p in gm.grid_manager.get_all_plants():
			if bool(p.get_meta("map_fallback_raft", false)) and p.is_active: live += 1
		r.call("_ok", live == 1 and (top == null or not top.is_active), "P3 carrier death removes top, no flag replenishment")
	# The old fixture deliberately paired a blizzard with liquid water; that pairing is now illegal.
	r.call("_ok",gm.environment_controller.current_primary=="overcast" and _count_shelters(gm)==0,"P3 pool old blizzard becomes overcast without cold shelters")
	gm.queue_free(); await r.get_tree().process_frame; await r.get_tree().process_frame
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 10226)
	var cold_node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act":1,"terrain_preset":"power_tiles","time_of_day":"day","weather":"blizzard"})
	rd.call("select_pending_node",cold_node)
	var cold_gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(cold_gm)
	cold_gm.zombie_spawner.debug_pause_spawning=true
	await r.get_tree().process_frame
	r.call("_ok",cold_gm.environment_controller.current_primary=="blizzard" and _count_shelters(cold_gm)==2,"P3 cold no counter two shelters")
	cold_gm.environment_controller.force_transition_to("clear","none",true)
	r.call("_ok",_count_shelters(cold_gm)==0,"P3 shelter clears at climate transition")
	cold_gm.queue_free(); await r.get_tree().process_frame; await r.get_tree().process_frame
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "lily_pad", "torchwood"], "day_frontyard", "normal", 10227)
	var counter_node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act":1,"terrain_preset":"pool","time_of_day":"day","weather":"blizzard"})
	rd.call("select_pending_node", counter_node)
	var counter_gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(counter_gm)
	counter_gm.zombie_spawner.debug_pause_spawning = true
	await r.get_tree().process_frame
	var counter_rafts := 0; var counter_shelters := 0
	for p in counter_gm.grid_manager.get_all_plants():
		if bool(p.get_meta("map_fallback_raft", false)): counter_rafts += 1
	for c in counter_gm.grid_manager.cells:
		if c.has_meta("map_fallback_shelter"): counter_shelters += 1
	r.call("_ok", counter_rafts == 2 and counter_shelters == 0, "P3 equipped lily still gets 2 opening pads, fire counter gets no shelters")
	counter_gm.queue_free(); await r.get_tree().process_frame; await r.get_tree().process_frame
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "torchwood"], "day_frontyard", "normal", 10228)
	var warm_node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act":1,"terrain_preset":"power_tiles","time_of_day":"day","weather":"blizzard"})
	rd.call("select_pending_node",warm_node)
	var warm_gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(warm_gm)
	warm_gm.zombie_spawner.debug_pause_spawning=true
	await r.get_tree().process_frame
	r.call("_ok",warm_gm.environment_controller.current_primary=="blizzard" and _count_shelters(warm_gm)==0,"P3 equipped fire counter on actual cold land does not get shelters")
	warm_gm.queue_free();await r.get_tree().process_frame;await r.get_tree().process_frame
	# R6-P0: roof without flower_pot gets 6 emergency pots (all 5 rows covered, no pot synergy), equipped pot gets 0
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 10601)
	var roof_node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act": 1, "terrain_preset": "roof", "time_of_day": "day"})
	rd.call("select_pending_node", roof_node)
	var roof_gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(roof_gm)
	roof_gm.zombie_spawner.debug_pause_spawning = true
	roof_gm.wave_director.debug_pause_spawning = true
	await r.get_tree().process_frame
	var pots: Array = []
	var pot_rows := {}
	for p in roof_gm.grid_manager.get_all_plants():
		if bool(p.get_meta("map_fallback_pot", false)):
			pots.append(p)
			pot_rows[(p as PlantBase).grid_pos.y] = true
	var roof_pots_ok: bool = pots.size() == MapFallbackHelper.POT_LIMIT and pot_rows.size() == 5
	for pv in pots:
		var pp := pv as PlantBase
		if pp.anim_sprite == null or not pp.anim_sprite.visible: roof_pots_ok = false
		if pp.grid_pos.x > 1 or bool(pp.get_meta("temp_carrier", false)) or pp.tint_comp.has_factor("temp_carrier"): roof_pots_ok = false
	var roof_place_ok := false
	var roof_no_replenish_ok := false
	if pots.size() >= 1:
		var fp := pots[0] as PlantBase
		var fgp := fp.grid_pos
		var top_r := DebugActions.place_plant_at(roof_gm, fgp, "peashooter", 1, false)
		roof_place_ok = top_r != null and top_r.carrier_id == "flower_pot" and bool(fp.get_meta("free_event_plant", false)) and not bool(fp.get_meta("temp_carrier", false))
		fp.die()
		roof_gm.wave_director.sub_index = 1
		MapFallbackHelper.on_flag(roof_gm)
		var live_pots := 0
		for p in roof_gm.grid_manager.get_all_plants():
			if bool(p.get_meta("map_fallback_pot", false)) and p.is_active: live_pots += 1
		roof_no_replenish_ok = live_pots == MapFallbackHelper.POT_LIMIT - 1 and (top_r == null or not top_r.is_active)
	r.call("_ok", roof_pots_ok and roof_place_ok and roof_no_replenish_ok, "R6-P0 roof spawns 6 left-side regular pots covering 5 rows, no flag replenishment")
	roof_gm.queue_free(); await r.get_tree().process_frame; await r.get_tree().process_frame
	rd.call("start_brain_run", "ocd", ["peashooter", "flower_pot"], "day_frontyard", "normal", 10602)
	var roof_node2 := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act": 1, "terrain_preset": "roof", "time_of_day": "day"})
	rd.call("select_pending_node", roof_node2)
	var roof_gm2 := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(roof_gm2)
	roof_gm2.zombie_spawner.debug_pause_spawning = true
	await r.get_tree().process_frame
	var free_pots := 0
	for p in roof_gm2.grid_manager.get_all_plants():
		if bool(p.get_meta("map_fallback_pot", false)): free_pots += 1
	r.call("_ok", free_pots == MapFallbackHelper.POT_LIMIT, "R6-P0 equipped flower_pot still gets 6 opening left-side pots")
	var roof_plan := MapFallbackHelper.get_opening_preview_plan(roof_node2)
	var pool_plan := MapFallbackHelper.get_opening_preview_plan(node)
	r.call("_ok", str(roof_plan.get("kind", "")) == "flower_pot" and (roof_plan.get("slots", []) as Array).size() == 6 and str(pool_plan.get("kind", "")) == "lily_pad" and (pool_plan.get("slots", []) as Array).size() >= 2, "R6-P0 seed preview plans match left-side opening pots and lily pads")
	roof_gm2.queue_free(); await r.get_tree().process_frame; await r.get_tree().process_frame
	# Verify no parent node has all-roof dead-end children when deck has no flower_pot
	var safe_exit_ok := true
	for s_i in range(20):
		var m := MapGenerator.generate_run_map("day_frontyard", 6000 + s_i, "normal", 1, {"deck": [{"plant_id": "peashooter", "star": 1}]})
		for li in range(1, m.size() - 1):
			for pv in (m[li] as Array):
				var pn := pv as MapNode
				var c_kids: Array[MapNode] = []
				for cv in pn.connected_nodes:
					var cn := cv as MapNode
					if cn != null and cn.is_combat_node(): c_kids.append(cn)
				if not c_kids.is_empty():
					var all_roof := true
					for ck in c_kids:
						if not (ck.terrain_preset in ["roof", "scorch_roof"]):
							all_roof = false; break
					if all_roof: safe_exit_ok = false
	r.call("_ok", safe_exit_ok, "R6-P0 20 maps without flower_pot have zero all-roof dead-end branches")
	rd.call("reset_run")

static func _count_shelters(gm: GameManager) -> int:
	var count := 0
	for cell: Node in gm.grid_manager.cells:
		if cell.has_meta("map_fallback_shelter"): count += 1
	return count
