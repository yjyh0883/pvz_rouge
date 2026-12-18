extends RefCounted
class_name RunTelemetryMenuHelper


static func add_log_button(menu: Control) -> void:
	var button: Button = Button.new()
	button.name = "OpenTelemetryButton"
	button.position = Vector2(28, 650)
	button.size = Vector2(220, 42)
	button.text = "打开对局日志目录"
	button.tooltip_text = "本地 JSONL 对局记录，供试玩反馈使用"
	button.add_theme_font_size_override("font_size", 16)
	VisualAssets.apply_stone_button_style(button)
	button.pressed.connect(func() -> void:
		var err: Error = RunTelemetryService.open_directory()
		if err != OK:
			button.text = "目录打开失败，请重试"
	)
	menu.add_child(button)
