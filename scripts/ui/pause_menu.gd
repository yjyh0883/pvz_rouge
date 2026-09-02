extends CanvasLayer
class_name PauseMenu

## 暂停菜单
## 游戏暂停时显示，提供继续、重新开始、返回主菜单功能

signal resume_requested
signal restart_requested
signal quit_to_menu_requested


func _ready() -> void:
	# 暂停菜单需要在游戏暂停时仍能响应输入
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Background.gui_input.connect(_on_background_click)
	$Panel/VBox/ResumeButton.pressed.connect(_on_resume_pressed)
	$Panel/VBox/RestartButton.pressed.connect(_on_restart_pressed)
	$Panel/VBox/QuitButton.pressed.connect(_on_quit_pressed)
	hide()


func show_menu() -> void:
	show()
	get_tree().paused = true


func hide_menu() -> void:
	get_tree().paused = false
	hide()


func _on_resume_pressed() -> void:
	resume_requested.emit()
	hide_menu()


func _on_restart_pressed() -> void:
	restart_requested.emit()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void:
	quit_to_menu_requested.emit()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_background_click(_event: InputEvent) -> void:
	# 点击背景不关闭菜单，防止误触
	pass
