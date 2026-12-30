extends Node2D
class_name PlacementPreview



const LONG_PRESS_DURATION: = 0.35

var game_manager: GameManager = null
var _ghost_sprite: Sprite2D = null
var _carried_sprite: Sprite2D = null
var _glove_sprite: Sprite2D = null
var _refund_label: Label = null
var _hover_valid: bool = false
var _hover_in_grid: bool = false
var _hover_grid: Vector2i = Vector2i.ZERO
var _hover_world: Vector2 = Vector2.ZERO
var _mouse_pos: Vector2 = Vector2.ZERO
var _prev_mouse_pos: Vector2 = Vector2.ZERO
var _carry_sway: float = 0.0
var _pulse_time: float = 0.0
var _glove_pressed_to_pick: bool = false
var _glove_drag_origin_px: Vector2 = Vector2.ZERO
var _active_plant: PlantData = null
var _active_star: int = 1
var _hover_under_lift: bool = false
var _is_shovel: bool = false; var _is_glove: bool = false; var _is_focus: bool = false; var _hover_swap: bool = false
var _focus_cancel_guard_ms: int = 0
var _lp: Dictionary = {"active": false, "triggered": false, "timer": 0.0, "terrain": 0, "world": Vector2.ZERO, "press_px": Vector2.ZERO}
var _inspect_ctrl: CellInspectController = CellInspectController.new()


func _exit_tree() -> void :
	if _inspect_ctrl != null: _inspect_ctrl.dispose(game_manager)


func _ready() -> void :
	z_index = 48
	_ghost_sprite = Sprite2D.new(); _ghost_sprite.visible = false; _ghost_sprite.modulate = Color(1, 1, 1, 0.72); add_child(_ghost_sprite)
	_carried_sprite = Sprite2D.new(); _carried_sprite.visible = false; _carried_sprite.z_index = 1; add_child(_carried_sprite)
	_glove_sprite = Sprite2D.new(); _glove_sprite.visible = false; _glove_sprite.z_index = 2; add_child(_glove_sprite)
	_refund_label = Label.new(); _refund_label.visible = false
	_refund_label.add_theme_font_size_override("font_size", 14)
	_refund_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_refund_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	_refund_label.add_theme_constant_override("outline_size", 3); add_child(_refund_label)


func _input(event: InputEvent) -> void :
	if game_manager != null and game_manager.game_state == GameManager.GameState.PLAYING:
		MobileTouchHelper.handle_input_release(self, event)


