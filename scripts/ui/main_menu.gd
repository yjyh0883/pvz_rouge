extends Control
class_name MainMenu

## 主菜单
## 游戏入口界面

@onready var title_label: Label = $TitleLabel
@onready var start_button: Button = $StartButton
@onready var quit_button: Button = $QuitButton


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	title_label.text = "植物大战僵尸 - 肉鸽模式"


func _on_start_pressed() -> void:
	"""开始新游戏"""
	RunData.reset_run()
	# 切换到路线选择场景
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()