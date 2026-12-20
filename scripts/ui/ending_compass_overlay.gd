extends CanvasLayer
class_name EndingCompassOverlay

## 同槽持有多枚结局印记时的轻量「罗盘抉择」弹窗（如同时持有玄丝蛛卵与白骨令旗）

signal route_picked(route_id: String)

var _options: Array[Dictionary] = []


static func pick_route(host: Node, options: Array[Dictionary]) -> String:
	if options.is_empty():
		return ""
	if options.size() == 1 or host == null or not is_instance_valid(host) or DisplayServer.get_name() == "headless":
		return str(options[0].get("route_id", ""))
	var ov := EndingCompassOverlay.new()
	ov.name = "EndingCompassOverlay"
	ov.layer = 112
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._options = options
	host.add_child(ov)
	var picked: String = await ov.route_picked
	if is_instance_valid(ov):
		ov.queue_free()
	return picked


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var win := Panel.new()
	win.position = Vector2(180, 148)
	win.size = Vector2(920, 424)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.09, 0.06, 0.98), Color(0.95, 0.78, 0.28, 1.0)))
	add_child(win)

	var title := Label.new()
	title.position = Vector2(24, 22); title.size = Vector2(872, 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "异界罗盘抉择"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
	FontStyles.apply_title(title)
	win.add_child(title)

	var sub := Label.new()
	sub.position = Vector2(24, 68); sub.size = Vector2(872, 26)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "你同时携带着多枚终局印记——择一航向进入该异界，未选印记的词条依然叠加生效！"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.88, 0.90, 0.84))
	win.add_child(sub)

	var row := HBoxContainer.new()
	row.position = Vector2(36, 118); row.size = Vector2(848, 276)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	win.add_child(row)

	for opt in _options:
		row.add_child(_build_option_card(opt))


func _build_option_card(opt: Dictionary) -> Button:
	var rid := str(opt.get("route_id", ""))
	var ac: Color = opt.get("accent_color", Color(0.95, 0.78, 0.28)) as Color
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(380, 264)
	btn.flat = false
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.18, 0.13, 0.08, 0.98), ac))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.19, 0.11, 0.99), Color(1.0, 0.92, 0.36)))
	VisualAssets.add_hover_pop(btn, 1.03)

	var ico := TextureRect.new()
	ico.position = Vector2(148, 20); ico.size = Vector2(84, 84)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(opt.get("icon_path", "res://assets/ui/icon_trophy.png")))
	btn.add_child(ico)

	var act_l := Label.new()
	act_l.position = Vector2(16, 112); act_l.size = Vector2(348, 30)
	act_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	act_l.text = str(opt.get("act_name", ""))
	act_l.add_theme_font_size_override("font_size", 20)
	act_l.add_theme_color_override("font_color", ac)
	act_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(act_l)

	var end_l := Label.new()
	end_l.position = Vector2(16, 146); end_l.size = Vector2(348, 24)
	end_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_l.text = "结局：%s" % str(opt.get("ending_title", ""))
	end_l.add_theme_font_size_override("font_size", 14)
	end_l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))
	end_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(end_l)

	var desc_l := Label.new()
	desc_l.position = Vector2(20, 178); desc_l.size = Vector2(340, 70)
	desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.text = str(opt.get("boss_tip", opt.get("act_subtitle", "")))
	desc_l.add_theme_font_size_override("font_size", 13)
	desc_l.add_theme_color_override("font_color", Color(0.92, 0.92, 0.86))
	desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(desc_l)

	btn.pressed.connect(func() -> void:
		Sfx.play("relic_gain", 0.03)
		route_picked.emit(rid)
	)
	return btn
