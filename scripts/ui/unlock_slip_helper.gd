extends RefCounted
class_name UnlockSlipHelper

## 成就解锁纸条弹窗（以撒「秘密已解锁」）与入幕 Boss 公示非阻塞横幅


class _SlipLayer extends CanvasLayer:
	var ids: Array[String] = []
	var idx: int = 0
	var _card: Panel
	var _ico: TextureRect
	var _name_l: Label
	var _desc_l: Label
	var _rew_l: Label
	var _hint_l: Label

	func _ready() -> void:
		layer = 110
		process_mode = Node.PROCESS_MODE_ALWAYS
		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.02, 0.01, 0.62)
		add_child(dim)

		_card = Panel.new()
		_card.position = Vector2(360, 200); _card.size = Vector2(560, 280)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.95, 0.90, 0.74)
		sb.border_color = Color(0.56, 0.36, 0.14)
		sb.set_border_width_all(4); sb.set_corner_radius_all(10)
		sb.shadow_color = Color(0, 0, 0, 0.55); sb.shadow_size = 12
		_card.add_theme_stylebox_override("panel", sb)
		add_child(_card)

		var hdr := UnlockSlipHelper._lbl("✦ 秘密已解锁 ✦", Vector2(20, 16), Vector2(520, 34), 24, Color(0.56, 0.16, 0.08))
		_card.add_child(hdr)

		_ico = TextureRect.new()
		_ico.position = Vector2(244, 58); _ico.size = Vector2(72, 72)
		_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_card.add_child(_ico)

		_name_l = UnlockSlipHelper._lbl("", Vector2(24, 134), Vector2(512, 32), 20, Color(0.18, 0.10, 0.04))
		_card.add_child(_name_l)
		_desc_l = UnlockSlipHelper._lbl("", Vector2(28, 168), Vector2(504, 34), 14, Color(0.32, 0.22, 0.12), true)
		_card.add_child(_desc_l)
		_rew_l = UnlockSlipHelper._lbl("", Vector2(28, 202), Vector2(504, 32), 16, Color(0.12, 0.44, 0.18), true)
		_card.add_child(_rew_l)
		_hint_l = UnlockSlipHelper._lbl("", Vector2(28, 240), Vector2(504, 24), 12, Color(0.45, 0.34, 0.22))
		_card.add_child(_hint_l)

		var btn := Button.new()
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.flat = true
		btn.pressed.connect(_next_slip)
		_card.add_child(btn)
		_render_cur()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_next_slip()

	func _render_cur() -> void:
		if idx < 0 or idx >= ids.size():
			queue_free(); return
		var ach := AchievementCatalog.get_by_id(ids[idx])
		_ico.texture = VisualAssets.get_texture(str(ach.get("icon_path", "res://assets/ui/icon_trophy.png")))
		_name_l.text = str(ach.get("name", ids[idx]))
		_desc_l.text = str(ach.get("desc", ""))
		_rew_l.text = "★ " + str(ach.get("unlock_label", "解锁新内容"))
		_hint_l.text = "点击纸条继续 (%d/%d)" % [idx + 1, ids.size()]
		_card.scale = Vector2(0.88, 0.88); _card.pivot_offset = _card.size * 0.5
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS); tw.set_ignore_time_scale(true)
		tw.tween_property(_card, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _next_slip() -> void:
		Sfx.play("ui_click", 0.04)
		idx += 1
		if idx >= ids.size():
			queue_free()
		else:
			_render_cur()


static func show_slips(host: Node, achievement_ids: Array[String]) -> CanvasLayer:
	if host == null or achievement_ids.is_empty():
		return null
	var ov := _SlipLayer.new()
	ov.name = "UnlockSlipLayer"
	ov.ids = achievement_ids.duplicate()
	host.add_child(ov)
	return ov


static func try_announce_act_boss(host: Control, rd: Node) -> Panel:
	if host == null or rd == null or not rd.has_method("get_current_layer"):
		return null
	if int(rd.call("get_current_layer")) != 0:
		return null
	if not (rd.get("last_wave_settlement") as Dictionary).is_empty() or int(rd.get("pending_level_ups")) > 0:
		return null
	var act := maxi(1, int(rd.get("current_act")))
	if act in RunMetaHelper.get_announced_acts(rd):
		return null
	RunMetaHelper.mark_act_announced(rd, act)

	var old := host.get_node_or_null("ActBossAnnouncement")
	if old != null:
		old.queue_free()
	var act_cfg := TowerActConfig.get_act(act)
	var b_info := BossRosterCatalog.resolve_boss_display(act, {}, RunMetaHelper.get_act_boss_id(rd))
	var b_id := str(b_info.get("boss_id", act_cfg.get("boss_id", "bucket")))
	var b_name := str(b_info.get("boss_name", act_cfg.get("boss_name", "阶段首领")))
	var b_tip := str(b_info.get("boss_tip", act_cfg.get("subtitle", "")))

	var panel := Panel.new()
	panel.name = "ActBossAnnouncement"
	panel.position = Vector2(310, 88); panel.size = Vector2(660, 72); panel.z_index = 45
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.22, 0.11, 0.08, 0.96), Color(0.98, 0.42, 0.28, 1.0)))
	host.add_child(panel)

	var ico := TextureRect.new()
	ico.position = Vector2(12, 10); ico.size = Vector2(52, 52); ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = VisualAssets.get_zombie_portrait(b_id)
	panel.add_child(ico)

	var t_l := _lbl("👑 %s · 本幕首领公示：%s" % [str(act_cfg.get("short", "第I幕")), b_name], Vector2(72, 8), Vector2(490, 26), 17, Color(1.0, 0.88, 0.34), false, HORIZONTAL_ALIGNMENT_LEFT)
	panel.add_child(t_l)
	var d_l := _lbl(b_tip, Vector2(72, 34), Vector2(576, 32), 12, Color(0.96, 0.94, 0.86), true, HORIZONTAL_ALIGNMENT_LEFT)
	panel.add_child(d_l)
	var x_l := _lbl("点击关闭", Vector2(566, 8), Vector2(84, 22), 11, Color(0.84, 0.78, 0.66), false, HORIZONTAL_ALIGNMENT_RIGHT)
	panel.add_child(x_l)

	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			panel.queue_free()
	)
	var tw := panel.create_tween()
	tw.tween_interval(4.2)
	tw.tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(panel.queue_free)
	return panel


static func _lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, wrap: bool = false, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = txt; l.position = pos; l.size = sz
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
