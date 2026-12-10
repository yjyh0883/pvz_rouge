extends CanvasLayer
class_name HUD

## 战斗 HUD
## 显示 6 格星级植物卡槽、铲子按钮、脑币等级、10 波进度、防线生命与波次词条

@onready var seed_bank_panel: NinePatchRect = $SeedBankPanel
@onready var sun_label: Label = $SeedBankPanel/SunPanel/SunLabel
@onready var plant_cards_container: HBoxContainer = $SeedBankPanel/PlantCardsContainer
@onready var shovel_button: Button = $ShovelButton
@onready var shovel_border: Panel = $ShovelButton/ShovelBorder
@onready var wave_panel: Panel = $WavePanel
@onready var wave_label: Label = $WavePanel/WaveLabel
@onready var wave_progress: ProgressBar = $WavePanel/WaveProgress
@onready var brain_hud_panel: Panel = $BrainHudPanel
@onready var brain_label: Label = $BrainHudPanel/BrainLabel
@onready var lives_panel: Panel = $LivesPanel
@onready var lives_label: Label = $LivesPanel/LivesLabel
@onready var pause_button: Button = $PauseButton
@onready var bottom_bar: Panel = $BottomBar
@onready var level_badge_label: Label = $BottomBar/LevelBadgeLabel
@onready var selected_plant_label: Label = $BottomBar/SelectedPlantLabel

var selected_slot: int = -1
var plant_cards: Array[PlantCard] = []
var game_manager: GameManager
var pause_menu: PauseMenu = null
var total_waves_count: int = 10


func _ready() -> void:
	EventBus.sun_changed.connect(_on_sun_changed)
	EventBus.brain_changed.connect(_on_brain_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	pause_button.pressed.connect(_toggle_pause)
	shovel_button.pressed.connect(_on_shovel_pressed)
	_setup_styles()
	_create_plant_cards()


func _setup_styles() -> void:
	wave_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.12, 0.06, 0.88), Color(0.58, 0.40, 0.16, 1.0)))
	brain_hud_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.12, 0.14, 0.88), Color(0.68, 0.42, 0.48, 1.0)))
	lives_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.11, 0.11, 0.88), Color(0.66, 0.36, 0.30, 1.0)))
	bottom_bar.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.10, 0.05, 0.85), Color(0.50, 0.35, 0.15, 0.95)))
	var bar_styles := VisualAssets.make_health_bar_styles(Color(0.35, 0.85, 0.25))
	wave_progress.add_theme_stylebox_override("background", bar_styles["background"])
	wave_progress.add_theme_stylebox_override("fill", bar_styles["fill"])

	var sh_sb := StyleBoxFlat.new()
	sh_sb.bg_color = Color(1.0, 0.4, 0.2, 0.22)
	sh_sb.border_color = Color(1.0, 0.45, 0.2, 1.0)
	sh_sb.set_border_width_all(3)
	sh_sb.set_corner_radius_all(8)
	shovel_border.add_theme_stylebox_override("panel", sh_sb)

	var empty_sb := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		shovel_button.add_theme_stylebox_override(st, empty_sb)
	VisualAssets.add_hover_pop(shovel_button, 1.06)
	VisualAssets.apply_stone_button_style(pause_button)
	VisualAssets.add_hover_pop(pause_button, 1.05)


func initialize(gm: GameManager) -> void:
	game_manager = gm
	_create_plant_cards()


func update_wave_hud(wave_num: int, max_w: int, theme: ThemeData, wave_mod: Dictionary) -> void:
	total_waves_count = maxi(1, max_w)
	wave_progress.max_value = total_waves_count
	wave_progress.value = wave_num
	wave_label.text = "第 %d / %d 波" % [wave_num, total_waves_count]
	var t_name := theme.display_name if theme else "阳光前院"
	var mod_name := str(wave_mod.get("name", "常规进攻"))
	var mod_desc := str(wave_mod.get("desc", ""))
	level_badge_label.text = "%s · 【%s】%s" % [t_name, mod_name, mod_desc]


