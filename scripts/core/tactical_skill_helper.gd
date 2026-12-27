extends RefCounted
class_name TacticalSkillHelper




static func build_bt_overlay(parent: Node2D, shader_path: String) -> Dictionary:
	if PlatformProfile.should_use_lite_bt_overlay():
		var lite: = ColorRect.new()
		lite.position = Vector2(-560.0, -360.0);lite.size = Vector2(2400.0, 1440.0)
		lite.color = Color(0.1, 0.42, 0.74, 0.0)
		lite.mouse_filter = Control.MOUSE_FILTER_IGNORE;lite.visible = false
		parent.add_child(lite)
		return {"copy": null, "overlay": lite, "mat": null}
	var bt_copy: = BackBufferCopy.new()
	bt_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	bt_copy.rect = Rect2(-560.0, -360.0, 2400.0, 1440.0)
	bt_copy.visible = false
	parent.add_child(bt_copy)
	var bt_overlay: = ColorRect.new()
	bt_overlay.position = Vector2(-560.0, -360.0);bt_overlay.size = Vector2(2400.0, 1440.0)
	bt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE;bt_overlay.visible = false
	var bt_mat: ShaderMaterial = null
	var sh: Shader = load(shader_path) as Shader if ResourceLoader.exists(shader_path) else null
	if sh != null:
		bt_mat = ShaderMaterial.new();bt_mat.shader = sh;bt_overlay.material = bt_mat
	parent.add_child(bt_overlay)
	return {"copy": bt_copy, "overlay": bt_overlay, "mat": bt_mat}