func _unhandled_input(event: InputEvent) -> void :
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING:
		return
	if not (event is InputEventMouseButton):
		return
	var mb: = event as InputEventMouseButton
	var mouse_pos: Vector2 = get_canvas_transform().affine_inverse() * mb.position
	var in_lawn: = _is_in_lawn(mouse_pos)
	var hud: = game_manager.hud
	var slot_idx: int = hud.get_selected_slot() if hud and hud.has_method("get_selected_slot") else -1
	var tac: = game_manager.tactical_controller
	var zen: = game_manager.zen_tool_controller
	var has_tac_mode: bool = tac != null and (tac.glove_mode or tac.focus_mode)
	var is_conv: bool = hud != null and hud.has_method("is_conveyor_active") and bool(hud.call("is_conveyor_active"))
	var conv_sel: int = hud.conveyor_bar.selected_index if (is_conv and hud.conveyor_bar != null) else -1
	if zen != null and zen.active_tool != "":
		return

	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_release(mouse_pos, in_lawn, tac)
		return

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		_inspect_ctrl.cancel_press(_lp, game_manager)
		if game_manager.is_shovel_mode or slot_idx >= 0 or has_tac_mode or conv_sel >= 0 or (game_manager.has_node("RelocationTray") and bool(game_manager.get_node("RelocationTray").call("has_selection"))):
			game_manager.cancel_active_tool()
			get_viewport().set_input_as_handled()
		elif tac != null and tac.focus_active:
			tac.cancel_active_focus(true)
			_focus_cancel_guard_ms = Time.get_ticks_msec()
			get_viewport().set_input_as_handled()
		elif in_lawn and game_manager.grid_manager and (Time.get_ticks_msec() - _focus_cancel_guard_ms) >= 280:
			game_manager.shovel_plant_at(game_manager.grid_manager.world_to_grid(mouse_pos))
			get_viewport().set_input_as_handled()
	elif mb.button_index == MOUSE_BUTTON_LEFT and in_lawn and game_manager.grid_manager:
		var gpos: = game_manager.grid_manager.world_to_grid(mouse_pos)
		if tac and tac.focus_mode:
			_inspect_ctrl.cancel_press(_lp, game_manager);tac.place_focus_marker(mouse_pos);get_viewport().set_input_as_handled()
		elif tac and tac.glove_mode:
			_inspect_ctrl.cancel_press(_lp, game_manager); var was_empty: = tac.picked_plant == null
			tac.handle_glove_click(gpos);_glove_pressed_to_pick = was_empty and tac.picked_plant != null
			_glove_drag_origin_px = mouse_pos;get_viewport().set_input_as_handled()
		elif game_manager.is_shovel_mode:
			_inspect_ctrl.cancel_press(_lp, game_manager);game_manager.shovel_plant_at(gpos);get_viewport().set_input_as_handled()
		elif game_manager.has_node("RelocationTray") and bool(game_manager.get_node("RelocationTray").call("has_selection")): _inspect_ctrl.cancel_press(_lp, game_manager);game_manager.get_node("RelocationTray").call("try_place_selected", game_manager, gpos);get_viewport().set_input_as_handled()
		elif is_conv and conv_sel >= 0:
			_inspect_ctrl.cancel_press(_lp, game_manager);hud.conveyor_bar.try_place_selected(game_manager, gpos);get_viewport().set_input_as_handled()
		elif slot_idx >= 0:
			_inspect_ctrl.cancel_press(_lp, game_manager);game_manager.try_place_selected_at(gpos, slot_idx);get_viewport().set_input_as_handled()
		else:
			_inspect_ctrl.begin_empty_press(_lp, game_manager, gpos, mouse_pos, get_viewport().get_mouse_position())
	elif mb.button_index == MOUSE_BUTTON_LEFT and not in_lawn:
		if MobileTouchHelper.try_cancel_on_blank_tap(game_manager, mouse_pos, mb.position):
			get_viewport().set_input_as_handled()


func _handle_left_release(mouse_pos: Vector2, in_lawn: bool, tac: TacticalController) -> void :
	var dragged_pick: = _glove_pressed_to_pick
	_glove_pressed_to_pick = false
	if dragged_pick and tac and tac.glove_mode and tac.picked_plant != null and in_lawn and game_manager.grid_manager:
		if mouse_pos.distance_to(_glove_drag_origin_px) > 24.0:
			var rel_gpos: = game_manager.grid_manager.world_to_grid(MobileTouchHelper.adjust_pointer_pos(mouse_pos, self))
			if rel_gpos != tac.picked_origin:
				tac.handle_glove_click(rel_gpos)
	MobileTouchHelper.handle_release(game_manager, mouse_pos, Callable(self, "_is_in_lawn"), get_viewport().get_mouse_position())
	_inspect_ctrl.cancel_press(_lp, game_manager)


func trigger_terrain_inspect_at(grid_pos: Vector2i) -> bool:
	if game_manager == null or game_manager.grid_manager == null or game_manager.hud == null:
		return false
	var cell: = game_manager.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if cell == null or cell.terrain_type == TerrainRule.TerrainType.GRASS:
		return false
	return bool(game_manager.hud.show_terrain_brief_info(cell.terrain_type)) if game_manager.hud.has_method("show_terrain_brief_info") else false


func _process(delta: float) -> void :
	var real_dt: = delta / maxf(0.05, Engine.time_scale)
	_pulse_time += real_dt
	var cur_mouse: = get_global_mouse_position()
	var vx: = (cur_mouse.x - _prev_mouse_pos.x) / maxf(0.008, real_dt)
	_prev_mouse_pos = cur_mouse
	_carry_sway = lerpf(_carry_sway, clampf( - vx * 0.00045, -0.26, 0.26), minf(1.0, real_dt * 12.0))
	_update_preview_state()
	var has_tool: bool = _is_shovel or _is_glove or _is_focus or _active_plant != null
	if has_tool: _inspect_ctrl.on_tool_active(game_manager)
	else: _inspect_ctrl.tick_empty_hand(_lp, game_manager, real_dt, cur_mouse, LONG_PRESS_DURATION)
	LastStandPlacementFeedback.update_aim(self, real_dt, RunData)
	queue_redraw()


