extends RefCounted
class_name PreviewDrawHelper




static func begin_long_press(lp: Dictionary, gm: GameManager, gpos: Vector2i, mouse_pos: Vector2) -> void :
	if gm == null or gm.grid_manager == null:
		return
	var p_entry: Dictionary = LawnPotionService.get_entry(gpos)
	var cell: Cell = gm.grid_manager.get_cell(gpos.y, gpos.x)
	var terrain_t: int = cell.terrain_type if cell != null else TerrainRule.TerrainType.GRASS
	if p_entry.is_empty() and terrain_t == TerrainRule.TerrainType.GRASS:
		if gm.hud != null:
			LawnPotionUiHelper.dismiss_potion_note(gm.hud)
			if gm.hud.terrain_hint_panel != null and gm.hud.terrain_hint_panel.has_inspect_card():
				gm.hud.terrain_hint_panel.hide_inspect_card()
		return
	lp["active"] = true
	lp["triggered"] = false
	lp["timer"] = 0.0
	lp["grid_pos"] = gpos
	lp["terrain"] = terrain_t
	lp["potion_id"] = str(p_entry.get("id", ""))
	lp["potion_puddle"] = bool(p_entry.get("is_puddle", false))
	lp["world"] = gm.grid_manager.grid_to_world(gpos.y, gpos.x)
	lp["press_px"] = mouse_pos


static func cancel_long_press(lp: Dictionary, gm: GameManager) -> void :
	if bool(lp.get("triggered", false)) and gm != null and gm.hud != null:
		if str(lp.get("potion_id", "")) != "":
			LawnPotionUiHelper.release_potion_note(gm.hud, LawnPotionUiHelper.NOTE_RELEASE_DISMISS_SEC)
		elif gm.hud.has_method("release_terrain_brief_info"):
			gm.hud.release_terrain_brief_info()
	lp["active"] = false
	lp["triggered"] = false
	lp["timer"] = 0.0
	lp["grid_pos"] = Vector2i(-1, -1)
	lp["potion_id"] = ""
	lp["potion_puddle"] = false
	lp["terrain"] = TerrainRule.TerrainType.GRASS


static func _is_menu_blocking(gm: GameManager) -> bool:
	if gm == null or gm.game_state != GameManager.GameState.PLAYING:
		return true
	if gm.get_tree() != null and gm.get_tree().paused:
		return true
	if gm.hud != null:
		if gm.hud.pause_menu != null and is_instance_valid(gm.hud.pause_menu) and gm.hud.pause_menu.visible:
			return true
		if gm.hud.settings_menu != null and is_instance_valid(gm.hud.settings_menu) and gm.hud.settings_menu.visible:
			return true
	return false


static func tick_long_press(lp: Dictionary, gm: GameManager, real_dt: float, cur_mouse: Vector2, hold_dur: float, pressed_override: int = -1) -> void :
	if not bool(lp.get("active", false)):
		return
	var press_px: Vector2 = lp.get("press_px", Vector2.ZERO)
	var is_held: bool = (pressed_override == 1) if pressed_override >= 0 else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var left_cell: bool = gm == null or gm.grid_manager == null or (not RoofLayoutHelper.is_in_lawn_for(gm.grid_manager, cur_mouse)) or (gm.grid_manager.world_to_grid(cur_mouse) != (lp.get("grid_pos", Vector2i(-1, -1)) as Vector2i))
	if _is_menu_blocking(gm) or (not is_held) or cur_mouse.distance_to(press_px) > 46.0 or left_cell:
		cancel_long_press(lp, gm)
		return
	if bool(lp.get("triggered", false)):
		return
	var t: float = float(lp.get("timer", 0.0)) + real_dt
	lp["timer"] = t
	if t >= hold_dur:
		lp["triggered"] = true
		var pid: String = str(lp.get("potion_id", ""))
		var terr: int = int(lp.get("terrain", TerrainRule.TerrainType.GRASS))
		if pid != "" and gm.hud != null:
			LawnPotionUiHelper.show_potion_note(gm.hud, pid, bool(lp.get("potion_puddle", false)), terr, true)
		elif gm.hud != null and gm.hud.has_method("show_terrain_brief_info"):
			gm.hud.show_terrain_brief_info(terr)


