extends CanvasLayer
class_name PauseMenu

## 暂停菜单（接入统一快捷键配置中心，强制重置 Engine.time_scale）

signal resume_requested
signal restart_requested
signal quit_to_menu_requested
signal keybind_updated

@onready var panel: Panel = $Panel
@onready var resume_button: Button = $Panel/VBox/ResumeButton
@onready var restart_button: Button = $Panel/VBox/RestartButton
@onready var quit_button: Button = $Panel/VBox/QuitButton
@onready var keybind_button: Button = $Panel/VBox/KeybindButton
@onready var skill_hint_label: Label = $Panel/VBox/SkillHintLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_theme_stylebox_override("panel", VisualAssets.make_dialog_style())
	VisualAssets.apply_cta_button_style(resume_button)
	VisualAssets.apply_stone_button_style(restart_button)
	VisualAssets.apply_stone_button_style(quit_button)
	VisualAssets.apply_stone_button_style(keybind_button)
	VisualAssets.add_hover_pop(resume_button, 1.05)
	VisualAssets.add_hover_pop(restart_button, 1.04)
	VisualAssets.add_hover_pop(quit_button, 1.04)

	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	keybind_button.pressed.connect(_on_keybind_pressed)
	_refresh_keybind_summary()
	hide()


func _refresh_keybind_summary() -> void:
	if skill_hint_label == null:
		return
	skill_hint_label.text = "[%s]缓时 · [%s]手套 · [%s]集火 · [%s]铲子 · [%s]暂停" % [
		SaveService.get_key_label(SaveService.get_action_keycode("bullet_time")),
		SaveService.get_key_label(SaveService.get_action_keycode("glove")),
		SaveService.get_key_label(SaveService.get_action_keycode("focus_fire")),
		SaveService.get_key_label(SaveService.get_action_keycode("shovel")),
		SaveService.get_key_label(SaveService.get_action_keycode("pause")),
	]


func _on_keybind_pressed() -> void:
	var ov := KeybindSettingsOverlay.new()
	ov.keybinds_changed.connect(func() -> void:
		_refresh_keybind_summary()
		keybind_updated.emit()
	)
	get_tree().root.add_child(ov)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var kc: int = (event as InputEventKey).keycode
	if kc == KEY_ESCAPE or kc == SaveService.get_action_keycode("pause"):
		_on_resume_pressed()
		get_viewport().set_input_as_handled()


func show_menu() -> void:
	_refresh_keybind_summary()
	Sfx.play("ui_pause", 0.02, -2.0)
	show()
	FactorComposer.set_pause_factor(get_tree(), "pause_menu", true)


func hide_menu() -> void:
	FactorComposer.set_pause_factor(get_tree(), "pause_menu", false)
	hide()


func _on_resume_pressed() -> void:
	resume_requested.emit()
	hide_menu()


func _on_restart_pressed() -> void:
	restart_requested.emit()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void:
	quit_to_menu_requested.emit()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
