extends RefCounted
class_name SpecialtyAwakenHelper

## Act I 中途流派专精觉醒 3 选 1 弹窗辅助


static func try_open(host: Control, on_picked: Callable) -> bool:
	if host == null or not is_instance_valid(host):
		return false
	if not RunModifierHelper.is_specialty_pending(RunData) or RunModifierHelper.get_specialty_id(RunData) != "":
		return false
	var old := host.get_node_or_null("SpecialtyAwakenOverlay")
	if old != null:
		return true

	var ov := Control.new()
	ov.name = "SpecialtyAwakenOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 68

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.84)
	ov.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(120, 120); panel.size = Vector2(1040, 480)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.95, 0.74, 0.24, 1.0)))
	ov.add_child(panel)

	var title := Label.new()
	title.position = Vector2(20, 22); title.size = Vector2(1000, 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "✦ 第一幕流派觉醒：为当前大脑择定 1 项核心专精 ✦"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
	panel.add_child(title)

	var sub := Label.new()
	sub.position = Vector2(20, 62); sub.size = Vector2(1000, 26)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "专精将与大脑特质叠加生效，并引导后续流派芯片与双核共振出现"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.86, 0.90, 0.82))
	panel.add_child(sub)

	var row := HBoxContainer.new()
	row.position = Vector2(36, 106); row.size = Vector2(968, 340)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	var choices := SpecialtyCatalog.roll_awakening_choices(RunData, 3)
	RunTelemetryService.present(RunData, "specialty", choices)
	for sp in choices:
		var sid := str(sp["id"]); var col: Color = sp["color"] as Color
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(304, 326); btn.flat = false
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.14, 0.16, 0.22, 0.98), col))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.22, 0.14, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.03)
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 16; vb.offset_top = 24; vb.offset_right = -16; vb.offset_bottom = -20
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_theme_constant_override("separation", 18)
		btn.add_child(vb)
		vb.add_child(_lbl("【%s】" % str(sp.get("fit_tag", "专精")), 14, col))
		vb.add_child(_lbl(str(sp["name"]), 24, Color(1.0, 0.94, 0.42)))
		vb.add_child(_lbl(str(sp["title"]), 16, col.lightened(0.2)))
		vb.add_child(_lbl(str(sp["desc"]), 16, Color(0.96, 0.95, 0.88)))
		btn.pressed.connect(func() -> void:
			RunModifierHelper.set_specialty_id(RunData, sid)
			RunTelemetryService.choose(RunData, "specialty", "pick", sp)
			RunData.record_buff_acquired("流派专精：" + str(sp["name"]), str(sp["desc"]), "specialty")
			FeedbackFX.spawn_buff_banner(host, "流派觉醒：" + str(sp["name"]), str(sp["desc"]), col, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
			Sfx.play("relic_gain", 0.04)
			ov.queue_free()
			if on_picked.is_valid():
				on_picked.call(sid)
		)
		row.add_child(btn)

	host.add_child(ov)
	return true


static func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	return l
