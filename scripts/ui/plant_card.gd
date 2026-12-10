extends Button
class_name PlantCard

## 植物卡片 UI（支持槽位索引、星级品质显示、动态费用与冷却遮罩）

var slot_index: int = 0
var star_level: int = 1
var plant_id: String = ""
var plant_data: PlantData
var is_selected: bool = false
var is_affordable: bool = true
var cooldown_remaining: float = 0.0
var total_cooldown: float = 5.0
var is_on_cooldown: bool = false

signal card_pressed(slot_idx: int)

@onready var card_texture: TextureRect = $CardTexture
@onready var star_label: Label = $StarLabel
@onready var cost_label: Label = $CostLabel
@onready var cooldown_overlay: ColorRect = $CooldownOverlay
@onready var selected_border: Panel = $SelectedBorder


func _ready() -> void:
	var empty_sb := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(st, empty_sb)

	_apply_border_style(false)
	pressed.connect(_on_pressed)
	VisualAssets.add_hover_pop(self, 1.06)
	cooldown_overlay.visible = false
	if plant_id != "":
		card_texture.texture = VisualAssets.get_plant_card_texture(plant_id)


func _apply_border_style(selected: bool) -> void:
	var sel_sb := StyleBoxFlat.new()
	sel_sb.bg_color = Color(1, 0.92, 0.25, 0.16) if selected else Color(0, 0, 0, 0)
	sel_sb.border_color = Color(1.0, 0.92, 0.15, 1.0) if selected else StatPipeline.get_star_color(star_level)
	sel_sb.set_border_width_all(3 if selected else (2 if star_level >= 2 else 0))
	sel_sb.set_corner_radius_all(4)
	selected_border.add_theme_stylebox_override("panel", sel_sb)
	selected_border.visible = selected or star_level >= 2


func set_plant_data(pd: PlantData, star: int = 1, s_idx: int = 0) -> void:
	plant_data = pd
	plant_id = pd.plant_id
	star_level = clampi(star, 1, 4)
	slot_index = s_idx
	card_texture.texture = VisualAssets.get_plant_card_texture(plant_id)
	var eff_cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star_level)))
	cost_label.text = str(eff_cost)
	star_label.visible = star_level >= 2
	if star_level >= 2:
		star_label.text = StatPipeline.get_star_text(star_level)
		star_label.add_theme_color_override("font_color", StatPipeline.get_star_color(star_level))
	_apply_border_style(is_selected)
	tooltip_text = "%s (%s · %d 阳光)\n%s" % [pd.plant_name, StatPipeline.get_star_text(star_level), eff_cost, pd.description]


func set_affordable(affordable: bool) -> void:
	is_affordable = affordable
	modulate = Color(1, 1, 1, 1) if (affordable and not is_on_cooldown) else Color(0.55, 0.55, 0.58, 0.82)


func set_selected(selected: bool) -> void:
	is_selected = selected
	_apply_border_style(selected)
	position.y = -4.0 if selected else 0.0


func set_cooldown(time: float) -> void:
	total_cooldown = maxf(0.1, time)
	cooldown_remaining = time
	is_on_cooldown = time > 0.0
	cooldown_overlay.visible = is_on_cooldown
	if is_on_cooldown:
		cooldown_overlay.size.y = size.y
	set_affordable(is_affordable)


func _on_pressed() -> void:
	if is_on_cooldown:
		return
	card_pressed.emit(slot_index)


func _process(delta: float) -> void:
	if is_on_cooldown:
		cooldown_remaining -= delta
		cooldown_overlay.size.y = maxf(0.0, (cooldown_remaining / total_cooldown) * size.y)
		if cooldown_remaining <= 0.0:
			is_on_cooldown = false
			cooldown_overlay.visible = false
			set_affordable(is_affordable)
