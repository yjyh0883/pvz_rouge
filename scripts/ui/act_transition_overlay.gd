extends CanvasLayer
class_name ActTransitionOverlay



const THEMES: = {
	1: {"title": "第 I 幕 · 阳光前院", "sub": "阳光与草坪的守望", "col": Color(0.42, 0.92, 0.36)}, 
	2: {"title": "第 II 幕 · 泳池前院", "sub": "水陆交锋来袭 · 生命回复 · 小推车修复", "col": Color(0.45, 0.86, 1.0)}, 
	3: {"title": "第 III 幕 · 永夜荒墓", "sub": "永夜墓阵降临 · 终局决战启程", "col": Color(0.84, 0.56, 1.0)}, 
}


static func play_transition(host: Node, _from_act: int, to_act: int, on_midpoint: Callable) -> void :
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	if DisplayServer.get_name() == "headless":
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	var ov: = ActTransitionOverlay.new()
	ov.name = "ActTransitionOverlay"
	ov.layer = 115
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(ov)
	await ov._run(to_act, on_midpoint)
	if is_instance_valid(ov):
		ov.queue_free()


func _run(to_act: int, on_midpoint: Callable) -> void :
	var cfg: Dictionary = (THEMES.get(clampi(to_act, 1, 3), THEMES[2]) as Dictionary).duplicate(true)
	var act_cfg: = TowerActConfig.get_act(to_act)
	if act_cfg.has("ending_route_id"):
		cfg["title"] = str(act_cfg["name"])
		cfg["sub"] = str(act_cfg["subtitle"])
		cfg["col"] = act_cfg["accent_color"] as Color
	var accent: Color = cfg["col"] as Color

	var bg: = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.03, 0.02, 0.0)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var card: = Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -360.0;card.offset_top = -140.0
	card.offset_right = 360.0;card.offset_bottom = 140.0
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(720.0, 280.0)
	card.size = Vector2(720.0, 280.0)
	card.pivot_offset = card.size * 0.5
	card.modulate.a = 0.0
	card.scale = Vector2(0.86, 0.86)
	card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, accent, 12))
	add_child(card)

	var badge: = Label.new()
	badge.position = Vector2(24, 24);badge.size = Vector2(672, 28)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.text = "章节晋升"
	FontStyles.apply_title(badge)
	badge.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 22))
	badge.add_theme_constant_override("outline_size", 2)
	badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.42))
	card.add_child(badge)

	var title: = Label.new()
	title.position = Vector2(24, 62);title.size = Vector2(672, 58)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = str(cfg["title"])
	FontStyles.apply_title(title)
	title.add_theme_font_size_override("font_size", FontStyles.sz(38, 38, 44))
	title.add_theme_color_override("font_color", accent)
	title.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06))
	title.add_theme_constant_override("outline_size", 6)
	card.add_child(title)

	var sub: = Label.new()
	sub.position = Vector2(24, 132);sub.size = Vector2(672, 34)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = str(cfg["sub"])
	FontStyles.apply_body(sub)
	sub.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 22))
	sub.add_theme_constant_override("outline_size", 2)
	sub.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	card.add_child(sub)

	var pill: = Label.new()
	pill.position = Vector2(80, 186);pill.size = Vector2(560, 44)
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.text = "♥+1  推车已修  圣物已启"
	FontStyles.apply_body(pill)
	pill.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 22))
	pill.add_theme_constant_override("outline_size", 2)
	pill.add_theme_color_override("font_color", Color(0.62, 1.0, 0.72))
	card.add_child(pill)
	CurseUiHelper.attach_boss_curse_strip(card, RunData)
	MobileViewportHelper.attach_centered_layout(self)

	var tw_in: = create_tween()
	tw_in.set_ignore_time_scale(true)
	tw_in.tween_property(bg, "color:a", 0.94, 0.34)
	await tw_in.finished

	if on_midpoint.is_valid():
		on_midpoint.call()
	Sfx.play("slot_win", 0.02, -1.0)

	var tw_show: = create_tween()
	tw_show.set_ignore_time_scale(true)
	tw_show.tween_property(card, "modulate:a", 1.0, 0.24)
	tw_show.parallel().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_show.tween_interval(1.15)
	tw_show.tween_property(card, "modulate:a", 0.0, 0.3)
	tw_show.parallel().tween_property(bg, "color:a", 0.0, 0.36)
	await tw_show.finished
