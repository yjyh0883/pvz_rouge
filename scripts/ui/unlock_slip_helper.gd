extends RefCounted
class_name UnlockSlipHelper




class _SlipLayer extends CanvasLayer:
	var ids: Array[String] = []
	var custom_slips: Array[Dictionary] = []
	var idx: int = 0
	var _card: Panel
	var _ico: TextureRect
	var _name_l: Label
	var _desc_l: Label
	var _rew_l: Label
	var _hint_l: Label

	func _ready() -> void :
		process_mode = Node.PROCESS_MODE_ALWAYS
		if layer < 150:
			layer = 150
		var dim: = ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.02, 0.01, 0.62)
		add_child(dim)

		_card = Panel.new()
		_card.set_anchors_preset(Control.PRESET_CENTER)
		_card.offset_left = -280.0;_card.offset_top = -148.0
		_card.offset_right = 280.0;_card.offset_bottom = 148.0
		_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_card.grow_vertical = Control.GROW_DIRECTION_BOTH
		_card.custom_minimum_size = Vector2(560, 296)
		_card.size = Vector2(560, 296)
		var sb: = StyleBoxFlat.new()
		sb.bg_color = Color(0.96, 0.92, 0.78)
		sb.border_color = Color(0.56, 0.36, 0.14)
		sb.set_border_width_all(4);sb.set_corner_radius_all(12)
		sb.shadow_color = Color(0, 0, 0, 0.55);sb.shadow_size = 14
		sb.shadow_offset = Vector2(0, 6)
		_card.add_theme_stylebox_override("panel", sb)
		add_child(_card)

		var hdr: = UnlockSlipHelper._lbl("秘密已解锁", Vector2(20, 14), Vector2(520, 34), 24, Color(0.6, 0.15, 0.08), false, HORIZONTAL_ALIGNMENT_CENTER, true, true)
		_card.add_child(hdr)

		var rule: = ColorRect.new()
		rule.position = Vector2(160, 50);rule.size = Vector2(240, 2)
		rule.color = Color(0.58, 0.38, 0.16, 0.3);rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(rule)

		var ico_bg: = Panel.new()
		ico_bg.position = Vector2(234, 58);ico_bg.size = Vector2(92, 82)
		ico_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var isb: = StyleBoxFlat.new()
		isb.bg_color = Color(0.9, 0.84, 0.66, 0.72);isb.border_color = Color(0.66, 0.48, 0.24, 0.45)
		isb.set_border_width_all(1);isb.set_corner_radius_all(10)
		ico_bg.add_theme_stylebox_override("panel", isb)
		_card.add_child(ico_bg)

		_ico = TextureRect.new()
		_ico.position = Vector2(244, 62);_ico.size = Vector2(72, 72)
		_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_card.add_child(_ico)

		_name_l = UnlockSlipHelper._lbl("", Vector2(24, 144), Vector2(512, 30), 22, Color(0.16, 0.09, 0.04), false, HORIZONTAL_ALIGNMENT_CENTER, true, true)
		_card.add_child(_name_l)
		_desc_l = UnlockSlipHelper._lbl("", Vector2(28, 175), Vector2(504, 30), 15, Color(0.28, 0.2, 0.12), true, HORIZONTAL_ALIGNMENT_CENTER, true)
		_card.add_child(_desc_l)

		var rew_pill: = Panel.new()
		rew_pill.position = Vector2(60, 210);rew_pill.size = Vector2(440, 34)
		rew_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rsb: = StyleBoxFlat.new()
		rsb.bg_color = Color(0.84, 0.92, 0.78, 0.96);rsb.border_color = Color(0.32, 0.56, 0.24, 0.75)
		rsb.set_border_width_all(1);rsb.set_corner_radius_all(8)
		rew_pill.add_theme_stylebox_override("panel", rsb)
		_card.add_child(rew_pill)

		_rew_l = UnlockSlipHelper._lbl("", Vector2(68, 211), Vector2(424, 32), 16, Color(0.08, 0.38, 0.14), true, HORIZONTAL_ALIGNMENT_CENTER, true)
		_card.add_child(_rew_l)
		_hint_l = UnlockSlipHelper._lbl("", Vector2(28, 254), Vector2(504, 26), 13, Color(0.42, 0.32, 0.21), false, HORIZONTAL_ALIGNMENT_CENTER, true)
		_card.add_child(_hint_l)

		var btn: = Button.new()
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_next_slip)
		_card.add_child(btn)
		_render_cur()

	func _notification(what: int) -> void :
		if what == NOTIFICATION_WM_GO_BACK_REQUEST:
			MobileViewportHelper.mark_back_consumed()
			_next_slip()

	func _unhandled_input(event: InputEvent) -> void :
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_next_slip()

	func _render_cur() -> void :
		var total: = custom_slips.size() if not custom_slips.is_empty() else ids.size()
		if idx < 0 or idx >= total:
			queue_free();return
		var ach: = custom_slips[idx] if not custom_slips.is_empty() else AchievementCatalog.get_by_id(ids[idx])
		_ico.texture = VisualAssets.get_texture(str(ach.get("icon_path", "res://assets/ui/icon_trophy.png")))
		_name_l.text = str(ach.get("name", ids[idx] if idx < ids.size() else ""))
		_desc_l.text = str(ach.get("desc", ""))
		_rew_l.text = str(ach.get("unlock_label", "解锁新内容"))
		_hint_l.text = "继续 %d/%d" % [idx + 1, total]
		_card.scale = Vector2(0.88, 0.88);_card.pivot_offset = _card.size * 0.5
		var tw: = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS);tw.set_ignore_time_scale(true)
		tw.tween_property(_card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _next_slip() -> void :
		Sfx.play("ui_click", 0.04)
		var total: = custom_slips.size() if not custom_slips.is_empty() else ids.size()
		idx += 1
		if idx >= total:
			queue_free()
		else:
			_render_cur()


static func _resolve_top_layer(host: Node) -> int:
	var best: int = 150
	var cur: Node = host
	while cur != null:
		if cur is CanvasLayer:
			best = maxi(best, (cur as CanvasLayer).layer + 20)
		cur = cur.get_parent()
	return best


static func show_queued_slips(host: Node, achievement_ids: Array[String], custom_slips: Array[Dictionary] = []) -> CanvasLayer:
	if host == null:
		return null
	var merged: Array[Dictionary] = []
	for aid: String in achievement_ids:
		var ach: Dictionary = AchievementCatalog.get_by_id(aid)
		if not ach.is_empty():
			merged.append(ach)
		else:
			merged.append({"name": aid, "desc": "", "unlock_label": "解锁新内容"})
	for cs: Dictionary in custom_slips:
		merged.append(cs.duplicate(true))
	if merged.is_empty():
		return null
	var old: Node = host.get_node_or_null("UnlockSlipLayer")
	if old != null and is_instance_valid(old):
		old.queue_free()
	var ov: = _SlipLayer.new()
	ov.name = "UnlockSlipLayer"
	ov.layer = _resolve_top_layer(host)
	ov.custom_slips = merged
	Sfx.play("relic_gain", 0.03)
	host.add_child(ov)
	return ov


static func show_slips(host: Node, achievement_ids: Array[String]) -> CanvasLayer:
	return show_queued_slips(host, achievement_ids, [])


static func show_custom_slips(host: Node, slips: Array[Dictionary]) -> CanvasLayer:
	return show_queued_slips(host, [], slips)


static func _lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, wrap: bool = false, align: int = HORIZONTAL_ALIGNMENT_CENTER, on_paper: bool = false, use_title: bool = false) -> Label:
	var l: = Label.new()
	l.text = txt;l.position = pos;l.size = sz
	l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_paper:
		FontStyles.apply_clean_ink(l, col, fsz, use_title)
	else:
		l.add_theme_font_size_override("font_size", fsz)
		l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
