extends Node2D
class_name PlacementPreview

## 跟手预览与战术交互派发（植物卡 / 铲子 / 手套移位 / 集火准星，z_index=48）

var game_manager: GameManager = null
var _ghost_sprite: Sprite2D = null
var _refund_label: Label = null
var _hover_valid: bool = false
var _hover_in_grid: bool = false
var _hover_grid: Vector2i = Vector2i.ZERO
var _hover_world: Vector2 = Vector2.ZERO
var _mouse_pos: Vector2 = Vector2.ZERO
var _active_plant: PlantData = null
var _is_shovel: bool = false
var _is_glove: bool = false
var _is_focus: bool = false


func _ready() -> void:
	z_index = 48
	_ghost_sprite = Sprite2D.new()
	_ghost_sprite.visible = false
	_ghost_sprite.modulate = Color(1, 1, 1, 0.72)
	add_child(_ghost_sprite)

	_refund_label = Label.new()
	_refund_label.visible = false
	_refund_label.add_theme_font_size_override("font_size", 14)
	_refund_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_refund_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	_refund_label.add_theme_constant_override("outline_size", 3)
	add_child(_refund_label)


func _unhandled_input(event: InputEvent) -> void:
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	var mouse_pos: Vector2 = get_global_mouse_position()
	var in_lawn := _is_in_lawn(mouse_pos)
	var hud := game_manager.hud
	var slot_idx: int = hud.get_selected_slot() if hud and hud.has_method("get_selected_slot") else -1
	var tac := game_manager.tactical_controller
	var has_tac_mode: bool = tac != null and (tac.glove_mode or tac.focus_mode)

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if game_manager.is_shovel_mode or slot_idx >= 0 or has_tac_mode:
			game_manager.cancel_active_tool()
			get_viewport().set_input_as_handled()
		elif in_lawn and game_manager.grid_manager:
			game_manager.shovel_plant_at(game_manager.grid_manager.world_to_grid(mouse_pos))
			get_viewport().set_input_as_handled()
	elif mb.button_index == MOUSE_BUTTON_LEFT and in_lawn and game_manager.grid_manager:
		var gpos := game_manager.grid_manager.world_to_grid(mouse_pos)
		if tac and tac.focus_mode:
			tac.place_focus_marker(mouse_pos)
			get_viewport().set_input_as_handled()
		elif tac and tac.glove_mode:
			tac.handle_glove_click(gpos)
			get_viewport().set_input_as_handled()
		elif game_manager.is_shovel_mode:
			game_manager.shovel_plant_at(gpos)
			get_viewport().set_input_as_handled()
		elif slot_idx >= 0:
			game_manager.try_place_selected_at(gpos, slot_idx)
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_update_preview_state()
	queue_redraw()


func _update_preview_state() -> void:
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING:
		_hide_all()
		return

	_mouse_pos = get_global_mouse_position()
	_hover_in_grid = _is_in_lawn(_mouse_pos)
	_is_shovel = game_manager.is_shovel_mode
	var tac := game_manager.tactical_controller
	_is_glove = tac != null and tac.glove_mode
	_is_focus = tac != null and tac.focus_mode
	_active_plant = null
	_refund_label.visible = false

	if _is_focus:
		_ghost_sprite.visible = false
		_hover_valid = _hover_in_grid
		return

	if _is_glove:
		_update_glove_preview(tac)
		return

	if _is_shovel:
		_update_shovel_preview()
		return

	var hud := game_manager.hud
	var slot_idx: int = hud.get_selected_slot() if hud and hud.has_method("get_selected_slot") else -1
	if slot_idx < 0 or slot_idx >= RunData.deck.size():
		_hide_all()
		return

	var eff := RunData.resolve_deck_slot(slot_idx)
	var pid := str(eff.get("plant_id", ""))
	var star := int(eff.get("star", 1))
	var exp := int(eff.get("exp", 0))
	var is_im := bool(eff.get("is_imitater", false))
	_active_plant = DataRegistry.get_plant(pid)
	if _active_plant == null:
		_hide_all()
		return

	_ghost_sprite.texture = VisualAssets.get_plant_portrait(pid)
	_ghost_sprite.scale = Vector2(1.02, 1.02)
	_ghost_sprite.visible = true

	if _hover_in_grid and game_manager.grid_manager:
		_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
		_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x)
		var terrain := game_manager.grid_manager.get_terrain_at(_hover_grid.y, _hover_grid.x)
		var can_place := game_manager.grid_manager.can_place_at(_hover_grid.y, _hover_grid.x, _active_plant)
		var base_cost := int(round(StatPipeline.get_plant_stat(_active_plant, "sun_cost", star, terrain, exp)))
		var cost := maxi(25, base_cost - int(eff.get("cost_discount", 0)))
		_hover_valid = can_place and game_manager.can_afford_plant(cost)
		_ghost_sprite.position = _hover_world + (Vector2(0, 18) if _active_plant.plant_type == "trap" else Vector2.ZERO)
		var valid_col := Color(0.84, 0.86, 1.0, 0.80) if is_im else Color(0.85, 1.0, 0.85, 0.78)
		_ghost_sprite.modulate = valid_col if _hover_valid else Color(1.0, 0.42, 0.42, 0.65)
	else:
		_hover_valid = false
		_ghost_sprite.position = _mouse_pos
		_ghost_sprite.modulate = Color(0.84, 0.86, 1.0, 0.58) if is_im else Color(1, 1, 1, 0.55)


