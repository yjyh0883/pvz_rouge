extends RefCounted
class_name BattlePlacementHelper




static func spawn_sky_sun(gm: GameManager) -> void :
	if gm == null:
		return
	var sun_ps: PackedScene = load("res://scenes/effects/sun.tscn")
	if sun_ps == null:
		return
	var sun: = sun_ps.instantiate() as Sun
	sun.position = Vector2(randf_range(220.0, 980.0), 84.0)
	var eff: = 1.0 + float(StatPipeline.get_total_stats()["sun_efficiency"])
	sun.sun_amount = maxi(15, int(round(25.0 * eff)))
	gm.add_child(sun)


static func shovel_plant_at(gm: GameManager, grid_pos: Vector2i) -> void :
	if gm == null or gm.game_state != GameManager.GameState.PLAYING or gm.grid_manager == null:
		return
	var plant: = gm.grid_manager.get_plant_at(grid_pos.y, grid_pos.x)
	if plant == null or not is_instance_valid(plant):
		if gm.is_shovel_mode and gm.hud and gm.hud.has_method("show_toast"):
			gm.hud.show_toast("该格没有植物", Color(0.95, 0.85, 0.55))
		return
	if SecretSeedParty.is_party_marigold(plant):
		if gm.hud and gm.hud.has_method("show_toast"):
			gm.hud.show_toast("礼仪金盏花不可铲除", Color(1.0, 0.88, 0.30))
		return
	var refund: = 0
	var is_chaos_morphed: = false
	var show_bet_toast: bool = false
	var chaos_res: Dictionary = {}
	var is_temp_car: = EnvAdaptItemEffects.is_temp_carrier(plant)
	if is_temp_car or LawnPotionService.is_plant_no_refund(plant) or ToolUpgradeService.is_shovel_blocked_by_relic(RunData):
		refund = 0
	elif plant is PlantBase and plant.plant_data:
		is_chaos_morphed = bool(plant.get_meta("chaos_morphed", false))
		if is_chaos_morphed:
			refund = 0
			show_bet_toast = ChaosShovelHelper.should_show_bet_locked_toast(plant, RunData)
			chaos_res = ChaosShovelHelper.on_chaos_plant_shoveled(gm, plant, grid_pos, RunData)
		else:
			var orig_sc: = float(plant.get_meta("orig_sun_cost")) if plant.has_meta("orig_sun_cost") else StatPipeline.get_plant_stat(plant.plant_data, "sun_cost", plant.star_level, plant.cell_terrain, plant.exp_level)
			var r_ratio: float = TacticalItemEffects.get_shovel_refund_ratio(plant, RunData)
			refund = 0 if (orig_sc <= 0.0 or r_ratio <= 0.0) else maxi(5, int(round(orig_sc * r_ratio)))
	var wpos: = gm.grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	if gm.brain_runtime:
		gm.brain_runtime.on_plant_shoveled(plant, grid_pos)
	TacticalItemEffects.on_plant_shoveled(gm, plant, grid_pos)
	TriggerItemEffects.on_plant_shoveled(gm, plant, grid_pos, refund)
	if ToolUpgradeService.get_level("shovel", RunData) >= 3 and not is_temp_car and not is_chaos_morphed and not LawnPotionService.is_plant_no_refund(plant) and not ToolUpgradeService.is_shovel_blocked_by_relic(RunData) and ToolUpgradeService.is_golden_fertile_eligible(plant):
		ToolUpgradeService.mark_fertile_cell(grid_pos, gm.grid_manager)
	BattleMetricsService.record_plant_shoveled()
	gm.grid_manager.remove_plant(grid_pos.y, grid_pos.x, plant)
	plant.queue_free()
	Sfx.play("shovel_dig", 0.06)
	if ToolUpgradeService.is_shovel_blocked_by_relic(RunData) and gm.hud != null and gm.hud.get("plant_cards") is Array:
		for cv: Variant in (gm.hud.get("plant_cards") as Array):
			if cv is PlantCard and is_instance_valid(cv):
				var pc: PlantCard = cv as PlantCard
				pc.is_on_cooldown = true; pc.cooldown_remaining = maxf(pc.cooldown_remaining, 3.5); pc.total_cooldown = maxf(pc.total_cooldown, 3.5)
	if refund > 0:
		gm.current_sun = mini(gm.current_sun + refund, gm.max_sun)
		EventBus.sun_changed.emit(gm.current_sun, refund)
		FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -18), "+%d☀" % refund, Color(1.0, 0.92, 0.35), 16)
	elif is_temp_car:
		if gm.hud and gm.hud.has_method("show_toast"):
			gm.hud.show_toast("临时载体不返还阳光与次数", Color(0.78, 0.92, 1.0))
	elif is_chaos_morphed and show_bet_toast:
		if gm.hud and gm.hud.has_method("show_toast"):
			var got_perk: bool = bool(chaos_res.get("gained_chip", false)) or bool(chaos_res.get("lucky_marked", false))
			var toast_col: Color = Color(0.96, 0.78, 1.0) if got_perk else Color(0.92, 0.86, 0.72)
			gm.hud.show_toast(ChaosShovelHelper.format_shovel_toast(chaos_res), toast_col)
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(1.0, 0.78, 0.35, 0.85), 42.0, 0.24)
	gm.cancel_active_tool()