func _update_preview_state() -> void :
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING:
		_hide_all()
		return

	_mouse_pos = MobileTouchHelper.adjust_pointer_pos(get_global_mouse_position(), self)
	_hover_in_grid = _is_in_lawn(_mouse_pos)
	_is_shovel = game_manager.is_shovel_mode
	var tac: = game_manager.tactical_controller
	var zen: = game_manager.zen_tool_controller
	_is_glove = tac != null and tac.glove_mode
	_is_focus = tac != null and tac.focus_mode
	_active_plant = null;_active_star = 1;_hover_under_lift = false
	_refund_label.visible = false
	if zen != null and zen.active_tool != "":
		_hide_all()
		return
	if not _is_glove:
		if _carried_sprite: _carried_sprite.visible = false
		if _glove_sprite: _glove_sprite.visible = false

	if _is_focus: _ghost_sprite.visible = false; _hover_valid = _hover_in_grid; return
	if _is_glove: _update_glove_preview(tac); return
	if _is_shovel: _update_shovel_preview(); return

	var hud: = game_manager.hud
	var is_conv: bool = hud != null and hud.has_method("is_conveyor_active") and bool(hud.call("is_conveyor_active"))
	var eff: = {}
	if is_conv and hud.conveyor_bar != null:
		eff = hud.conveyor_bar.get_selected_entry()
		if eff.is_empty(): _hide_tool_preview();return
	else:
		var slot_idx: int = hud.get_selected_slot() if hud and hud.has_method("get_selected_slot") else -1
		var bdeck: = RunData.get_battle_deck()
		if slot_idx < 0 or slot_idx >= bdeck.size(): _hide_tool_preview();return
		eff = RunData.resolve_battle_slot(slot_idx)
	var pid: = str(eff.get("plant_id", ""))
	var star: = int(eff.get("star", 1))
	var exp: = int(eff.get("exp", 0))
	var is_im: = bool(eff.get("is_imitater", false))
	_active_plant = DataRegistry.get_plant(pid)
	_active_star = star
	if _active_plant == null:
		_hide_all()
		return

	_ghost_sprite.texture = VisualAssets.get_plant_portrait(pid)
	_ghost_sprite.rotation = 0.0
	_ghost_sprite.scale = Vector2(1.02, 1.02)
	_ghost_sprite.visible = true
	if _hover_in_grid and game_manager.grid_manager:
		var is_bowl: bool = is_conv and hud.conveyor_bar != null and str(hud.conveyor_bar.belt_mode) == "wallnut_bowling"
		var raw_gp: = game_manager.grid_manager.world_to_grid(_mouse_pos)
		_hover_grid = raw_gp if is_bowl else MultiCellHelper.normalize_anchor(raw_gp, _active_plant)
		_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x) if is_bowl else MultiCellHelper.compute_world_center(game_manager.grid_manager, _hover_grid, _active_plant)
		var terrain: = game_manager.grid_manager.get_terrain_at(_hover_grid.y, _hover_grid.x)
		var stack_hint: = "" if is_conv else PlantStackService.get_hover_hint(game_manager.grid_manager, _hover_grid, _active_plant, RunData)
		var fp_ok: = (raw_gp.x <= BowlingMinigameHelper.MAX_LAUNCH_COL and not game_manager.grid_manager.get_cell(raw_gp.y, raw_gp.x).is_occupied) if is_bowl else bool(MultiCellHelper.can_place_footprint(game_manager.grid_manager, _hover_grid.y, _hover_grid.x, _active_plant, game_manager.environment_controller)["ok"])
		var can_place: = (stack_hint != "") or (fp_ok and bool(BrainTraitService.can_place_more_plants(game_manager, _active_plant)["ok"]))
		_hover_under_lift = false if is_conv else CarrierHelper.is_under_lift_hover(game_manager.grid_manager, _hover_grid, _active_plant)
		var base_cost: = 0 if is_conv else int(round(StatPipeline.get_plant_stat(_active_plant, "sun_cost", star, terrain, exp)))
		var disc_b: = BrainTraitService.get_placement_sun_discount(game_manager)
		var cost: = 0 if is_conv else maxi(0 if (disc_b > 0 or _active_plant.sun_cost <= 0) else mini(25, base_cost), base_cost - int(eff.get("cost_discount", 0)) - disc_b)
		_hover_valid = can_place and game_manager.can_afford_plant(cost)
		_ghost_sprite.position = _hover_world + (Vector2(0, 18) if _active_plant.plant_type == "trap" else (Vector2(0, 10) if _hover_under_lift else Vector2.ZERO))
		var h_hint: = (stack_hint if stack_hint != "" else CellSlotHelper.get_hover_hint(game_manager.grid_manager, _hover_grid, _active_plant)) if (_hover_valid and not is_bowl) else ""
		if h_hint != "": _refund_label.text = h_hint;_refund_label.position = _hover_world + Vector2(-32, -56);_refund_label.visible = true
		var valid_col: = Color(0.84, 0.86, 1.0, 0.8) if is_im else Color(0.85, 1.0, 0.85, 0.78)
		_ghost_sprite.modulate = valid_col if _hover_valid else Color(1.0, 0.42, 0.42, 0.65)
	else:
		_hover_valid = false
		_ghost_sprite.position = _mouse_pos
		_ghost_sprite.modulate = Color(0.84, 0.86, 1.0, 0.58) if is_im else Color(1, 1, 1, 0.55)


