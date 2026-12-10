extends Area2D
class_name Cell

## 网格中的单个格子
## 管理地形类型、植物放置状态与左键种植 / 右键铲除输入

var grid_pos: Vector2i = Vector2i.ZERO
var is_occupied: bool = false
var current_plant: Node = null
var is_available: bool = true
var terrain_type: int = TerrainRule.TerrainType.GRASS

@onready var highlight: ColorRect = $Highlight
@onready var background: ColorRect = $Background
@onready var terrain_icon: TextureRect = $TerrainIcon


func _ready() -> void:
	highlight.visible = false
	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_refresh_terrain_visual()


func set_grid_position(pos: Vector2i) -> void:
	grid_pos = pos


func set_terrain_type(t: int) -> void:
	terrain_type = t
	is_available = (t != TerrainRule.TerrainType.GRAVE)
	if is_inside_tree():
		_refresh_terrain_visual()


func _refresh_terrain_visual() -> void:
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type)
	if terrain_icon:
		if terrain_type == TerrainRule.TerrainType.GRAVE:
			terrain_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
			terrain_icon.visible = true
		else:
			terrain_icon.visible = false


func can_place_plant(plant_data: PlantData = null) -> bool:
	if not is_available or is_occupied:
		return false
	if plant_data != null:
		return TerrainRule.can_place_plant(terrain_type, plant_data)
	return true


func place_plant(plant: Node) -> void:
	current_plant = plant
	is_occupied = true
	plant.position = position
	plant.grid_pos = grid_pos


func remove_plant() -> void:
	current_plant = null
	is_occupied = false


func set_available(available: bool) -> void:
	is_available = available
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type) if is_available else Color(0.25, 0.12, 0.08, 0.45)


func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and is_occupied:
			var gm := get_tree().get_first_node_in_group("game_manager")
			if gm and gm.has_method("shovel_plant_at"):
				gm.shovel_plant_at(grid_pos)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			EventBus.plant_placed.emit(null, grid_pos)


func _on_mouse_entered() -> void:
	var gm := get_tree().get_first_node_in_group("game_manager")
	var shoveling: bool = (gm != null and gm.get("is_shovel_mode") == true)
	if shoveling and is_occupied:
		highlight.color = Color(1.0, 0.35, 0.25, 0.38)
		highlight.visible = true
	elif can_place_plant():
		highlight.color = Color(0.55, 1.0, 0.35, 0.28)
		highlight.visible = true


func _on_mouse_exited() -> void:
	highlight.visible = false
