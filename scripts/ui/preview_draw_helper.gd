extends RefCounted
class_name PreviewDrawHelper

## 放置预览画布绘制辅助器（分离 CanvasItem._draw 逻辑，保持 PlacementPreview 精简）


static func begin_long_press(lp: Dictionary, gm: GameManager, gpos: Vector2i, mouse_pos: Vector2) -> void:
	if gm == null or gm.grid_manager == null:
		return
	var cell := gm.grid_manager.get_cell(gpos.y, gpos.x)
	if cell == null or cell.terrain_type == TerrainRule.TerrainType.GRASS:
		return
	lp["active"] = true
	lp["triggered"] = false
	lp["timer"] = 0.0
	lp["terrain"] = cell.terrain_type
	lp["world"] = gm.grid_manager.grid_to_world(gpos.y, gpos.x)
	lp["press_px"] = mouse_pos


static func cancel_long_press(lp: Dictionary, gm: GameManager) -> void:
	if bool(lp.get("triggered", false)) and gm and gm.hud and gm.hud.has_method("release_terrain_brief_info"):
		gm.hud.release_terrain_brief_info()
	lp["active"] = false
	lp["triggered"] = false
	lp["timer"] = 0.0


static func tick_long_press(lp: Dictionary, gm: GameManager, real_dt: float, cur_mouse: Vector2, hold_dur: float) -> void:
	if not bool(lp.get("active", false)):
		return
	var press_px: Vector2 = lp.get("press_px", Vector2.ZERO)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or cur_mouse.distance_to(press_px) > 46.0:
		cancel_long_press(lp, gm)
		return
	if bool(lp.get("triggered", false)):
		return
	var t := float(lp.get("timer", 0.0)) + real_dt
	lp["timer"] = t
	if t >= hold_dur:
		lp["triggered"] = true
		if gm and gm.hud and gm.hud.has_method("show_terrain_brief_info"):
			gm.hud.show_terrain_brief_info(int(lp.get("terrain", 0)))


static func draw_preview(canvas: CanvasItem, state: Dictionary) -> void:
	if bool(state.get("lp_charging", false)):
		var lp_world: Vector2 = state["lp_world"]
		var pct: float = float(state["lp_pct"])
		canvas.draw_arc(lp_world, 28.0, 0.0, TAU, 24, Color(1, 1, 1, 0.25), 3.0)
		canvas.draw_arc(lp_world, 28.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 24, Color(1.0, 0.88, 0.35, 0.92), 3.5)

	var hover_in_grid: bool = bool(state.get("hover_in_grid", false))
	var hover_world: Vector2 = state.get("hover_world", Vector2.ZERO)
	var hover_grid: Vector2i = state.get("hover_grid", Vector2i.ZERO)
	var hover_valid: bool = bool(state.get("hover_valid", false))
	var mouse_pos: Vector2 = state.get("mouse_pos", Vector2.ZERO)

	if bool(state.get("is_focus", false)) and hover_in_grid:
		canvas.draw_circle(mouse_pos, 110.0, Color(1.0, 0.25, 0.20, 0.10))
		canvas.draw_arc(mouse_pos, 32.0, 0.0, TAU, 28, Color(1.0, 0.30, 0.24, 0.95), 2.5)
		canvas.draw_line(mouse_pos + Vector2(-42, 0), mouse_pos + Vector2(42, 0), Color(1.0, 0.30, 0.24, 0.85), 2.0)
		canvas.draw_line(mouse_pos + Vector2(0, -42), mouse_pos + Vector2(0, 42), Color(1.0, 0.30, 0.24, 0.85), 2.0)
		return

	var is_glove: bool = bool(state.get("is_glove", false))
	if is_glove and bool(state.get("has_picked_plant", false)):
		var orig_w: Vector2 = state.get("picked_origin_world", Vector2.ZERO)
		canvas.draw_rect(Rect2(orig_w - GridManager.CELL_SIZE * 0.5 + Vector2(4, 4), GridManager.CELL_SIZE - Vector2(8, 8)), Color(0.45, 0.96, 0.92, 0.55), false, 2.0)

	var is_shovel: bool = bool(state.get("is_shovel", false))
	var active_plant: PlantData = state.get("active_plant", null) as PlantData
	if not hover_in_grid or (active_plant == null and not is_shovel and not is_glove):
		return

	var cell_rect := Rect2(hover_world - GridManager.CELL_SIZE * 0.5 + Vector2(2, 2), GridManager.CELL_SIZE - Vector2(4, 4))
	if is_glove:
		canvas.draw_rect(cell_rect, Color(0.28, 0.95, 0.90, 0.24) if hover_valid else Color(1.0, 0.32, 0.32, 0.20))
		canvas.draw_rect(cell_rect, Color(0.35, 1.0, 0.96, 0.95) if hover_valid else Color(1.0, 0.38, 0.32, 0.85), false, 2.5)
		return
	if is_shovel:
		canvas.draw_rect(cell_rect, Color(1.0, 0.35, 0.25, 0.32) if hover_valid else Color(0.6, 0.6, 0.6, 0.14))
		canvas.draw_rect(cell_rect, Color(1.0, 0.38, 0.25, 0.92) if hover_valid else Color(0.7, 0.7, 0.7, 0.45), false, 2.5)
		return

	canvas.draw_rect(cell_rect, Color(0.35, 1.0, 0.38, 0.22) if hover_valid else Color(1.0, 0.25, 0.25, 0.24))
	canvas.draw_rect(cell_rect, Color(0.45, 1.0, 0.45, 0.92) if hover_valid else Color(1.0, 0.32, 0.32, 0.92), false, 2.5)
	if active_plant.bomber_mode == "row_flame":
		canvas.draw_rect(Rect2(GridManager.GRID_START_X, GridManager.GRID_START_Y + float(hover_grid.y) * GridManager.CELL_SIZE.y + 6.0, float(GridManager.COLS) * GridManager.CELL_SIZE.x, GridManager.CELL_SIZE.y - 12.0), Color(1.0, 0.35, 0.18, 0.16))
	elif active_plant.bomber_mode == "area" and active_plant.explosion_range > 0.0:
		canvas.draw_circle(hover_world, active_plant.explosion_range, Color(1.0, 0.45, 0.25, 0.13))
		canvas.draw_arc(hover_world, active_plant.explosion_range, 0.0, TAU, 36, Color(1.0, 0.55, 0.25, 0.55), 2.0)
	elif active_plant.multi_lane:
		for dr: int in [-1, 0, 1]:
			var r: int = hover_grid.y + dr
			if r >= 0 and r < GridManager.ROWS:
				canvas.draw_rect(Rect2(hover_world.x, GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y + 18.0, 1080.0 - hover_world.x, GridManager.CELL_SIZE.y - 36.0), Color(0.45, 1.0, 0.45, 0.10))
	elif active_plant.attack_range > 0.0 and active_plant.attack_range < 900.0 and active_plant.plant_type == "attacker":
		canvas.draw_rect(Rect2(hover_world.x, hover_world.y - 14.0, active_plant.attack_range, 28.0), Color(0.75, 0.45, 1.0, 0.14))