func _update_glove_preview(tac: TacticalController) -> void:
	if tac.picked_plant != null and is_instance_valid(tac.picked_plant) and tac.picked_plant.plant_data:
		var pd := tac.picked_plant.plant_data
		_ghost_sprite.texture = VisualAssets.get_plant_portrait(pd.plant_id)
		_ghost_sprite.scale = Vector2(1.05, 1.05)
		_ghost_sprite.visible = true
		if _hover_in_grid and game_manager.grid_manager:
			_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
			_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x)
			var cell := game_manager.grid_manager.get_cell(_hover_grid.y, _hover_grid.x)
			_hover_valid = (_hover_grid == tac.picked_origin) or (cell != null and cell.can_place_plant(pd))
			_ghost_sprite.position = _hover_world
			_ghost_sprite.modulate = Color(0.55, 1.0, 0.95, 0.85) if _hover_valid else Color(1.0, 0.42, 0.42, 0.65)
		else:
			_hover_valid = false
			_ghost_sprite.position = _mouse_pos
			_ghost_sprite.modulate = Color(0.75, 0.95, 1.0, 0.65)
	else:
		_ghost_sprite.visible = false
		if _hover_in_grid and game_manager.grid_manager:
			_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
			_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x)
			var tp := game_manager.grid_manager.get_plant_at(_hover_grid.y, _hover_grid.x) as PlantBase
			_hover_valid = tp != null and is_instance_valid(tp) and tp.plant_data != null and tp.plant_data.plant_type != "bomber"


func _update_shovel_preview() -> void:
	_ghost_sprite.texture = VisualAssets.get_texture("res://assets/ui/shovel.png")
	_ghost_sprite.scale = Vector2(0.85, 0.85)
	_ghost_sprite.visible = true
	_ghost_sprite.position = _mouse_pos + Vector2(12, -12)
	if _hover_in_grid and game_manager.grid_manager:
		_hover_grid = game_manager.grid_manager.world_to_grid(_mouse_pos)
		_hover_world = game_manager.grid_manager.grid_to_world(_hover_grid.y, _hover_grid.x)
		var target_plant := game_manager.grid_manager.get_plant_at(_hover_grid.y, _hover_grid.x)
		_hover_valid = target_plant != null and is_instance_valid(target_plant)
		_ghost_sprite.modulate = Color(1.0, 0.55, 0.45, 0.92) if _hover_valid else Color(1, 1, 1, 0.68)
		if _hover_valid and target_plant is PlantBase and target_plant.plant_data:
			var refund := maxi(10, int(round(StatPipeline.get_plant_stat(target_plant.plant_data, "sun_cost", target_plant.star_level, target_plant.cell_terrain, target_plant.exp_level) * 0.5)))
			_refund_label.text = "+%d☀" % refund
			_refund_label.position = _hover_world + Vector2(-24, -56)
			_refund_label.visible = true
	else:
		_hover_valid = false


func _hide_all() -> void:
	_hover_in_grid = false
	_active_plant = null
	_is_shovel = false
	_is_glove = false
	_is_focus = false
	if _ghost_sprite:
		_ghost_sprite.visible = false
	if _refund_label:
		_refund_label.visible = false


