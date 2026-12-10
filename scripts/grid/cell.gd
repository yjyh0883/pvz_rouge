extends Area2D
class_name Cell

## 网格中的单个格子
## 管理该格子的植物放置状态

var grid_pos: Vector2i = Vector2i.ZERO
var is_occupied: bool = false
var current_plant: Node = null
var is_available: bool = true

@onready var highlight: ColorRect = $Highlight
@onready var background: ColorRect = $Background


func _ready() -> void:
	highlight.visible = false
	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func set_grid_position(pos: Vector2i) -> void:
	grid_pos = pos


func can_place_plant() -> bool:
	"""检查是否可以放置植物"""
	return is_available and not is_occupied


func place_plant(plant: Node) -> void:
	"""放置植物到该格子"""
	current_plant = plant
	is_occupied = true
	plant.position = position
	plant.grid_pos = grid_pos


func remove_plant() -> void:
	"""移除格子上的植物"""
	current_plant = null
	is_occupied = false


func set_available(available: bool) -> void:
	"""设置格子是否可用（如地形限制）"""
	is_available = available
	if background:
		background.color = Color(0, 0, 0, 0) if is_available else Color(0.25, 0.12, 0.08, 0.45)


func _on_input_event(viewport: Node, event: InputEvent, shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if can_place_plant():
			EventBus.plant_placed.emit(null, grid_pos)


func _on_mouse_entered() -> void:
	if can_place_plant():
		highlight.visible = true


func _on_mouse_exited() -> void:
	highlight.visible = false