extends RefCounted
class_name RunTelemetryMenuHelper


static func add_log_button(menu: Control) -> void:
	var button: Button = Button.new()
	button.name = "OpenTelemetryButton"
	button.position = Vector2(24, 656)
	button.size = Vector2(148, 44)
	button.text = "对局日志"
	button.tooltip_text = "打开本地对局记录目录"
	button.add_theme_font_size_override("font_size", 15)
	PauseMenu.apply_pvz_stone_button(button, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74), true)
	VisualAssets.apply_button_icon(button, "res://assets/ui/ui_log.png", 20)
	VisualAssets.add_hover_pop(button, 1.04)
	button.pressed.connect(func() -> void:
		var err: Error = RunTelemetryService.open_directory()
		if err != OK:
			button.text = "打开失败"
	)
	menu.add_child(button)
