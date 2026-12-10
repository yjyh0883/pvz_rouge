extends Button
class_name PlantCard

## 植物卡片 UI
## 显示原版植物卡图、动态费用、选中边框与冷却遮罩

var plant_id: String = ""
var plant_data: PlantData
var is_selected: bool = false
var is_affordable: bool = true
var cooldown_remaining: float = 0.0
var is_on_cooldown: bool = false

signal card_pressed(plant_id: String)

@onready var card_texture: TextureRect = $CardTexture
@onready var cost_label: Label = $CostLabel
@onready var cooldown_overlay: ColorRect = $CooldownOverlay
@onready var selected_border: Panel = $SelectedBorder


func _ready() -> void:
	var empty_sb := StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty_sb)
	add_theme_stylebox_override("hover", empty_sb)
	add_theme_stylebox_override("pressed", empty_sb)
	add_theme_stylebox_override("focus", empty_sb)

	var sel_sb := StyleBoxFlat.new()
	sel_sb.bg_color = Color(1, 0.92, 0.25, 0.14)
	sel_sb.border_color = Color(1.0, 0.88, 0.12, 1.0)
	sel_sb.set_border_width_all(3)
	sel_sb.set_corner_radius_all(4)
	selected_border.add_theme_stylebox_override("panel", sel_sb)

	pressed.connect(_on_pressed)
	VisualAssets.add_hover_pop(self, 1.06)
	selected_border.visible = false
	cooldown_overlay.visible = false
	if plant_id != "":
		card_texture.texture = VisualAssets.get_plant_card_texture(plant_id)


func set_plant_data(pd: PlantData) -> void:
	plant_data = pd
	plant_id = pd.plant_id
	card_texture.texture = VisualAssets.get_plant_card_texture(plant_id)
	cost_label.text = str(pd.sun_cost)
	tooltip_text = "%s (%d 阳光)\n%s" % [pd.plant_name, pd.sun_cost, pd.description]


func set_affordable(affordable: bool) -> void:
	is_affordable = affordable
	modulate = Color(1, 1, 1, 1) if affordable else Color(0.55, 0.55, 0.58, 0.82)


func set_selected(selected: bool) -> void:
	is_selected = selected
	selected_border.visible = selected
	position.y = -4.0 if selected else 0.0


func set_cooldown(time: float) -> void:
	is_on_cooldown = time > 0
	cooldown_remaining = time
	cooldown_overlay.visible = is_on_cooldown


func _on_pressed() -> void:
	card_pressed.emit(plant_id)


func _process(delta: float) -> void:
	if is_on_cooldown and plant_data != null and plant_data.cooldown_time > 0:
		cooldown_remaining -= delta
		cooldown_overlay.size.y = max(0.0, (cooldown_remaining / plant_data.cooldown_time) * size.y)
		if cooldown_remaining <= 0:
			is_on_cooldown = false
			cooldown_overlay.visible = false