func _update_glove_preview(tac: TacticalController) -> void :
	_hover_valid = false; _hover_swap = false
	if _hover_in_grid and game_manager.grid_manager:
		_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
		_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x)
		if tac.picked_plant != null and is_instance_valid(tac.picked_plant) and tac.picked_plant.plant_data:
			var cell: = game_manager.grid_manager.get_cell(_hover_grid.y, _hover_grid.x)
			var is_main: = not CarrierHelper.is_carrier_plant(tac.picked_plant) and not CellSlotHelper.is_shell_plant(tac.picked_plant)
			var sw_ok: = cell != null and cell.is_occupied and bool(GloveSwapHelper.can_swap_cells(game_manager.grid_manager, tac.picked_origin, _hover_grid, game_manager.environment_controller)["ok"])
			var emp_ok: = cell != null and (bool(GloveSwapHelper.can_host_moved_main_plant(game_manager.grid_manager, cell, tac.picked_plant.plant_data, game_manager.environment_controller)["ok"]) if (is_main and not cell.is_occupied) else (cell.can_place_plant(tac.picked_plant.plant_data) and (game_manager.environment_controller == null or bool(game_manager.environment_controller.can_place_plant_eco(_hover_grid.y, _hover_grid.x, tac.picked_plant.plant_data).get("ok", true)))))
			_hover_swap = sw_ok; _hover_valid = (_hover_grid == tac.picked_origin) or sw_ok or emp_ok
		else:
			_hover_valid = bool(GloveSwapHelper.can_pick_plant(game_manager.grid_manager.get_plant_at(_hover_grid.y, _hover_grid.x) as PlantBase)["ok"])
	var mv_name := _inspect_ctrl.sync_tool_highlight(game_manager, false, true, tac.picked_plant != null, _hover_in_grid, _hover_grid)
	if mv_name != "" and tac.picked_plant == null:
		_refund_label.text = "移动：" + mv_name; _refund_label.position = _hover_world + Vector2(-36, -56); _refund_label.visible = true
	GloveVisuals.update_glove_sprites(_glove_sprite, _carried_sprite, _ghost_sprite, tac, _mouse_pos, _hover_in_grid, _hover_world, _hover_valid, _carry_sway, _pulse_time)