static func draw_preview(canvas: CanvasItem, state: Dictionary) -> void :
	if bool(state.get("lp_charging", false)):
		var lp_world: Vector2 = state["lp_world"]
		var pct: float = float(state["lp_pct"])
		canvas.draw_arc(lp_world, 28.0, 0.0, TAU, 24, Color(1, 1, 1, 0.25), 3.0)
		canvas.draw_arc(lp_world, 28.0, - PI * 0.5, - PI * 0.5 + TAU * pct, 24, Color(1.0, 0.88, 0.35, 0.92), 3.5)

	var hover_in_grid: bool = bool(state.get("hover_in_grid", false))
	var hover_world: Vector2 = state.get("hover_world", Vector2.ZERO)
	var hover_grid: Vector2i = state.get("hover_grid", Vector2i.ZERO)
	var hover_valid: bool = bool(state.get("hover_valid", false))
	var mouse_pos: Vector2 = state.get("mouse_pos", Vector2.ZERO)

	if bool(state.get("is_focus", false)):
		var tree: = state.get("tree", null) as SceneTree
		var pulse: = float(state.get("pulse_time", 0.0))
		var snapped: = FocusFireHelper.find_best_focus_zombie(tree, mouse_pos, 115.0, false) if hover_in_grid else null
		FocusFireHelper.draw_high_threat_highlights(canvas, tree, pulse, snapped)
		if hover_in_grid:
			var fpos: = (snapped as Node2D).position if snapped != null else mouse_pos
			var frow: = FocusFireHelper.get_target_row(snapped, fpos)
			if snapped != null:
				FocusFireHelper.draw_support_preview(canvas, tree, fpos, frow, pulse, true, 0.72)
			FocusFireHelper.draw_focus_target_marker(canvas, fpos, pulse, 1.0, true, snapped != null)
		return

	var is_glove: bool = bool(state.get("is_glove", false))
	if is_glove and bool(state.get("has_picked_plant", false)):
		var orig_w: Vector2 = state.get("picked_origin_world", Vector2.ZERO)
		canvas.draw_rect(Rect2(orig_w - GridManager.CELL_SIZE * 0.5 + Vector2(4, 4), GridManager.CELL_SIZE - Vector2(8, 8)), Color(0.45, 0.96, 0.92, 0.55), false, 2.0)

	var is_shovel: bool = bool(state.get("is_shovel", false))
	var active_plant: PlantData = state.get("active_plant", null) as PlantData
	var gm_ref: Node = state.get("gm", null) as Node
	var grid_pre: GridManager = (gm_ref.get("grid_manager") as GridManager) if gm_ref != null else null
	var has_picked_mob: bool = is_glove and bool(state.get("has_picked_plant", false))
	if PlatformProfile.is_mobile() and grid_pre != null and (active_plant != null or has_picked_mob):
		var hover_pd: PlantData = (state.get("picked_pd", null) as PlantData) if has_picked_mob else active_plant
		var hovered_hits: Array[Vector2i] = []
		if hover_in_grid:
			for h: Dictionary in LawnPotionHoverHelper.find_footprint_potion_hits(grid_pre, hover_grid, hover_pd):
				hovered_hits.append(h["gp"] as Vector2i)
		LawnPotionHoverHelper.draw_mobile_potion_pre_highlights(canvas, grid_pre, float(state.get("pulse_time", 0.0)), hovered_hits)
	if grid_pre != null and active_plant != null and not is_shovel and not is_glove:
		var env_c: Node = gm_ref.get("env_controller") as Node if gm_ref != null else null
		CellStackCardHighlightHelper.draw_card_context_highlights(canvas, grid_pre, active_plant, float(state.get("pulse_time", 0.0)), hover_grid if hover_in_grid else Vector2i(-1, -1), env_c)
	if not hover_in_grid or (active_plant == null and not is_shovel and not is_glove):
		return

	var grid_n: Node = gm_ref.get("grid_manager") as Node if gm_ref != null else null
	var roof: bool = RoofLayoutHelper.is_roof_active(grid_n)
	var cell_sz: Vector2 = RoofLayoutHelper.get_cell_size(grid_n)
	var cell_rect: = Rect2(hover_world - cell_sz * 0.5 + Vector2(2, 2), cell_sz - Vector2(4, 4))
	if is_glove:
		if roof: _draw_quad(canvas, RoofLayoutHelper.get_cell_quad(hover_grid.y, hover_grid.x, 2.0), Color(0.28, 0.95, 0.9, 0.24) if hover_valid else Color(1.0, 0.32, 0.32, 0.2), Color(0.35, 1.0, 0.96, 0.95) if hover_valid else Color(1.0, 0.38, 0.32, 0.85), 2.5)
		else:
			canvas.draw_rect(cell_rect, Color(0.28, 0.95, 0.9, 0.24) if hover_valid else Color(1.0, 0.32, 0.32, 0.2))
			canvas.draw_rect(cell_rect, Color(0.35, 1.0, 0.96, 0.95) if hover_valid else Color(1.0, 0.38, 0.32, 0.85), false, 2.5)
		var picked_pd: = state.get("picked_pd", null) as PlantData
		var g_info: Dictionary = {}
		if hover_valid and picked_pd != null and gm_ref != null:
			if bool(state.get("has_picked_plant", false)) and BrainTraitService.get_active_brain_id() == "tactician":
				GloveSwapHelper.draw_tactician_glove_preview(canvas, gm_ref, hover_grid, hover_world, state.get("picked_origin_grid", Vector2i(-1, -1)) as Vector2i, state.get("picked_origin_world", Vector2.ZERO) as Vector2, bool(state.get("is_swap_hover", false)), float(state.get("pulse_time", 0.0)))
			g_info = FamilySynergyFx.draw_placement_preview(canvas, gm_ref, picked_pd, hover_grid, hover_world, float(state.get("pulse_time", 0.0)))
			_draw_family_pill(canvas, hover_world, hover_grid.y, g_info)
		if bool(state.get("has_picked_plant", false)) and grid_n is GridManager:
			LawnPotionHoverHelper.draw_potion_hover_warning(canvas, grid_n as GridManager, hover_grid, hover_world, float(state.get("pulse_time", 0.0)), picked_pd)
		return
	if is_shovel:
		if roof: _draw_quad(canvas, RoofLayoutHelper.get_cell_quad(hover_grid.y, hover_grid.x, 2.0), Color(1.0, 0.35, 0.25, 0.32) if hover_valid else Color(0.6, 0.6, 0.6, 0.14), Color(1.0, 0.38, 0.25, 0.92) if hover_valid else Color(0.7, 0.7, 0.7, 0.45), 2.5)
		else:
			canvas.draw_rect(cell_rect, Color(1.0, 0.35, 0.25, 0.32) if hover_valid else Color(0.6, 0.6, 0.6, 0.14))
			canvas.draw_rect(cell_rect, Color(1.0, 0.38, 0.25, 0.92) if hover_valid else Color(0.7, 0.7, 0.7, 0.45), false, 2.5)
		return

	var under_lift: bool = bool(state.get("hover_under_lift", false)) and hover_valid
	var fp_sz: = cell_sz
	var is_bowl: = gm_ref != null and gm_ref.get("hud") != null and gm_ref.get("hud").get("conveyor_bar") != null and bool(gm_ref.get("hud").get("conveyor_bar").get("visible")) and str(gm_ref.get("hud").get("conveyor_bar").get("belt_mode")) == "wallnut_bowling"
	if is_bowl:
		var line_x: = RoofLayoutHelper.get_start_x(grid_n) + float(BowlingMinigameHelper.MAX_LAUNCH_COL + 1) * cell_sz.x
		canvas.draw_line(Vector2(line_x, GridManager.GRID_START_Y), Vector2(line_x, GridManager.GRID_START_Y + float(GridManager.ROWS) * cell_sz.y), Color(1.0, 0.3, 0.24, 0.72), 3.0)
	else:
		var fp: = MultiCellHelper.get_footprint(active_plant)
		fp_sz = Vector2(cell_sz.x * float(fp.x), cell_sz.y * float(fp.y))
	var plant_rect: = Rect2(hover_world - fp_sz * 0.5 + Vector2(2, 2), fp_sz - Vector2(4, 4))
	var p_fill: Color = (Color(0.28, 0.96, 0.9, 0.28) if under_lift else Color(0.35, 1.0, 0.38, 0.22)) if hover_valid else Color(1.0, 0.25, 0.25, 0.24)
	var p_edge: Color = (Color(0.35, 1.0, 0.96, 0.95) if under_lift else Color(0.45, 1.0, 0.45, 0.92)) if hover_valid else Color(1.0, 0.32, 0.32, 0.92)
	if roof and (is_bowl or MultiCellHelper.get_footprint(active_plant) == Vector2i.ONE):
		_draw_quad(canvas, RoofLayoutHelper.get_cell_quad(hover_grid.y, hover_grid.x, 2.0), p_fill, p_edge, 3.0 if under_lift else 2.5)
	else:
		canvas.draw_rect(plant_rect, p_fill)
		canvas.draw_rect(plant_rect, p_edge, false, 3.0 if under_lift else 2.5)
	if hover_valid and gm_ref != null:
		LastStandPlacementFeedback.draw_aim(canvas, gm_ref.get("grid_manager") as GridManager, plant_rect, active_plant)
	var a_star: int = int(state.get("active_star", 1))
	if active_plant.plant_id in ["torchwood", "plantern", "umbrella_leaf"]:
		var half_w: = 2 if (active_plant.plant_id == "umbrella_leaf" and a_star >= 4) else 1
		var fc: = Color(1.0, 0.58, 0.16, 0.16) if active_plant.plant_id == "torchwood" else (Color(1.0, 0.88, 0.28, 0.15) if active_plant.plant_id == "plantern" else Color(0.35, 0.95, 0.56, 0.16))
		var bc: = Color(1.0, 0.72, 0.25, 0.55) if active_plant.plant_id == "torchwood" else (Color(1.0, 0.92, 0.4, 0.55) if active_plant.plant_id == "plantern" else Color(0.45, 1.0, 0.65, 0.55))
		for dr: int in [-1, 0, 1]:
			for dc: int in range( - half_w, half_w + 1):
				var rr: = hover_grid.y + dr
				var cc: = hover_grid.x + dc
				if rr >= 0 and rr < GridManager.ROWS and cc >= 0 and cc < GridManager.COLS:
					var wc: = Vector2(GridManager.GRID_START_X + (float(cc) + 0.5) * GridManager.CELL_SIZE.x, GridManager.GRID_START_Y + (float(rr) + 0.5) * GridManager.CELL_SIZE.y)
					canvas.draw_rect(Rect2(wc - GridManager.CELL_SIZE * 0.5 + Vector2(5, 5), GridManager.CELL_SIZE - Vector2(10, 10)), fc)
					canvas.draw_rect(Rect2(wc - GridManager.CELL_SIZE * 0.5 + Vector2(5, 5), GridManager.CELL_SIZE - Vector2(10, 10)), bc, false, 1.5)
	if active_plant.plant_id == "plantern":
		var pr: = 320.0 if a_star >= 3 else 250.0
		canvas.draw_arc(hover_world, pr, 0.0, TAU, 40, Color(1.0, 0.9, 0.35, 0.65), 2.0)
	elif active_plant.plant_id == "magnet_shroom":
		canvas.draw_arc(hover_world, 300.0, 0.0, TAU, 40, Color(0.42, 0.88, 1.0, 0.58), 2.0)
		canvas.draw_arc(hover_world, 320.0, 0.0, TAU, 40, Color(0.75, 0.62, 1.0, 0.42), 1.5)
	elif active_plant.plant_id == "blover":
		canvas.draw_rect(Rect2(GridManager.GRID_START_X, GridManager.GRID_START_Y, float(GridManager.COLS) * GridManager.CELL_SIZE.x, float(GridManager.ROWS) * GridManager.CELL_SIZE.y), Color(0.45, 1.0, 0.72, 0.09))
	if active_plant.bomber_mode == "row_flame":
		canvas.draw_rect(Rect2(GridManager.GRID_START_X, GridManager.GRID_START_Y + float(hover_grid.y) * GridManager.CELL_SIZE.y + 6.0, float(GridManager.COLS) * GridManager.CELL_SIZE.x, GridManager.CELL_SIZE.y - 12.0), Color(1.0, 0.35, 0.18, 0.16))
	elif active_plant.bomber_mode in ["area", "mine", "doom_blast"] and active_plant.explosion_range > 0.0:
		var is_doom: = active_plant.bomber_mode == "doom_blast"
		canvas.draw_circle(hover_world, active_plant.explosion_range, Color(0.68, 0.28, 0.96, 0.14) if is_doom else Color(1.0, 0.45, 0.25, 0.13))
		canvas.draw_arc(hover_world, active_plant.explosion_range, 0.0, TAU, 40, Color(0.82, 0.44, 1.0, 0.66) if is_doom else Color(1.0, 0.55, 0.25, 0.55), 2.2 if is_doom else 2.0)
	elif active_plant.multi_lane:
		for dr: int in [-1, 0, 1]:
			var r: int = hover_grid.y + dr
			if r >= 0 and r < GridManager.ROWS:
				canvas.draw_rect(Rect2(hover_world.x, GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y + 18.0, 1080.0 - hover_world.x, GridManager.CELL_SIZE.y - 36.0), Color(0.45, 1.0, 0.45, 0.1))
	elif active_plant.attack_range > 0.0 and active_plant.attack_range < 900.0 and active_plant.plant_type == "attacker":
		canvas.draw_rect(Rect2(hover_world.x, hover_world.y - 14.0, active_plant.attack_range, 28.0), Color(0.75, 0.45, 1.0, 0.14))
	var f_info: Dictionary = {}
	if hover_valid and gm_ref != null and BrainTraitService.get_active_brain_id() == "monochrome":
		f_info = FamilySynergyFx.draw_placement_preview(canvas, gm_ref, active_plant, hover_grid, hover_world, float(state.get("pulse_time", 0.0)))
		_draw_family_pill(canvas, hover_world, hover_grid.y, f_info)
	if grid_n is GridManager:
		LawnPotionHoverHelper.draw_potion_hover_warning(canvas, grid_n as GridManager, hover_grid, hover_world, float(state.get("pulse_time", 0.0)), active_plant)


