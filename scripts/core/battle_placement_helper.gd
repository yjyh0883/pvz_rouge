extends RefCounted
class_name BattlePlacementHelper

## 战场种植、铲除与天降阳光执行助手（为 GameManager 减负以严守 300 行上限）


static func spawn_sky_sun(gm: GameManager) -> void:
	if gm == null:
		return
	var sun_ps: PackedScene = load("res://scenes/effects/sun.tscn")
	if sun_ps == null:
		return
	var sun := sun_ps.instantiate() as Sun
	sun.position = Vector2(randf_range(220.0, 980.0), 84.0)
	var eff := 1.0 + float(StatPipeline.get_total_stats()["sun_efficiency"])
	sun.sun_amount = maxi(15, int(round(25.0 * eff)))
	gm.add_child(sun)


static func shovel_plant_at(gm: GameManager, grid_pos: Vector2i) -> void:
	if gm == null or gm.game_state != GameManager.GameState.PLAYING or gm.grid_manager == null:
		return
	var plant := gm.grid_manager.get_plant_at(grid_pos.y, grid_pos.x)
	if plant == null or not is_instance_valid(plant):
		if gm.is_shovel_mode and gm.hud and gm.hud.has_method("show_toast"):
			gm.hud.show_toast("该格没有植物", Color(0.95, 0.85, 0.55))
		return
	var refund := 25
	if plant is PlantBase and plant.plant_data:
		refund = maxi(10, int(round(StatPipeline.get_plant_stat(plant.plant_data, "sun_cost", plant.star_level, plant.cell_terrain, plant.exp_level) * BrainTraitService.get_shovel_refund_ratio(RunData))))
	var wpos := gm.grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	if gm.brain_runtime:
		gm.brain_runtime.on_plant_shoveled(plant, grid_pos)
	BattleMetricsService.record_plant_shoveled()
	gm.grid_manager.remove_plant(grid_pos.y, grid_pos.x, plant)
	plant.queue_free()
	Sfx.play("shovel_dig", 0.06)
	gm.current_sun = mini(gm.current_sun + refund, gm.max_sun)
	EventBus.sun_changed.emit(gm.current_sun, refund)
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(1.0, 0.78, 0.35, 0.85), 42.0, 0.24)
	FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -18), "+%d☀" % refund, Color(1.0, 0.92, 0.35), 16)
	gm.cancel_active_tool()


static func try_place_selected_at(gm: GameManager, grid_pos: Vector2i, slot_idx: int) -> void:
	if gm == null or gm.grid_manager == null:
		return
	var bdeck := RunData.get_battle_deck()
	if slot_idx < 0 or slot_idx >= bdeck.size():
		return
	var eff := RunData.resolve_battle_slot(slot_idx)
	var selected_id := str(eff.get("plant_id", ""))
	var star := int(eff.get("star", 1))
	var exp := int(eff.get("exp", 0))
	var is_im := bool(eff.get("is_imitater", false))
	var pd := DataRegistry.get_plant(selected_id)
	var cell := gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if pd == null or cell == null:
		return
	var can_stack := PlantStackService.can_stack_on_cell(cell, pd, RunData)
	if not can_stack and not cell.can_place_plant(pd):
		gm.call("_reject_feedback", slot_idx, CellSlotHelper.get_placement_reject_reason(cell, pd))
		return
	var cap_chk := {"ok": true} if can_stack else BrainTraitService.can_place_more_plants(gm, pd)
	if not bool(cap_chk["ok"]):
		gm.call("_reject_feedback", slot_idx, str(cap_chk["reason"]))
		return
	var eco_chk := gm.environment_controller.can_place_plant_eco(grid_pos.y, grid_pos.x, pd) if gm.environment_controller != null else {"ok": true}
	if not bool(eco_chk.get("ok", true)):
		gm.call("_reject_feedback", slot_idx, str(eco_chk.get("reason", "土壤积水过深！")))
		return
	var terrain := cell.terrain_type
	var base_cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star, terrain, exp)))
	var disc_b := BrainTraitService.get_placement_sun_discount(gm)
	var eff_cost := maxi(0 if disc_b > 0 else 25, base_cost - int(eff.get("cost_discount", 0)) - disc_b)
	if not gm.spend_sun(eff_cost):
		gm.call("_reject_feedback", slot_idx, "阳光不足（需要 %d）" % eff_cost)
		return
	if can_stack:
		PlantStackService.apply_stack_merge(gm, cell, slot_idx, eff_cost, RunData)
		return
	var real_id := BrainTraitService.maybe_misfire_plant_id(gm, selected_id)
	var misfired := (real_id != selected_id)
	var plant_pd := DataRegistry.get_plant(real_id) if misfired else pd
	var cache: Dictionary = gm.get("_plant_scene_cache") as Dictionary
	var plant_scene: PackedScene = load(str(cache[real_id])) if cache.has(real_id) else null
	if plant_scene == null or plant_pd == null:
		BattleSunService.grant_refund(eff_cost)
		return
	var was_occupied := cell.is_occupied
	var plant := plant_scene.instantiate() as PlantBase
	plant.is_imitater_copy = is_im
	plant.imitater_bonus_mult = float(eff.get("bonus_mult", 1.0))
	plant.inscription = str(eff.get("inscription", ""))
	plant.setup(plant_pd, star, terrain, exp)
	if not gm.grid_manager.place_plant(plant, grid_pos.y, grid_pos.x):
		BattleSunService.grant_refund(eff_cost)
		plant.queue_free()
		return
	gm.add_child(plant)
	RunData.total_plants_placed += 1
	PlantUsageTracker.record_placed(plant_pd.plant_id, eff_cost)
	BattleMetricsService.record_plant_placed()
	if plant.has_method("on_carrier_placed"):
		plant.call("on_carrier_placed", gm, was_occupied)
	if is_im:
		Sfx.play("imitater_morph", 0.04)
	cell.on_plant_freshly_placed(gm)
	if gm.brain_runtime:
		gm.brain_runtime.on_plant_placed(plant, grid_pos, eff_cost)
	DlcItemEffects.on_plant_placed(gm, plant, plant_pd, cell)
	var wpos := gm.grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	if misfired:
		FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -48), "走火变身", Color(1.0, 0.72, 0.24), 14)
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.76, 0.72, 1.0, 0.90) if is_im else Color(0.55, 1.0, 0.45, 0.85), 46.0, 0.26)
	if gm.hud:
		var cd := clampf(StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp) * float(eff.get("cd_mult", 1.0)), 1.5, 60.0) if is_im else StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp)
		gm.hud.start_card_cooldown(slot_idx, cd)
		gm.hud.clear_selection()
