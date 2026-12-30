extends Node2D
class_name ZenToolController

## 禅境花园战斗手势控制器（绿色水壶单格 / 黄金水壶 2×2 Reticle / 肥料超频 / 除虫喷雾 3×3 净化缓速）

const WATER_CD := 8.0
const FERT_CD := 25.0
const SPRAY_CD := 15.0
const SPRAY_ZOMBIE_DMG := 0.0
const SPRAY_SLOW_AMT := 0.25
const SPRAY_SLOW_DUR := 3.0
const ITEM_BY_TOOL := {"water": "gold_watering_can", "fertilizer": "zen_fertilizer", "spray": "zen_bug_spray", "planter": "folding_planter"}

const TEX_WATER := "res://assets/ui/zen_tools/watering_can.png"
const TEX_WATER_GOLD := "res://assets/ui/zen_tools/watering_can_gold.png"
const TEX_RETICLE := "res://assets/ui/zen_tools/gold_reticle.png"
const TEX_FERT := "res://assets/ui/zen_tools/fertilizer.png"
const TEX_SPRAY := "res://assets/ui/zen_tools/bug_spray.png"
const TEX_WATER_DROP := "res://assets/ui/zen_tools/water_particle.png"

var game_manager: GameManager = null
var active_tool: String = ""
var cds: Dictionary = {"water": 0.0, "fertilizer": 0.0, "spray": 0.0, "planter": 0.0}
var max_cds: Dictionary = {"water": WATER_CD, "fertilizer": FERT_CD, "spray": SPRAY_CD, "planter": 0.1}

var _cursor_sp: Sprite2D = null
var _reticle_sp: Sprite2D = null
var _hover_in_grid: bool = false
var _hover_grid: Vector2i = Vector2i.ZERO
var _mouse_pos: Vector2 = Vector2.ZERO
var _pulse: float = 0.0


func _ready() -> void:
	z_index = 49
	add_to_group("zen_tool_controller")
	_reticle_sp = Sprite2D.new()
	_reticle_sp.texture = VisualAssets.get_texture(TEX_RETICLE)
	_reticle_sp.visible = false
	_reticle_sp.z_index = 1
	add_child(_reticle_sp)

	_cursor_sp = Sprite2D.new()
	_cursor_sp.visible = false
	_cursor_sp.z_index = 2
	add_child(_cursor_sp)


func is_golden_can() -> bool:
	return "gold_watering_can" in RunData.owned_items
func has_tool(tool_id: String) -> bool:
	if tool_id == "water" and ("zen_watering_can" in RunData.owned_items): return true
	var iid := str(ITEM_BY_TOOL.get(tool_id, ""))
	return iid != "" and (iid in RunData.owned_items)
func has_any_tool() -> bool:
	return has_tool("water") or has_tool("fertilizer") or has_tool("spray") or has_tool("planter")


func toggle_tool(tool_id: String) -> void:
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING or not has_tool(tool_id):
		return
	if active_tool == tool_id:
		cancel_tool()
		return
	if tool_id == "planter" and EnvAdaptItemEffects.get_planter_remaining() <= 0:
		_toast("本场栽培篮次数已用尽", Color(1.0, 0.72, 0.38)); return
	var cd_rem := float(cds.get(tool_id, 0.0))
	if cd_rem > 0.05:
		_toast("道具冷却中 (%.1fs)" % cd_rem, Color(0.78, 0.90, 1.0))
		return
	game_manager.cancel_active_tool()
	active_tool = tool_id
	queue_redraw()


func cancel_tool() -> void:
	active_tool = ""
	if _cursor_sp: _cursor_sp.visible = false
	if _reticle_sp: _reticle_sp.visible = false
	queue_redraw()


