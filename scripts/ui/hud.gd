extends CanvasLayer
class_name HUD

## 战斗 HUD
## 显示阳光、植物卡片、波次进度、生命值与关卡信息

@onready var seed_bank_panel: NinePatchRect = $SeedBankPanel
@onready var sun_label: Label = $SeedBankPanel/SunPanel/SunLabel
@onready var plant_cards_container: HBoxContainer = $SeedBankPanel/PlantCardsContainer
@onready var wave_panel: Panel = $WavePanel
@onready var wave_label: Label = $WavePanel/WaveLabel
@onready var wave_progress: ProgressBar = $WavePanel/WaveProgress
@onready var lives_panel: Panel = $LivesPanel
@onready var lives_label: Label = $LivesPanel/LivesLabel
@onready var pause_button: Button = $PauseButton
@onready var bottom_bar: Panel = $BottomBar
@onready var level_badge_label: Label = $BottomBar/LevelBadgeLabel
@onready var selected_plant_label: Label = $BottomBar/SelectedPlantLabel

var selected_plant_id: String = ""
var plant_cards: Dictionary = {}  # plant_id -> PlantCard
var game_manager: GameManager
var pause_menu: PauseMenu = null
var total_waves_count: int = 1


func _ready() -> void:
	EventBus.sun_changed.connect(_on_sun_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	pause_button.pressed.connect(_toggle_pause)
	_setup_styles()
	_create_plant_cards()


func _setup_styles() -> void:
	wave_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.12, 0.06, 0.88), Color(0.58, 0.40, 0.16, 1.0)))
	lives_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.11, 0.11, 0.88), Color(0.66, 0.36, 0.30, 1.0)))
	bottom_bar.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.10, 0.05, 0.85), Color(0.50, 0.35, 0.15, 0.95)))
	var bar_styles := VisualAssets.make_health_bar_styles(Color(0.35, 0.85, 0.25))
	wave_progress.add_theme_stylebox_override("background", bar_styles["background"])
	wave_progress.add_theme_stylebox_override("fill", bar_styles["fill"])
	VisualAssets.apply_stone_button_style(pause_button)
	VisualAssets.add_hover_pop(pause_button, 1.05)


func initialize(gm: GameManager) -> void:
	game_manager = gm
	_create_plant_cards()


func update_level_info(level_num: int, total_waves: int, is_low_sun: bool) -> void:
	total_waves_count = max(1, total_waves)
	wave_progress.max_value = total_waves_count
	wave_progress.value = 0
	var env_txt := " · 弱光环境(阳光减半)" if is_low_sun else " · 晴朗草坪"
	level_badge_label.text = "第 %d 关%s" % [level_num, env_txt]


func _create_plant_cards() -> void:
	"""创建植物卡片"""
	for child in plant_cards_container.get_children():
		child.queue_free()
	plant_cards.clear()

	var plant_card_scene: PackedScene = load("res://scenes/ui/plant_card.tscn")
	if plant_card_scene == null:
		push_warning("Plant card scene not found")
		return

	for plant_id in RunData.unlocked_plants:
		var card := plant_card_scene.instantiate() as PlantCard
		card.plant_id = plant_id
		card.card_pressed.connect(_on_plant_card_pressed)
		plant_cards_container.add_child(card)
		plant_cards[plant_id] = card

		var pd: PlantData = DataRegistry.get_plant(plant_id)
		if pd:
			card.set_plant_data(pd)

	# 按实际解锁卡片数动态贴合卡槽宽度，消除多余空隙
	var count := maxi(1, plant_cards.size())
	var cards_w := float(count) * 58.0 + float(maxi(0, count - 1)) * 3.0
	plant_cards_container.offset_right = 82.0 + cards_w
	seed_bank_panel.offset_right = seed_bank_panel.offset_left + 82.0 + cards_w + 12.0


func _on_plant_card_pressed(plant_id: String) -> void:
	"""植物卡片被点击"""
	if selected_plant_id == plant_id:
		clear_selection()
		return

	selected_plant_id = plant_id
	var pd: PlantData = DataRegistry.get_plant(plant_id)
	if pd:
		selected_plant_label.text = "已选择: %s (阳光 %d) · 点击草坪格子种植" % [pd.plant_name, pd.sun_cost]
	_update_card_highlights()


func _update_card_highlights() -> void:
	"""更新卡片高亮"""
	for pid in plant_cards:
		plant_cards[pid].set_selected(pid == selected_plant_id)


func _on_sun_changed(current_sun: int, _delta: int) -> void:
	sun_label.text = str(current_sun)
	_update_card_affordability(current_sun)


func _update_card_affordability(sun: int) -> void:
	"""更新卡片可购买状态"""
	for pid in plant_cards:
		var pd: PlantData = DataRegistry.get_plant(pid)
		if pd:
			plant_cards[pid].set_affordable(sun >= pd.sun_cost)


func _on_wave_started(wave_index: int) -> void:
	wave_label.text = "第 %d / %d 波进攻" % [wave_index, total_waves_count]
	wave_progress.value = max(0, wave_index - 1) + 0.35


func _on_wave_cleared(wave_index: int) -> void:
	wave_label.text = "第 %d / %d 波已击退!" % [wave_index, total_waves_count]
	wave_progress.value = wave_index


func update_lives(lives: int) -> void:
	lives_label.text = "× %d" % lives


func get_selected_plant() -> String:
	return selected_plant_id


func clear_selection() -> void:
	selected_plant_id = ""
	selected_plant_label.text = "点击上方植物卡片开始布阵"
	_update_card_highlights()


func _toggle_pause() -> void:
	if pause_menu == null:
		_ensure_pause_menu()
		if pause_menu == null:
			return
	pause_menu.show_menu()


func _ensure_pause_menu() -> void:
	var scene: PackedScene = load("res://scenes/ui/pause_menu.tscn")
	if scene == null:
		push_warning("Pause menu scene not found")
		return
	pause_menu = scene.instantiate() as PauseMenu
	get_tree().root.add_child(pause_menu)
	pause_menu.resume_requested.connect(_on_pause_resume)


func _on_pause_resume() -> void:
	pass
