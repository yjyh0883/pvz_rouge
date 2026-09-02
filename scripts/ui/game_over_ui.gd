extends Control
class_name GameOverUI

## 游戏结束界面

var victory: bool = false

@onready var title_label: Label = $TitleLabel
@onready var stats_label: Label = $StatsLabel
@onready var restart_button: Button = $RestartButton
@onready var main_menu_button: Button = $MainMenuButton


func _ready() -> void:
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	_display_results()


func _display_results() -> void:
	if victory:
		title_label.text = "★ 胜利！★"
		title_label.add_theme_color_override("font_color", Color(0.2, 0.9, 0.2))
	else:
		title_label.text = "游戏结束"
		title_label.add_theme_color_override("font_color", Color(0.9, 0.2, 0.2))

	stats_label.text = "击杀僵尸: %d\n收集阳光: %d\n放置植物: %d\n当前关卡: %d" % [
		RunData.total_zombies_killed,
		RunData.total_sun_collected,
		RunData.total_plants_placed,
		RunData.current_level_index
	]


func _on_restart_pressed() -> void:
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


func _on_main_menu_pressed() -> void:
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")