func get_water_target_cells(grid_pos: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if grid_pos.x < 0 or grid_pos.x >= GridManager.COLS or grid_pos.y < 0 or grid_pos.y >= GridManager.ROWS:
		return out
	if not is_golden_can():
		out.append(grid_pos)
		return out
	var c0 := clampi(grid_pos.x, 0, GridManager.COLS - 2)
	var r0 := clampi(grid_pos.y, 0, GridManager.ROWS - 2)
	for dr in range(2):
		for dc in range(2):
			out.append(Vector2i(c0 + dc, r0 + dr))
	return out


func apply_tool_at(grid_pos: Vector2i) -> Dictionary:
	if active_tool == "" or game_manager == null or game_manager.grid_manager == null:
		return {"ok": false}
	var tool_used := active_tool
	var grid := game_manager.grid_manager
	match tool_used:
		"water":
			return _apply_water_at(grid, grid_pos)
		"fertilizer":
			return _apply_fertilizer_at(grid, grid_pos)
		"spray":
			return _apply_spray_at(grid, grid_pos)
		"planter": return EnvAdaptUiHelper.apply_planter_tool(self, grid_pos)
	return {"ok": false}


func _apply_water_at(grid: GridManager, grid_pos: Vector2i) -> Dictionary:
	var targets := get_water_target_cells(grid_pos)
	var plants: Array[PlantBase] = []
	for gp in targets:
		_collect_cell_plants(grid.get_cell(gp.y, gp.x), plants)
	if plants.is_empty():
		_toast("目标区域内没有可浇水的植物", Color(0.95, 0.85, 0.50))
		return {"ok": false}
	var golden := is_golden_can()
	for p in plants:
		PlantNeedBubble.apply_water(p, golden)
		_spawn_droplets(p.position)
	var center := _calc_cells_center(grid, targets)
	FeedbackFX.spawn_ring_burst(game_manager, center, Color(1.0, 0.90, 0.35, 0.9) if golden else Color(0.45, 0.90, 1.0, 0.9), 76.0 if golden else 44.0, 0.30)
	FeedbackFX.spawn_floating_text(game_manager, center + Vector2(0, -26), "黄金浇灌×%d!" % plants.size() if golden else "滋润回血!", Color(0.55, 0.96, 1.0), 15)
	Sfx.play("watering", 0.05); UnlockService.add_stat("total_zen_uses", 1, false)
	var wcd := WATER_CD * (0.85 if golden else 1.0) * (0.85 if golden and ("zen_watering_can" in RunData.owned_items) else 1.0) * VitalityItemEffects.get_cd_mult(RunData); cds["water"] = wcd; max_cds["water"] = wcd
	cancel_tool()
	return {"ok": true, "tool": "water", "affected": plants.size(), "golden": golden}


func _apply_fertilizer_at(grid: GridManager, grid_pos: Vector2i) -> Dictionary:
	var p := grid.get_plant_at(grid_pos.y, grid_pos.x) as PlantBase
	if p == null or not is_instance_valid(p) or not p.is_active:
		_toast("请点击需要施肥的植物", Color(0.95, 0.85, 0.50))
		return {"ok": false}
	PlantNeedBubble.apply_fertilizer(p)
	FeedbackFX.spawn_ring_burst(game_manager, p.position, Color(1.0, 0.86, 0.25, 0.95), 54.0, 0.32)
	FeedbackFX.spawn_floating_text(game_manager, p.position + Vector2(0, -28), "超频爆发", Color(1.0, 0.92, 0.35), 16)
	Sfx.play("fertilizer", 0.05); UnlockService.add_stat("total_zen_uses", 1, false)
	cds["fertilizer"] = FERT_CD * VitalityItemEffects.get_cd_mult(RunData)
	cancel_tool()
	return {"ok": true, "tool": "fertilizer", "affected": 1}


func _apply_spray_at(grid: GridManager, grid_pos: Vector2i) -> Dictionary:
	var plants: Array[PlantBase] = []
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			var rr := grid_pos.y + dr
			var cc := grid_pos.x + dc
			if rr >= 0 and rr < GridManager.ROWS and cc >= 0 and cc < GridManager.COLS:
				_collect_cell_plants(grid.get_cell(rr, cc), plants)
	for p in plants:
		PlantNeedBubble.apply_spray_cleanse(p)
	var min_x := GridManager.GRID_START_X + float(maxi(0, grid_pos.x - 1)) * GridManager.CELL_SIZE.x - 12.0
	var max_x := GridManager.GRID_START_X + float(mini(GridManager.COLS, grid_pos.x + 2)) * GridManager.CELL_SIZE.x + 12.0
	var min_y := GridManager.GRID_START_Y + float(maxi(0, grid_pos.y - 1)) * GridManager.CELL_SIZE.y - 12.0
	var max_y := GridManager.GRID_START_Y + float(mini(GridManager.ROWS, grid_pos.y + 2)) * GridManager.CELL_SIZE.y + 12.0
	var z_cnt := 0
	var tree := get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("zombies"):
			var z := n as ZombieBase
			if z != null and is_instance_valid(z) and z.is_active and z.position.x >= min_x and z.position.x <= max_x and z.position.y >= min_y and z.position.y <= max_y:
				if SPRAY_ZOMBIE_DMG > 0.0: z.take_damage(SPRAY_ZOMBIE_DMG, "trap")
				if is_instance_valid(z) and z.is_active: z.apply_slow(SPRAY_SLOW_AMT, SPRAY_SLOW_DUR, "tactical")
				z_cnt += 1
	var center := grid.grid_to_world(grid_pos.y, grid_pos.x)
	FeedbackFX.spawn_ring_burst(game_manager, center, Color(0.42, 1.0, 0.56, 0.90), 96.0, 0.34)
	FeedbackFX.spawn_floating_text(game_manager, center + Vector2(0, -28), "净除喷雾! 护%d 缓%d" % [plants.size(), z_cnt], Color(0.55, 1.0, 0.65), 15)
	Sfx.play("bugspray", 0.05); UnlockService.add_stat("total_zen_uses", 1, false)
	cds["spray"] = SPRAY_CD * VitalityItemEffects.get_cd_mult(RunData)
	cancel_tool()
	return {"ok": true, "tool": "spray", "plants": plants.size(), "zombies": z_cnt}


func _collect_cell_plants(cell: Cell, out: Array[PlantBase]) -> void:
	if cell == null: return
	for n in [cell.current_plant, cell.carrier_plant, cell.shell_plant]:
		if n is PlantBase and is_instance_valid(n) and (n as PlantBase).is_active and not (n in out): out.append(n as PlantBase)


func _calc_cells_center(grid: GridManager, cells: Array[Vector2i]) -> Vector2:
	var acc := Vector2.ZERO
	for c in cells: acc += grid.grid_to_world(c.y, c.x)
	return acc / float(maxi(1, cells.size()))


func _spawn_droplets(pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var tex := VisualAssets.get_texture(TEX_WATER_DROP)
	if tex == null:
		return
	for i in range(4):
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.position = pos + Vector2(randf_range(-16, 16), randf_range(-24, -8))
		sp.scale = Vector2(0.85, 0.85)
		sp.z_index = 12
		game_manager.add_child(sp)
		var tw := sp.create_tween().set_parallel(true)
		tw.tween_property(sp, "position", sp.position + Vector2(randf_range(-22, 22), randf_range(16, 30)), 0.36)
		tw.tween_property(sp, "modulate:a", 0.0, 0.36)
		tw.chain().tween_callback(sp.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if active_tool == "" or game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel_tool(); get_viewport().set_input_as_handled(); return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var mpos := get_canvas_transform().affine_inverse() * mb.position
			if _is_in_lawn(mpos) and game_manager.grid_manager:
				apply_tool_at(game_manager.grid_manager.world_to_grid(mpos))
				get_viewport().set_input_as_handled()
			elif MobileTouchHelper.try_cancel_on_blank_tap(game_manager, mpos, mb.position):
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	_pulse += real_dt * 4.5
	for k in cds:
		if float(cds[k]) > 0.0:
			cds[k] = maxf(0.0, float(cds[k]) - real_dt)
	if active_tool == "":
		return
	_mouse_pos = get_global_mouse_position()
	_hover_in_grid = _is_in_lawn(_mouse_pos)
	if _hover_in_grid and game_manager and game_manager.grid_manager:
		_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
	_sync_cursor_visuals()
	queue_redraw()


func _sync_cursor_visuals() -> void:
	if _cursor_sp == null: return
	if active_tool == "planter": EnvAdaptUiHelper.sync_planter_cursor(_cursor_sp, _mouse_pos, _hover_in_grid); return
	var tex_p := (TEX_WATER_GOLD if is_golden_can() else TEX_WATER) if active_tool == "water" else (TEX_FERT if active_tool == "fertilizer" else TEX_SPRAY)
	_cursor_sp.texture = VisualAssets.get_texture(tex_p)
	_cursor_sp.position = _mouse_pos + Vector2(16, -16)
	_cursor_sp.rotation = -0.35 if _hover_in_grid else 0.0
	_cursor_sp.scale = Vector2(0.76, 0.76)
	_cursor_sp.visible = true
	if _reticle_sp:
		var show_gold := active_tool == "water" and is_golden_can() and _hover_in_grid and game_manager and game_manager.grid_manager
		_reticle_sp.visible = show_gold
		if show_gold:
			_reticle_sp.position = _calc_cells_center(game_manager.grid_manager, get_water_target_cells(_hover_grid))
			var s := 1.12 + 0.04 * sin(_pulse)
			_reticle_sp.scale = Vector2(s, s * 1.10)


func _draw() -> void:
	if active_tool == "" or not _hover_in_grid or game_manager == null or game_manager.grid_manager == null:
		return
	var grid := game_manager.grid_manager
	if active_tool == "water":
		var col := Color(1.0, 0.88, 0.25) if is_golden_can() else Color(0.40, 0.90, 1.0)
		for gp in get_water_target_cells(_hover_grid):
			_draw_cell_box(grid.grid_to_world(gp.y, gp.x), col)
	elif active_tool == "fertilizer":
		_draw_cell_box(grid.grid_to_world(_hover_grid.y, _hover_grid.x), Color(1.0, 0.84, 0.28))
	elif active_tool == "spray":
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				var rr := _hover_grid.y + dr
				var cc := _hover_grid.x + dc
				if rr >= 0 and rr < GridManager.ROWS and cc >= 0 and cc < GridManager.COLS:
					_draw_cell_box(grid.grid_to_world(rr, cc), Color(0.45, 1.0, 0.58))
	elif active_tool == "planter": EnvAdaptUiHelper.draw_planter_preview(self, game_manager, grid, _hover_grid)


func _draw_cell_box(wpos: Vector2, col: Color) -> void:
	var r := Rect2(wpos - GridManager.CELL_SIZE * 0.5 + Vector2(4, 4), GridManager.CELL_SIZE - Vector2(8, 8))
	draw_rect(r, Color(col.r, col.g, col.b, 0.20))
	draw_rect(r, Color(col.r, col.g, col.b, 0.90), false, 2.2)


func _is_in_lawn(pos: Vector2) -> bool:
	return RoofLayoutHelper.is_in_lawn_for(game_manager.grid_manager if game_manager != null else null, pos)


func _toast(msg: String, col: Color) -> void:
	if game_manager and game_manager.hud and game_manager.hud.has_method("show_toast"):
		game_manager.hud.show_toast(msg, col)
