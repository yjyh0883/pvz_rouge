extends Button
class_name PlantCard

## 植物卡片 UI
## 显示植物信息，支持选择/冷却状态

var plant_id: String = ""
var plant_data: PlantData
var is_selected: bool = false
var is_affordable: bool = true
var cooldown_remaining: float = 0.0
var is_on_cooldown: bool = false

signal card_pressed(plant_id: String)

@onready var name_label: Label = $NameLabel
@onready var cost_label: Label = $CostLabel
@onready var cooldown_overlay: ColorRect = $CooldownOverlay
@onready var selected_border: ColorRect = $SelectedBorder
@onready var color_rect: ColorRect = $Background


func _ready() -> void:
	pressed.connect(_on_pressed)
	selected_border.visible = false
	cooldown_overlay.visible = false


func set_plant_data(pd: PlantData) -> void:
	plant_data = pd
	plant_id = pd.plant_id
	name_label.text = pd.plant_name
	cost_label.text = str(pd.sun_cost)
	color_rect.color = pd.color


func set_affordable(affordable: bool) -> void:
	is_affordable = affordable
	modulate = Color(1, 1, 1, 1) if affordable else Color(0.5, 0.5, 0.5, 0.7)


func set_selected(selected: bool) -> void:
	is_selected = selected
	selected_border.visible = selected


func set_cooldown(time: float) -> void:
	is_on_cooldown = time > 0
	cooldown_remaining = time
	cooldown_overlay.visible = is_on_cooldown


func _on_pressed() -> void:
	card_pressed.emit(plant_id)


func _process(delta: float) -> void:
	if is_on_cooldown:
		cooldown_remaining -= delta
		cooldown_overlay.size.y = (cooldown_remaining / plant_data.cooldown_time) * size.y
		if cooldown_remaining <= 0:
			is_on_cooldown = false
			cooldown_overlay.visible = false