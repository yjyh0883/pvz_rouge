extends Node2D
class_name IZombiePlacementHelper



var manager: Node = null
var selected_zombie_id: String = ""
var white_line_col: int = IZombieMode.WHITE_LINE_COL
var _hover_world: Vector2 = Vector2(-1000.0, -1000.0)
var _hover_valid_cell: bool = false
var _hover_grid: Vector2i = Vector2i(-1, -1)


func _ready() -> void :
	z_index = 6


func set_selected_zombie(zombie_id: String) -> void :
	selected_zombie_id = zombie_id
	queue_redraw()


func toggle_grave_drop() -> void :
	var battle: IZombieGameManager = manager as IZombieGameManager
	if battle != null and battle.stage_state == IZombieGameManager.StageState.PLAYING\
	and battle.current_sun >= IZombieGraveDrop.SUN_COST and IZombieRogueRuntime.grave_drop_cd_remaining <= 0.0:
		battle.toggle_select_card(IZombieGraveDrop.SELECTION_ID)


func _process(_delta: float) -> void :
	if manager == null:
		return
	var mp: = get_global_mouse_position()
	if mp != _hover_world:
		_hover_world = mp
		var in_y: = mp.y >= GridManager.GRID_START_Y and mp.y < GridManager.GRID_START_Y + GridManager.ROWS * GridManager.CELL_SIZE.y
		var in_x: = mp.x >= GridManager.GRID_START_X and mp.x < GridManager.GRID_START_X + GridManager.COLS * GridManager.CELL_SIZE.x + 80.0
		_hover_valid_cell = in_x and in_y
		if _hover_valid_cell:
			var col: = clampi(int((mp.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
			var row: = clampi(int((mp.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1)
			_hover_grid = Vector2i(col, row)
		else:
			_hover_grid = Vector2i(-1, -1)
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void :
	if manager == null or not IZombieMode.is_active():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ek: = event as InputEventKey
		if ek.keycode == KEY_ESCAPE:
			selected_zombie_id = ""
			if manager.has_method("select_card"):
				manager.call("select_card", "")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if ek.keycode == KEY_SPACE:
			if manager.has_method("cycle_speed"):
				manager.call("cycle_speed")
			get_viewport().set_input_as_handled()
			return
		if ek.keycode == KEY_Q:
			if manager.has_method("activate_horn"):
				manager.call("activate_horn")
			get_viewport().set_input_as_handled()
			return
		if ek.keycode == KEY_R:
			toggle_grave_drop()
			get_viewport().set_input_as_handled()
			return
		for card in IZombieCatalog.CARDS:
			if int(card.get("keycode", 0)) == ek.keycode:
				var zid: = str(card.get("zombie_id", ""))
				var current_hand: Array[String] = manager.get("hand_ids")
				if zid == "polevault" and IZombieLabRuntime.FUSION_ID in current_hand:
					zid = IZombieLabRuntime.FUSION_ID
				if zid not in current_hand:
					return
				var next_id: = "" if selected_zombie_id == zid else zid
				selected_zombie_id = next_id
				if manager.has_method("select_card"):
					manager.call("select_card", next_id)
				queue_redraw()
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseButton and event.pressed:
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			selected_zombie_id = ""
			if manager.has_method("select_card"):
				manager.call("select_card", "")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if selected_zombie_id == IZombieGraveDrop.SELECTION_ID:
				IZombieGraveDrop.try_cast(manager as IZombieGameManager, get_global_mouse_position())
				get_viewport().set_input_as_handled()
				queue_redraw()
				return
			if (selected_zombie_id == "" or mb.shift_pressed) and _try_manual_detonate_jack(mb.position):
				get_viewport().set_input_as_handled()
				return
			if selected_zombie_id != "" and manager.has_method("try_deploy_zombie"):
				var res: Dictionary = manager.call("try_deploy_zombie", selected_zombie_id, mb.position) as Dictionary
				if bool(res.get("ok", false)):
					get_viewport().set_input_as_handled()
				queue_redraw()


func _try_manual_detonate_jack(world_pos: Vector2) -> bool:
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var zd: = z.get("zombie_data") as ZombieData
		if zd != null and zd.zombie_id == "jackinthebox":
			var st: Variant = z.get("trait_state")
			if st is Dictionary and not bool((st as Dictionary).get("opening", false)):
				if z.position.distance_to(world_pos) <= 44.0:
					(st as Dictionary)["iz_manual_detonate"] = true
					FeedbackFX.spawn_floating_text(manager, z.position + Vector2(0, -56), "引爆!", Color(1.0, 0.72, 0.22), 16)
					return true
	return false


func _get_grid_manager() -> GridManager:
	return manager.get("grid_manager") as GridManager if manager != null else null


func _is_row_locked(row: int) -> bool:
	if manager == null or not manager.has_method("is_row_locked"):
		return false
	return bool(manager.call("is_row_locked", row))


func _find_rightmost_plant(row: int, defensive_only: bool = false) -> Node2D:
	var grid: = _get_grid_manager()
	if grid == null:
		return null
	var best: Node2D = null
	var best_x: = -1.0
	for p_v in grid.get_plants_in_row(row):
		var p: = p_v as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		if defensive_only and not IZombieCombatHooks.is_defensive_ladder_plant(p):
			continue
		if p.position.x > best_x:
			best_x = p.position.x
			best = p
	return best


func _draw() -> void :
	var start_y: = GridManager.GRID_START_Y
	var end_y: = GridManager.GRID_START_Y + GridManager.ROWS * GridManager.CELL_SIZE.y
	var line_x: = GridManager.GRID_START_X + float(white_line_col) * GridManager.CELL_SIZE.x
	var right_x: = GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x


	for r in range(GridManager.ROWS):
		if _is_row_locked(r):
			var ry: = start_y + float(r) * GridManager.CELL_SIZE.y
			var rect: = Rect2(line_x, ry + 2.0, right_x - line_x, GridManager.CELL_SIZE.y - 4.0)
			draw_rect(rect, Color(0.14, 0.22, 0.16, 0.5), true)
			draw_rect(rect, Color(0.55, 0.85, 0.58, 0.35), false, 2.0)
			draw_string(ThemeDB.fallback_font, Vector2(line_x + 145.0, ry + 64.0), "✓ 已清空", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.84, 0.98, 0.82, 0.85))


	draw_line(Vector2(line_x + 2.0, start_y), Vector2(line_x + 2.0, end_y), Color(0.0, 0.0, 0.0, 0.35), 4.0)
	var y_pos: = start_y
	while y_pos < end_y:
		var seg_end: = minf(y_pos + 18.0, end_y)
		draw_line(Vector2(line_x, y_pos), Vector2(line_x, seg_end), Color(0.98, 0.98, 0.92, 0.94), 3.5)
		y_pos += 30.0
	draw_string(ThemeDB.fallback_font, Vector2(line_x + 8.0, start_y + 18.0), "投放线 ▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.96, 0.72, 0.92))


	if selected_zombie_id == "" or not _hover_valid_cell:
		return
	var row: = _hover_grid.y
	var col: = _hover_grid.x
	var aiming_grave: bool = selected_zombie_id == IZombieGraveDrop.SELECTION_ID
	var locked: = _is_row_locked(row)
	var can_place: = IZombieGraveDrop.can_target(manager as IZombieGameManager, _hover_grid) if aiming_grave else col >= white_line_col and not locked
	var cell_rect: = Rect2(
		GridManager.GRID_START_X + float(col) * GridManager.CELL_SIZE.x, 
		GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y, 
		GridManager.CELL_SIZE.x, 
		GridManager.CELL_SIZE.y
	)
	var fill_col: = Color(0.32, 0.96, 0.56, 0.24) if can_place else Color(0.98, 0.28, 0.24, 0.28)
	var rim_col: = Color(0.55, 1.0, 0.68, 0.85) if can_place else Color(1.0, 0.38, 0.34, 0.9)
	draw_rect(cell_rect, fill_col, true)
	draw_rect(cell_rect, rim_col, false, 2.5)
	if aiming_grave:
		var grave: Texture2D = TerrainTileVisuals.get_grave_texture(_hover_grid)
		if grave != null:
			draw_texture_rect(grave, Rect2(cell_rect.get_center() - Vector2(28.0, 38.0), Vector2(56.0, 76.0)), false, Color(1, 1, 1, 0.78 if can_place else 0.35))
		return

	var portrait: = ZombieVisualAssets.get_zombie_portrait(selected_zombie_id)
	if portrait != null:
		var dest: = Rect2(cell_rect.get_center() - Vector2(34, 42), Vector2(68, 76))
		draw_texture_rect(portrait, dest, false, Color(1.0, 1.0, 1.0, 0.62 if can_place else 0.32))

	if can_place:
		_draw_special_preview(selected_zombie_id, row, col, cell_rect.get_center())
		var cinfo: = IZombieRogueCatalog.get_any_card(selected_zombie_id)
		if not cinfo.is_empty():
			draw_string(ThemeDB.fallback_font, Vector2(cell_rect.position.x + 6.0, cell_rect.end.y - 6.0), str(cinfo.get("role", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.96, 0.72, 0.92))


func _draw_special_preview(zid: String, row: int, col: int, center: Vector2) -> void :
	match zid:
		"polevault", "pogo", IZombieLabRuntime.FUSION_ID:
			var target: = _find_rightmost_plant(row, false)
			if target != null:
				var pd: = target.get("plant_data") as PlantData
				var blocked: = pd != null and pd.plant_id in ["tall_nut", "giant_wallnut"]
				var arc_col: = Color(1.0, 0.28, 0.28, 0.9) if blocked else Color(0.45, 0.95, 1.0, 0.88)
				var start_p: = Vector2(target.position.x + 48.0, center.y)
				var end_p: = Vector2(maxf(90.0, target.position.x - 62.0), center.y)
				var pts: = PackedVector2Array()
				for i in range(13):
					var t: = float(i) / 12.0
					pts.append(Vector2(lerpf(start_p.x, end_p.x, t), center.y - sin(t * PI) * 46.0))
				draw_polyline(pts, arc_col, 3.0)
				if blocked:
					draw_line(target.position + Vector2(-20, -20), target.position + Vector2(20, 20), arc_col, 4.0)
					draw_line(target.position + Vector2(20, -20), target.position + Vector2(-20, 20), arc_col, 4.0)
				else:
					draw_circle(end_p, 8.0, arc_col)
		"digger":
			var emerge_x: = GridManager.GRID_START_X + 28.0
			var ey: = GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
			draw_dashed_line(Vector2(center.x, ey + 18.0), Vector2(emerge_x, ey + 18.0), Color(0.95, 0.78, 0.36, 0.85), 3.0, 10.0)
			draw_arc(Vector2(emerge_x, ey), 26.0, 0.0, TAU, 24, Color(1.0, 0.84, 0.28, 0.92), 3.0)
			draw_line(Vector2(emerge_x + 12.0, ey - 10.0), Vector2(emerge_x + 56.0, ey - 10.0), Color(0.5, 1.0, 0.58, 0.92), 3.5)
			draw_string(ThemeDB.fallback_font, Vector2(emerge_x - 16.0, ey - 32.0), "破土右清", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.88, 0.42))
		"dancing":
			var offs: = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
			for o: Vector2i in offs:
				var nr: = row + o.y
				var nc: = col + o.x
				if nr < 0 or nr >= GridManager.ROWS or nc < 0 or nc >= GridManager.COLS:
					continue
				var rc: = Rect2(
					GridManager.GRID_START_X + float(nc) * GridManager.CELL_SIZE.x + 8.0, 
					GridManager.GRID_START_Y + float(nr) * GridManager.CELL_SIZE.y + 8.0, 
					GridManager.CELL_SIZE.x - 16.0, 
					GridManager.CELL_SIZE.y - 16.0
				)
				draw_rect(rc, Color(0.84, 0.45, 1.0, 0.22), true)
				draw_rect(rc, Color(0.9, 0.62, 1.0, 0.82), false, 2.5)
		"ladder":
			var def_p: = _find_rightmost_plant(row, true)
			if def_p != null:
				var box: = Rect2(def_p.position - Vector2(44, 48), Vector2(88, 96))
				draw_rect(box, Color(1.0, 0.86, 0.24, 0.22), true)
				draw_rect(box, Color(1.0, 0.9, 0.3, 0.95), false, 3.5)
				draw_string(ThemeDB.fallback_font, def_p.position + Vector2(-28, -54), "搭梯目标", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.92, 0.38))
		"jackinthebox":
			var target_j: = _find_rightmost_plant(row, false)
			var blast_pos: = target_j.position if target_j != null else center
			draw_circle(blast_pos, 155.0, Color(1.0, 0.54, 0.16, 0.16))
			draw_arc(blast_pos, 155.0, 0.0, TAU, 36, Color(1.0, 0.64, 0.22, 0.9), 3.0)
			draw_string(ThemeDB.fallback_font, blast_pos + Vector2(-42, -8), "3×3 爆破", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.86, 0.44))
		"balloon":
			var ey: = GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 - 24.0
			draw_dashed_line(center + Vector2(0, -24), Vector2(104.0, ey), Color(0.55, 0.92, 1.0, 0.88), 3.0, 12.0)
			var grid: = _get_grid_manager()
			if grid != null:
				for p_v in grid.get_all_plants():
					var p: = p_v as Node2D
					if p == null or not is_instance_valid(p):
						continue
					var pd: = p.get("plant_data") as PlantData
					if pd == null or not IZombieCombatHooks.is_anti_air_plant_id(pd.plant_id):
						continue
					var pg: Vector2i = p.get("grid_pos") if p.get("grid_pos") is Vector2i else Vector2i(-1, -1)
					if pd.plant_id == "cattail" or pg.y == row:
						draw_arc(p.position, 44.0, 0.0, TAU, 24, Color(1.0, 0.26, 0.22, 0.92), 3.5)
						draw_string(ThemeDB.fallback_font, p.position + Vector2(-18, -48), "防空!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.42, 0.36))
