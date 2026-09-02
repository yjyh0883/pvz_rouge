extends CanvasLayer
class_name HUD

## 战斗 HUD
## 显示阳光、植物卡片、波次信息、生命值

@onready var sun_label: Label = $SunPanel/SunLabel
@onready var wave_label: Label = $WavePanel/WaveLabel
@onready var lives_label: Label = $LivesPanel/LivesLabel
@onready var plant_cards_container: HBoxContainer = $PlantCardsContainer
@onready var selected_plant_label: Label = $SelectedPlantLabel
@onready var pause_button: Button = $PauseButton

var selected_plant_id: String = ""
var plant_cards: Dictionary = {}  # plant_id -> PlantCard
var game_manager: GameManager
var pause_menu: PauseMenu = null


func _ready() -> void:
	EventBus.sun_changed.connect(_on_sun_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	pause_button.pressed.connect(_toggle_pause)
	_create_plant_cards()


func initialize(gm: GameManager) -> void:
	game_manager = gm
	_create_plant_cards()


func _create_plant_cards() -> void:
	"""创建植物卡片"""
	# 清除已有卡片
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

		# 设置卡片数据
		if game_manager:
			var pd := game_manager.get_plant_data(plant_id)
			if pd:
				card.set_plant_data(pd)


func _on_plant_card_pressed(plant_id: String) -> void:
	"""植物卡片被点击"""
	if selected_plant_id == plant_id:
		# 取消选择
		selected_plant_id = ""
		selected_plant_label.text = ""
		_update_card_highlights()
		return

	selected_plant_id = plant_id
	if game_manager:
		var pd := game_manager.get_plant_data(plant_id)
		if pd:
			selected_plant_label.text = "已选择: %s (费用: %d)" % [pd.plant_name, pd.sun_cost]
	_update_card_highlights()


func _update_card_highlights() -> void:
	"""更新卡片高亮"""
	for pid in plant_cards:
		plant_cards[pid].set_selected(pid == selected_plant_id)


func _on_sun_changed(current_sun: int, _delta: int) -> void:
	sun_label.text = "阳光: %d" % current_sun
	_update_card_affordability(current_sun)


func _update_card_affordability(sun: int) -> void:
	"""更新卡片可购买状态"""
	for pid in plant_cards:
		if game_manager:
			var pd := game_manager.get_plant_data(pid)
			if pd:
				plant_cards[pid].set_affordable(sun >= pd.sun_cost)


func _on_wave_started(wave_index: int) -> void:
	wave_label.text = "波次: %d" % wave_index


func _on_wave_cleared(wave_index: int) -> void:
	wave_label.text = "波次 %d - 已清除!" % wave_index


func update_lives(lives: int) -> void:
	lives_label.text = "生命: %d" % lives


func get_selected_plant() -> String:
	return selected_plant_id


func clear_selection() -> void:
	selected_plant_id = ""
	selected_plant_label.text = ""
	_update_card_highlights()

## 切换暂停状态
func _toggle_pause() -> void:
	if pause_menu == null:
		_ensure_pause_menu()
		if pause_menu == null:
			return
	pause_menu.show_menu()


## 确保暂停菜单已实例化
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