func _create_plant_cards() -> void:
	for child in plant_cards_container.get_children():
		child.queue_free()
	plant_cards.clear()

	var plant_card_scene: PackedScene = load("res://scenes/ui/plant_card.tscn")
	if plant_card_scene == null:
		return

	var deck_list := RunData.deck
	if deck_list.is_empty():
		RunData.reset_run()
		deck_list = RunData.deck

	for i in range(deck_list.size()):
		var slot: Dictionary = deck_list[i]
		var pid := str(slot.get("plant_id", "peashooter"))
		var star := int(slot.get("star", 1))
		var card := plant_card_scene.instantiate() as PlantCard
		card.plant_id = pid
		card.card_pressed.connect(_on_plant_card_pressed)
		plant_cards_container.add_child(card)
		plant_cards.append(card)

		var pd: PlantData = DataRegistry.get_plant(pid)
		if pd:
			card.set_plant_data(pd, star, i)

	var count := maxi(1, plant_cards.size())
	var cards_w := float(count) * 58.0 + float(maxi(0, count - 1)) * 3.0
	plant_cards_container.offset_right = 82.0 + cards_w
	seed_bank_panel.offset_right = seed_bank_panel.offset_left + 82.0 + cards_w + 12.0
	shovel_button.offset_left = seed_bank_panel.offset_right + 10.0
	shovel_button.offset_right = shovel_button.offset_left + 72.0


func _on_plant_card_pressed(slot_idx: int) -> void:
	set_shovel_active(false)
	if game_manager:
		game_manager.set_shovel_mode(false)
	if selected_slot == slot_idx:
		clear_selection()
		return
	selected_slot = slot_idx
	if slot_idx >= 0 and slot_idx < plant_cards.size():
		var pd := plant_cards[slot_idx].plant_data
		var star := plant_cards[slot_idx].star_level
		if pd:
			var cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star)))
			selected_plant_label.text = "已选: %s %s (%d阳光) · 点击草坪种植" % [pd.plant_name, StatPipeline.get_star_text(star), cost]
	_update_card_highlights()


func _on_shovel_pressed() -> void:
	var next_state := not shovel_border.visible
	clear_selection()
	set_shovel_active(next_state)
	if game_manager:
		game_manager.set_shovel_mode(next_state)


func set_shovel_active(active: bool) -> void:
	shovel_border.visible = active
	if active:
		selected_plant_label.text = "铲子模式：点击植物铲除并返还 50% 阳光"
	elif selected_slot == -1:
		selected_plant_label.text = "点击植物卡布阵 · 右键可铲除返50%阳光"


func _update_card_highlights() -> void:
	for i in range(plant_cards.size()):
		plant_cards[i].set_selected(i == selected_slot)


func start_card_cooldown(slot_idx: int, cd_time: float) -> void:
	if slot_idx >= 0 and slot_idx < plant_cards.size():
		plant_cards[slot_idx].set_cooldown(cd_time)


func _on_sun_changed(current_sun: int, _delta: int) -> void:
	sun_label.text = str(current_sun)
	_update_card_affordability(current_sun)


func _on_brain_changed(current_brains: int, _delta: int) -> void:
	brain_label.text = "%d · Lv.%d" % [current_brains, RunData.player_level]


func _update_card_affordability(sun: int) -> void:
	for card in plant_cards:
		if card.plant_data:
			var eff_cost := int(round(StatPipeline.get_plant_stat(card.plant_data, "sun_cost", card.star_level)))
			card.set_affordable(sun >= eff_cost)


func _on_wave_started(wave_index: int) -> void:
	wave_label.text = "第 %d / %d 波进攻" % [wave_index, total_waves_count]


func _on_wave_cleared(wave_index: int) -> void:
	wave_label.text = "第 %d 波击退! 吸取脑币中..." % wave_index


func update_lives(lives: int) -> void:
	lives_label.text = "♥ × %d" % lives


func get_selected_slot() -> int:
	return selected_slot


func clear_selection() -> void:
	selected_slot = -1
	if not shovel_border.visible:
		selected_plant_label.text = "点击植物卡布阵 · 右键可铲除返50%阳光"
	_update_card_highlights()


func _toggle_pause() -> void:
	if pause_menu == null:
		var scene: PackedScene = load("res://scenes/ui/pause_menu.tscn")
		if scene == null:
			return
		pause_menu = scene.instantiate() as PauseMenu
		get_tree().root.add_child(pause_menu)
	pause_menu.show_menu()
