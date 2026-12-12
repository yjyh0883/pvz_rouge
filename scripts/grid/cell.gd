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

var _terrain_frame: Panel = null
var _terrain_badge: Label = null


func _ready() -> void:
	highlight.visible = false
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


func _ensure_terrain_overlays() -> void:
	if _terrain_frame == null:
		_terrain_frame = Panel.new()
		_terrain_frame.position = Vector2(-48.0, -55.0)
		_terrain_frame.size = Vector2(96.0, 110.0)
		_terrain_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_terrain_frame.visible = false
		add_child(_terrain_frame)
		if highlight:
			move_child(_terrain_frame, highlight.get_index())
	if _terrain_badge == null:
		_terrain_badge = Label.new()
		_terrain_badge.position = Vector2(-44.0, -53.0)
		_terrain_badge.size = Vector2(88.0, 20.0)
		_terrain_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_terrain_badge.add_theme_font_size_override("font_size", 11)
		_terrain_badge.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12, 0.96))
		_terrain_badge.add_theme_constant_override("outline_size", 3)
		_terrain_badge.visible = false
		add_child(_terrain_badge)
		if highlight:
			move_child(_terrain_badge, highlight.get_index())


func _refresh_terrain_visual() -> void:
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type)
	if terrain_icon:
		if terrain_type == TerrainRule.TerrainType.GRAVE:
			terrain_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
			terrain_icon.visible = true
		else:
			terrain_icon.visible = false
	_ensure_terrain_overlays()
	var meta := TerrainRule.get_terrain_meta(terrain_type)
	if meta.is_empty():
		_terrain_frame.visible = false
		_terrain_badge.visible = false
		return
	var accent: Color = meta.get("accent", Color.WHITE) as Color
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	_terrain_frame.add_theme_stylebox_override("panel", sb)
	_terrain_frame.visible = (terrain_type != TerrainRule.TerrainType.GRAVE)
	var badge_text := str(meta.get("badge", ""))
	_terrain_badge.text = badge_text
	_terrain_badge.add_theme_color_override("font_color", accent)
	_terrain_badge.visible = (badge_text != "")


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


func _on_mouse_entered() -> void:
	var gm := get_tree().get_first_node_in_group("game_manager")
	var shoveling: bool = (gm != null and gm.get("is_shovel_mode") == true)
	if shoveling and is_occupied:
		highlight.color = Color(1.0, 0.35, 0.25, 0.32)
		highlight.visible = true
	elif can_place_plant():
		highlight.color = Color(0.55, 1.0, 0.35, 0.20)
		highlight.visible = true


func _on_mouse_exited() -> void:
	highlight.visible = false
