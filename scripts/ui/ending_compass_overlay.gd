extends CanvasLayer
class_name EndingCompassOverlay



signal route_picked(route_id: String)

var _options: Array[Dictionary] = []


static func pick_route(host: Node, options: Array[Dictionary]) -> String:
	if options.is_empty():
		return ""
	if options.size() == 1 or host == null or not is_instance_valid(host) or DisplayServer.get_name() == "headless":
		return str(options[0].get("route_id", ""))
	var ov: = EndingCompassOverlay.new()
	ov.name = "EndingCompassOverlay"
	ov.layer = 112
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._options = options
	host.add_child(ov)
	var picked: String = await ov.route_picked
	if is_instance_valid(ov):
		ov.queue_free()
	return picked


func _ready() -> void :
	_build_ui()


func _build_ui() -> void :
	var dim: = ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var win: = Panel.new()
	win.position = Vector2(180, 148)
	win.size = Vector2(920, 424)
	win.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(win)

	var title: = Label.new()
	title.position = Vector2(24, 22);title.size = Vector2(872, 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "异界罗盘抉择"
	title.add_theme_font_size_override("font_size", FontStyles.sz(28, 30, 34))
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
	title.add_theme_constant_override("outline_size", 3)
	FontStyles.apply_title(title)
	win.add_child(title)

	var sub: = Label.new()
	sub.position = Vector2(24, 68);sub.size = Vector2(872, 26)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "选择终局航向"
	FontStyles.apply_body(sub)
	sub.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	sub.add_theme_constant_override("outline_size", 2)
	sub.add_theme_color_override("font_color", Color(0.88, 0.9, 0.84))
	win.add_child(sub)

	var row: = HBoxContainer.new()
	row.position = Vector2(36, 118);row.size = Vector2(848, 276)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	win.add_child(row)

	for opt in _options:
		row.add_child(_build_option_card(opt))
	MobileViewportHelper.attach_centered_layout(self)


func _build_option_card(opt: Dictionary) -> Button:
	var rid: = str(opt.get("route_id", ""))
	var ac: Color = opt.get("accent_color", Color(0.95, 0.78, 0.28)) as Color
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(380, 264)
	btn.flat = false
	btn.add_theme_stylebox_override("normal", Pvz1UiStyle.make_paper_card(ac.darkened(0.12), 0, 0, Color(0.96, 0.91, 0.79, 0.99)))
	btn.add_theme_stylebox_override("hover", Pvz1UiStyle.make_paper_card(Color(0.96, 0.76, 0.16), 0, 0, Color(1.0, 0.97, 0.88, 1.0)))
	VisualAssets.add_hover_pop(btn, 1.03)

	btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(140, 14), Vector2(100, 92)))
	var ico: = TextureRect.new()
	ico.position = Vector2(148, 20);ico.size = Vector2(84, 84)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(opt.get("icon_path", "res://assets/ui/icon_trophy.png")))
	btn.add_child(ico)

	var act_l := Pvz1UiStyle.make_ink_label(str(opt.get("act_name", "")), 20, 22, ac.darkened(0.30), true, false, HORIZONTAL_ALIGNMENT_CENTER)
	act_l.position = Vector2(16, 112); act_l.size = Vector2(348, 30)
	btn.add_child(act_l)

	var end_l := Pvz1UiStyle.make_ink_label("结局：%s" % str(opt.get("ending_title", "")), 14, 18, Color(0.46, 0.24, 0.04), true, false, HORIZONTAL_ALIGNMENT_CENTER)
	end_l.position = Vector2(16, 146); end_l.size = Vector2(348, 26)
	btn.add_child(end_l)

	var desc_l := Pvz1UiStyle.make_ink_label(str(opt.get("boss_tip", opt.get("act_subtitle", ""))), 14, 18, Pvz1UiStyle.INK_MUTED, false, true, HORIZONTAL_ALIGNMENT_CENTER)
	FontStyles.reading_scroll(btn, desc_l, Vector2(20, 178), Vector2(340, 72))

	btn.pressed.connect( func() -> void :
		Sfx.play("relic_gain", 0.03)
		route_picked.emit(rid)
	)
	return btn