static func try_place_selected_at(gm: GameManager, grid_pos: Vector2i, slot_idx: int) -> void :
	if gm == null or gm.grid_manager == null:
		return
	var bdeck: = RunData.get_battle_deck()
	if slot_idx < 0 or slot_idx >= bdeck.size():
		return
	var eff: = RunData.resolve_battle_slot(slot_idx)
	var selected_id: = str(eff.get("plant_id", ""))
	var star: = int(eff.get("star", 1))
	var exp: = int(eff.get("exp", 0))
	var is_im: = bool(eff.get("is_imitater", false))
	var pd: = DataRegistry.get_plant(selected_id)
	var cell: = gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if pd == null or cell == null:
		return
	if LawnPotionService.is_cell_locked(cell):
		gm.call("_reject_feedback", slot_idx, "药渍冷却中")
		return
	var scorch_cols: int = int(RunModifierHelper.get_mods(RunData).get("scorch_right_cols", 0))
	if scorch_cols > 0 and grid_pos.x >= GridManager.COLS - scorch_cols:
		gm.call("_reject_feedback", slot_idx, "焦土禁种区")
		return
	var can_stack: = PlantStackService.can_stack_on_cell(cell, pd, RunData)
	var anchor: = grid_pos
	var intended_anchor: Vector2i = grid_pos
	if not can_stack:
		var fp_chk: Dictionary = gm.grid_manager.check_placement_footprint(grid_pos.y, grid_pos.x, pd, gm.environment_controller)
		if not bool(fp_chk["ok"]):
			gm.call("_reject_feedback", slot_idx, str(fp_chk["reason"]))
			return
		intended_anchor = fp_chk["anchor"] as Vector2i
		anchor = LastStandPlacementFeedback.resolve_anchor(gm, RunData, pd, grid_pos, intended_anchor, slot_idx)
		cell = gm.grid_manager.get_cell(anchor.y, anchor.x)
		if cell == null:
			return
	var cap_chk: = {"ok": true} if (can_stack or pd.cell_slot == "overlay") else BrainTraitService.can_place_more_plants(gm, pd)
	if not bool(cap_chk["ok"]):
		gm.call("_reject_feedback", slot_idx, str(cap_chk["reason"]))
		return
	var terrain: = cell.terrain_type
	var base_cost: = int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star, terrain, exp)))
	var disc_b: = BrainTraitService.get_placement_sun_discount(gm)
	var fertile_disc: int = ToolUpgradeService.get_shovel_fertile_discount() if ToolUpgradeService.has_fertile_cell(anchor) else 0
	var min_cost: = 0 if (disc_b > 0 or pd.sun_cost <= 0) else mini(25, base_cost)
	var eff_cost: = maxi(min_cost, base_cost - int(eff.get("cost_discount", 0)) - disc_b - fertile_disc)
	if pd.sun_cost > 0 and RandomPlantMorphService.is_blindbox_eligible(selected_id):
		eff_cost = maxi(RandomPlantMorphService.get_min_blindbox_cost(RunData), eff_cost)
	if not gm.spend_sun(eff_cost):
		gm.call("_reject_feedback", slot_idx, "阳光不足（需要 %d）" % eff_cost)
		return
	if SecretSeedBowling.try_intercept_placement(gm, selected_id, anchor):
		if gm.hud and gm.hud.has_method("start_card_cooldown"):
			gm.hud.start_card_cooldown(slot_idx, StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp))
		gm.cancel_active_tool(); return
	if can_stack:
		PlantStackService.apply_stack_merge(gm, cell, slot_idx, eff_cost, RunData)
		return
	var morph: = BrainTraitService.resolve_plant_morph(gm, selected_id, cell, eff)
	var real_id: = str(morph.get("plant_id", selected_id))
	var morphed: = bool(morph.get("morphed", false))
	var real_star: = int(morph.get("star", star))
	var plant_pd: = DataRegistry.get_plant(real_id) if morphed else pd
	var cache: Dictionary = gm.get("_plant_scene_cache") as Dictionary
	var plant_scene: PackedScene = BlindboxMorphFX.get_cached_scene(real_id, str(cache[real_id])) if cache.has(real_id) else null
	if plant_scene == null or plant_pd == null:
		BattleSunService.grant_refund(eff_cost)
		return
	var was_occupied: = cell.is_occupied
	var plant: = plant_scene.instantiate() as PlantBase
	plant.is_imitater_copy = is_im
	plant.imitater_bonus_mult = float(eff.get("bonus_mult", 1.0))
	plant.inscription = str(eff.get("inscription", ""))
	if morphed:
		plant.set_meta("chaos_morphed", true)
		plant.set_meta("orig_plant_id", selected_id)
		plant.set_meta("orig_sun_cost", base_cost)
		if float(morph.get("extra_buff_pct", 0.0)) > 0.0:
			plant.set_meta(ChaosShovelHelper.META_LUCKY_BONUS, float(morph["extra_buff_pct"]))
		if bool(morph.get("bypass_upgrade", false)):
			plant.set_meta("bypass_upgrade_req", true)
	plant.setup(plant_pd, real_star, terrain, exp)
	if not gm.grid_manager.place_plant(plant, anchor.y, anchor.x):
		BattleSunService.grant_refund(eff_cost)
		plant.queue_free()
		return
	gm.add_child(plant)
	if LawnPotionService.on_plant_placed(gm.grid_manager, plant, plant_pd, anchor) == "withered_to_puddle":
		if gm.hud and gm.hud.has_method("start_card_cooldown"):
			gm.hud.start_card_cooldown(slot_idx, StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp))
		gm.cancel_active_tool(); return
	if fertile_disc > 0: ToolUpgradeService.consume_fertile_discount(anchor)
	LastStandPlacementFeedback.on_placed(gm, intended_anchor, anchor, pd)
	if morphed and bool(morph.get("force_grown", false)) and plant.has_method("_grow_up"):
		plant.call("_grow_up")
	RunData.total_plants_placed += 1
	PlantUsageTracker.record_placed(selected_id, eff_cost)
	BattleMetricsService.record_plant_placed()
	if plant.has_method("on_carrier_placed"):
		plant.call("on_carrier_placed", gm, was_occupied)
	if morphed:
		BlindboxMorphFX.play_morph(plant, bool(morph.get("is_miracle", real_star > star)))
	elif is_im:
		Sfx.play("imitater_morph", 0.04)
	if plant_pd.cell_slot != "overlay":
		cell.on_plant_freshly_placed(gm)
		if gm.brain_runtime:
			gm.brain_runtime.on_plant_placed(plant, anchor, eff_cost)
	DlcItemEffects.on_plant_placed(gm, plant, plant_pd, cell)
	var ea_res: = EnvAdaptItemEffects.on_plant_placed(gm, plant, plant_pd, cell)
	TacticalItemEffects.on_plant_placed(gm, plant, plant_pd, anchor)
	TriggerItemEffects.on_plant_placed(gm, plant, plant_pd, anchor, eff_cost)
	var wpos: = MultiCellHelper.compute_world_center(gm.grid_manager, anchor, plant_pd)
	if morphed:
		if bool(morph.get("lucky_tile", false)):
			FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -46), "幸运沃土! +10%", Color(0.92, 0.64, 1.0), 15)
		elif int(morph.get("chips_used", 0)) > 0 and bool(morph.get("is_miracle", false)):
			FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -46), "筹码翻本!", Color(1.0, 0.86, 0.34), 15)
		var m_refund: = int(morph.get("sun_refund", 0)) + int(morph.get("bonus_sun", 0))
		if m_refund > 0:
			BattleSunService.grant_refund(m_refund)
			FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -68), "+%d☀" % m_refund, Color(1.0, 0.92, 0.35), 14)
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.98, 0.58, 0.92, 0.9) if morphed else (Color(0.76, 0.72, 1.0, 0.9) if is_im else Color(0.55, 1.0, 0.45, 0.85)), 46.0, 0.26)
	if gm.hud:
		var cd: = clampf(StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp) * float(eff.get("cd_mult", 1.0)), 1.5, 60.0) if is_im else StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp)
		if bool(ea_res.get("halve_card_cd", false)): cd = maxf(1.5, cd * 0.5)
		gm.hud.start_card_cooldown(slot_idx, cd)
		gm.hud.clear_selection()
