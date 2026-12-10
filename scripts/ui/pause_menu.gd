extends CanvasLayer
class_name PauseMenu

## 暂停菜单
## 游戏暂停时显示，提供继续、重新开始、返回主菜单功能

signal resume_requested
signal restart_requested
signal quit_to_menu_requested

@onready var panel: Panel = $Panel
@onready var resume_button: Button = $Panel/VBox/ResumeButton
@onready var restart_button: Button = $Panel/VBox/RestartButton
@onready var quit_button: Button = $Panel/VBox/QuitButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_theme_stylebox_override("panel", VisualAssets.make_dialog_style())
	VisualAssets.apply_cta_button_style(resume_button)
	VisualAssets.apply_stone_button_style(restart_button)
	VisualAssets.apply_stone_button_style(quit_button)
	VisualAssets.add_hover_pop(resume_button, 1.05)
	VisualAssets.add_hover_pop(restart_button, 1.04)
	VisualAssets.add_hover_pop(quit_button, 1.04)

	$Background.gui_input.connect(_on_background_click)
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_resume_pressed()
		get_viewport().set_input_as_handled()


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
	pass