static func spawn_bt_ripple(parent: Node2D, tex: Texture2D, expand_out: bool) -> void :
	if tex == null:
		return
	var sp: = Sprite2D.new()
	sp.texture = tex;sp.position = Vector2(640.0, 360.0);sp.z_index = 2
	var mat: = CanvasItemMaterial.new();mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD;sp.material = mat
	sp.scale = Vector2(0.35, 0.35) if expand_out else Vector2(2.1, 2.1)
	sp.modulate = Color(0.28, 0.8, 1.0, 0.44 if expand_out else 0.34)
	parent.add_child(sp)
	var tw: = sp.create_tween().set_ignore_time_scale(true).set_parallel(true)
	var dur: = 0.3 if expand_out else 0.22
	tw.tween_property(sp, "scale", Vector2(2.75, 2.75) if expand_out else Vector2(0.3, 0.3), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "rotation", 0.32 if expand_out else -0.26, dur)
	tw.tween_property(sp, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(sp.queue_free)


static func handle_glove_click(tc: TacticalController, grid_pos: Vector2i) -> void :
	if tc == null or tc.game_manager == null or tc.game_manager.grid_manager == null: return
	var grid: = tc.game_manager.grid_manager
	var cell: = grid.get_cell(grid_pos.y, grid_pos.x)
	if cell == null: return

	if tc.picked_plant == null or not is_instance_valid(tc.picked_plant):
		var target: = grid.get_plant_at(grid_pos.y, grid_pos.x) as PlantBase
		var p_chk: = GloveSwapHelper.can_pick_plant(target)
		if not bool(p_chk["ok"]):
			_toast(tc, str(p_chk["reason"]), Color(1.0, 0.45, 0.35) if target != null else Color(0.95, 0.85, 0.55));return
		tc.picked_plant = target;tc.picked_origin = grid_pos
		tc.picked_plant.set_meta("glove_carried", true)
		tc.picked_plant.modulate.a = 0.24;Sfx.play("glove_pick", 0.05)
		FeedbackFX.spawn_ring_burst(tc.game_manager, grid.grid_to_world(grid_pos.y, grid_pos.x), Color(0.55, 0.96, 0.92, 0.65), 34.0, 0.2)
		tc.queue_redraw();return

	if grid_pos == tc.picked_origin:
		tc.cancel_modes();return
	var moved: = tc.picked_plant
	var env_c: Node = tc.game_manager.environment_controller
	var swap_ok: = cell.is_occupied and bool(GloveSwapHelper.can_swap_cells(grid, tc.picked_origin, grid_pos, env_c)["ok"])
	if swap_ok:
		var res: = GloveSwapHelper.execute_swap(tc.game_manager, tc.picked_origin, grid_pos)
		if not bool(res["ok"]):
			_toast(tc, str(res.get("reason", "无法交换！")), Color(1.0, 0.42, 0.36));return
		moved.set_meta("glove_carried", false);moved.modulate.a = 1.0;Sfx.play("glove_drop", 0.05)
		BrainTraitService.notify_tactical_action("glove_drop", moved);TacticalItemEffects.on_glove_drop(tc.game_manager, moved, grid_pos);TriggerItemCombat.on_tactical_action(tc.game_manager, "glove_drop")
		FeedbackFX.spawn_ring_burst(tc.game_manager, grid.grid_to_world(grid_pos.y, grid_pos.x), Color(0.45, 0.96, 0.92, 0.9), 52.0, 0.28)
		tc.picked_plant = null;tc.picked_origin = Vector2i(-1, -1);tc.glove_mode = false
		tc.glove_cd = ToolUpgradeService.get_glove_cooldown(BrainTraitService.get_glove_cd(), null, true);tc.queue_redraw();return

	var is_main: = not CarrierHelper.is_carrier_plant(moved) and not CellSlotHelper.is_shell_plant(moved)
	var is_multi: = MultiCellHelper.is_multi_cell_plant(moved)
	if is_multi:
		var m_chk: Dictionary = MultiCellHelper.can_place_footprint(grid, grid_pos.y, grid_pos.x, moved.plant_data, env_c, true, moved)
		if not bool(m_chk["ok"]):
			_toast(tc, str(m_chk["reason"]), Color(1.0, 0.42, 0.36));return
		grid_pos = m_chk["anchor"] as Vector2i
	elif is_main and not cell.is_occupied:
		var h_chk: = GloveSwapHelper.can_host_moved_main_plant(grid, cell, moved.plant_data, env_c)
		if not bool(h_chk["ok"]):
			_toast(tc, str(h_chk["reason"]), Color(1.0, 0.42, 0.36));return
	else:
		if not cell.can_place_plant(moved.plant_data):
			_toast(tc, "目标格不可放置该植物！", Color(1.0, 0.42, 0.36));return
		if env_c != null:
			var ech: Dictionary = env_c.can_place_plant_eco(grid_pos.y, grid_pos.x, moved.plant_data) as Dictionary
			if not bool(ech.get("ok", true)):
				_toast(tc, str(ech.get("reason", "积水过深！")), Color(1.0, 0.42, 0.36));return

	var prev_t: = moved.cell_terrain
	moved.set_meta("bypass_upgrade_req", is_main)
	CarrierHelper.move_plant_with_carrier(grid, moved, tc.picked_origin, grid_pos)
	moved.remove_meta("bypass_upgrade_req")
	if is_main and moved.cell_terrain != prev_t:
		GloveSwapHelper.rescale_hp_after_move(moved, moved.cell_terrain)
	moved.set_meta("glove_carried", false)
	if moved is PotatoMine:
		var pm := moved as PotatoMine
		if pm.is_armed and pm.anim_sprite != null and pm.anim_sprite.sprite_frames != null and pm.anim_sprite.sprite_frames.has_animation("idle"):
			pm.anim_sprite.play("idle")
		elif not pm.is_armed:
			pm.arm_timer = pm.get_arm_duration()
			if pm.anim_sprite != null and pm.anim_sprite.sprite_frames != null and pm.anim_sprite.sprite_frames.has_animation("init"):
				pm.anim_sprite.play("init")
			_toast(tc, "土豆雷重新蓄能", Color(0.55, 0.96, 0.92))
	moved.modulate.a = 1.0;Sfx.play("glove_drop", 0.05)
	play_zen_landing_pop(moved);BrainTraitService.notify_tactical_action("glove_drop", moved);TacticalItemEffects.on_glove_drop(tc.game_manager, moved, grid_pos);TriggerItemCombat.on_tactical_action(tc.game_manager, "glove_drop")
	var wpos: = grid.grid_to_world(grid_pos.y, grid_pos.x)
	var l_heal: float = ToolUpgradeService.get_glove_land_heal_ratio()
	if l_heal > 0.0 and moved.has_method("heal_eco"): moved.call("heal_eco", moved.max_effective_health * l_heal)
	FeedbackFX.spawn_ring_burst(tc.game_manager, wpos, Color(0.45, 0.96, 0.92, 0.9), 48.0, 0.28)
	tc.picked_plant = null;tc.picked_origin = Vector2i(-1, -1);tc.glove_mode = false
	tc.glove_cd = ToolUpgradeService.get_glove_cooldown(BrainTraitService.get_glove_cd());tc.queue_redraw()


static func play_zen_landing_pop(plant: PlantBase) -> void :
	if plant == null or not is_instance_valid(plant) or plant.anim_sprite == null:
		return
	var base_s: = 1.06 + float(plant.star_level - 1) * 0.04
	var sp: = plant.anim_sprite
	sp.scale = Vector2(base_s * 1.22, base_s * 0.78)
	var tw: = plant.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(sp, "scale", Vector2(base_s * 0.92, base_s * 1.12), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "scale", Vector2(base_s, base_s), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _toast(tc: TacticalController, msg: String, col: Color) -> void :
	if tc.game_manager and tc.game_manager.hud and tc.game_manager.hud.has_method("show_toast"):
		tc.game_manager.hud.show_toast(msg, col)