func _is_in_lawn(pos: Vector2) -> bool:
	var max_x: float = GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	var max_y: float = GridManager.GRID_START_Y + float(GridManager.ROWS) * GridManager.CELL_SIZE.y
	return pos.x >= GridManager.GRID_START_X and pos.x < max_x and pos.y >= GridManager.GRID_START_Y and pos.y < max_y


func _draw() -> void:
	if _is_focus and _hover_in_grid:
		draw_circle(_mouse_pos, 110.0, Color(1.0, 0.25, 0.20, 0.10))
		draw_arc(_mouse_pos, 32.0, 0.0, TAU, 28, Color(1.0, 0.30, 0.24, 0.95), 2.5)
		draw_line(_mouse_pos + Vector2(-42, 0), _mouse_pos + Vector2(42, 0), Color(1.0, 0.30, 0.24, 0.85), 2.0)
		draw_line(_mouse_pos + Vector2(0, -42), _mouse_pos + Vector2(0, 42), Color(1.0, 0.30, 0.24, 0.85), 2.0)
		return

	if not _hover_in_grid or (_active_plant == null and not _is_shovel and not _is_glove):
		return
	var half := GridManager.CELL_SIZE * 0.5
	var cell_rect := Rect2(_hover_world - half + Vector2(2, 2), GridManager.CELL_SIZE - Vector2(4, 4))

	if _is_glove:
		var gcol := Color(0.28, 0.95, 0.90, 0.28) if _hover_valid else Color(1.0, 0.32, 0.32, 0.22)
		var gbcol := Color(0.35, 1.0, 0.96, 0.95) if _hover_valid else Color(1.0, 0.38, 0.32, 0.85)
		draw_rect(cell_rect, gcol)
		draw_rect(cell_rect, gbcol, false, 2.5)
		return

	if _is_shovel:
		var col := Color(1.0, 0.35, 0.25, 0.32) if _hover_valid else Color(0.6, 0.6, 0.6, 0.14)
		var bcol := Color(1.0, 0.38, 0.25, 0.92) if _hover_valid else Color(0.7, 0.7, 0.7, 0.45)
		draw_rect(cell_rect, col)
		draw_rect(cell_rect, bcol, false, 2.5)
		return

	var fill_c := Color(0.35, 1.0, 0.38, 0.22) if _hover_valid else Color(1.0, 0.25, 0.25, 0.24)
	var border_c := Color(0.45, 1.0, 0.45, 0.92) if _hover_valid else Color(1.0, 0.32, 0.32, 0.92)
	draw_rect(cell_rect, fill_c)
	draw_rect(cell_rect, border_c, false, 2.5)

	if _active_plant.bomber_mode == "row_flame":
		var ry: float = GridManager.GRID_START_Y + float(_hover_grid.y) * GridManager.CELL_SIZE.y
		draw_rect(Rect2(GridManager.GRID_START_X, ry + 6.0, float(GridManager.COLS) * GridManager.CELL_SIZE.x, GridManager.CELL_SIZE.y - 12.0), Color(1.0, 0.35, 0.18, 0.16))
	elif _active_plant.bomber_mode == "area" and _active_plant.explosion_range > 0.0:
		draw_circle(_hover_world, _active_plant.explosion_range, Color(1.0, 0.45, 0.25, 0.13))
		draw_arc(_hover_world, _active_plant.explosion_range, 0.0, TAU, 36, Color(1.0, 0.55, 0.25, 0.55), 2.0)
	elif _active_plant.multi_lane:
		for dr: int in [-1, 0, 1]:
			var r: int = _hover_grid.y + dr
			if r >= 0 and r < GridManager.ROWS:
				var ry: float = GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y
				draw_rect(Rect2(_hover_world.x, ry + 18.0, 1080.0 - _hover_world.x, GridManager.CELL_SIZE.y - 36.0), Color(0.45, 1.0, 0.45, 0.10))
	elif _active_plant.attack_range > 0.0 and _active_plant.attack_range < 900.0 and _active_plant.plant_type == "attacker":
		draw_rect(Rect2(_hover_world.x, _hover_world.y - 14.0, _active_plant.attack_range, 28.0), Color(0.75, 0.45, 1.0, 0.14))