func _update_shovel_preview() -> void :
	_ghost_sprite.texture = VisualAssets.get_texture("res://assets/ui/shovel.png")
	_ghost_sprite.rotation = 0.0;_ghost_sprite.scale = Vector2(0.85, 0.85);_ghost_sprite.visible = true
	_ghost_sprite.position = _mouse_pos + Vector2(12, -12)
	if _hover_in_grid and game_manager.grid_manager:
		_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
		_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x)
		var target_plant: = game_manager.grid_manager.get_plant_at(_hover_grid.y, _hover_grid.x)
		_hover_valid = target_plant != null and is_instance_valid(target_plant)
		_ghost_sprite.modulate = Color(1.0, 0.55, 0.45, 0.92) if _hover_valid else Color(1, 1, 1, 0.68)
		var sh_name := _inspect_ctrl.sync_tool_highlight(game_manager, true, false, false, _hover_in_grid, _hover_grid)
		if _hover_valid and target_plant is PlantBase and target_plant.plant_data:
			var sc: = float(target_plant.get_meta("orig_sun_cost")) if target_plant.has_meta("orig_sun_cost") else StatPipeline.get_plant_stat(target_plant.plant_data, "sun_cost", target_plant.star_level, target_plant.cell_terrain, target_plant.exp_level)
			var r_ratio: float = TacticalItemEffects.get_shovel_refund_ratio(target_plant, RunData)
			var refund: = 0 if (bool(target_plant.get_meta("chaos_morphed", false)) or EnvAdaptItemEffects.is_temp_carrier(target_plant) or sc <= 0.0 or r_ratio <= 0.0) else maxi(5, int(round(sc * r_ratio)))
			_refund_label.text = ("铲除：%s +%d☀" % [sh_name, refund]) if refund > 0 else ("铲除：" + sh_name)
			_refund_label.position = _hover_world + Vector2(-42, -56); _refund_label.visible = true
	else:
		_hover_valid = false; _inspect_ctrl.clear_tool_highlight()

func _hide_tool_preview() -> void :
	_hover_in_grid = false;_active_plant = null;_is_shovel = false;_is_glove = false;_is_focus = false
	_inspect_ctrl.clear_tool_highlight()
	if _ghost_sprite: _ghost_sprite.visible = false
	if _carried_sprite: _carried_sprite.visible = false
	if _glove_sprite: _glove_sprite.visible = false
	if _refund_label: _refund_label.visible = false

func _hide_all() -> void :
	_hide_tool_preview()
	if bool(_lp.get("active", false)): _inspect_ctrl.cancel_press(_lp, game_manager)

func _is_in_lawn(pos: Vector2) -> bool:
	return RoofLayoutHelper.is_in_lawn_for(game_manager.grid_manager if game_manager != null else null, pos)


func _draw() -> void :
	var tac: = game_manager.tactical_controller if game_manager else null
	var has_picked: = tac != null and tac.picked_plant != null
	var orig_w: = Vector2.ZERO
	if has_picked and game_manager and game_manager.grid_manager:
		orig_w = game_manager.grid_manager.grid_to_world(tac.picked_origin.y, tac.picked_origin.x)
	var lp_t: = float(_lp.get("timer", 0.0))
	PreviewDrawHelper.draw_preview(self, {
		"lp_charging": bool(_lp.get("active", false)) and not bool(_lp.get("triggered", false)) and lp_t > 0.08, 
		"lp_world": _lp.get("world", Vector2.ZERO), 
		"lp_pct": clampf((lp_t - 0.08) / (LONG_PRESS_DURATION - 0.08), 0.0, 1.0), 
		"is_focus": _is_focus, "is_glove": _is_glove, "is_shovel": _is_shovel, 
		"hover_in_grid": _hover_in_grid, "hover_world": _hover_world, 
		"hover_grid": _hover_grid, "hover_valid": _hover_valid, 
		"mouse_pos": _mouse_pos, "active_plant": _active_plant, "active_star": _active_star, "hover_under_lift": _hover_under_lift, 
		"has_picked_plant": has_picked, "picked_origin_world": orig_w, "picked_origin_grid": (tac.picked_origin if has_picked else Vector2i(-1, -1)), "is_swap_hover": _hover_swap, "gm": game_manager, 
		"picked_pd": (tac.picked_plant.plant_data if (has_picked and is_instance_valid(tac.picked_plant)) else null), 
		"tree": get_tree(), "pulse_time": _pulse_time * 4.5, 
	})