static func _draw_family_hover_inspect(canvas: CanvasItem, gm: Node) -> void :
	if gm == null or int(gm.get("game_state")) != GameManager.GameState.PLAYING:
		return
	var grid: = gm.get("grid_manager") as GridManager
	if grid == null or not (canvas is Node2D):
		return
	var mpos: = (canvas as Node2D).get_global_mouse_position()
	var max_x: = GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	var max_y: = GridManager.GRID_START_Y + float(GridManager.ROWS) * GridManager.CELL_SIZE.y
	if mpos.x < GridManager.GRID_START_X or mpos.x >= max_x or mpos.y < GridManager.GRID_START_Y or mpos.y >= max_y:
		return
	var gp: = grid.world_to_grid(mpos)
	var info: = FamilySynergyFx.get_hover_plant_summary(gm, gp)
	if not info.is_empty():
		_draw_family_pill(canvas, grid.grid_to_world(gp.y, gp.x), gp.y, info)


static func _draw_family_pill(canvas: CanvasItem, center: Vector2, row: int, info: Dictionary) -> void :
	if info.is_empty():
		return
	var txt: = str(info.get("text", ""))
	if txt == "":
		return
	var col: = info.get("color", Color(0.85, 0.96, 0.8)) as Color
	var font: = FontStyles.get_body_font()
	if font == null:
		return
	var fsz: = 12
	var tw: = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var pw: = clampf(tw + 18.0, 96.0, 290.0)
	var ph: = 22.0
	var py: = (center.y + 42.0) if row == 0 else (center.y - 68.0)
	var px: = clampf(center.x - pw * 0.5, 16.0, 1264.0 - pw)
	var rect: = Rect2(px, py, pw, ph)
	canvas.draw_rect(rect, Color(0.08, 0.08, 0.06, 0.88))
	canvas.draw_rect(rect, Color(col.r, col.g, col.b, 0.92), false, 1.5)
	canvas.draw_string(font, Vector2(px, py + 15.5), txt, HORIZONTAL_ALIGNMENT_CENTER, pw, fsz, col)


static func _draw_quad(canvas: CanvasItem, quad: PackedVector2Array, fill_col: Color, edge_col: Color, width: float) -> void :
	if quad.size() < 4:
		return
	canvas.draw_colored_polygon(quad, fill_col)
	var closed: = PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]])
	canvas.draw_polyline(closed, edge_col, width)
