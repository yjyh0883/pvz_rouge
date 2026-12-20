extends RefCounted
class_name StampNoteRenderer

## 大脑通关便利贴印章渲染器（以撒风格便利贴 + 迷你印记圆点）


static func build_note(parent: Control, brain_id: String, pos: Vector2, sz: Vector2 = Vector2(104.0, 88.0), show_brain_title: bool = false) -> Panel:
	var stamps := MetaProgressionService.get_brain_stamps(brain_id)
	var f_style := MetaProgressionService.get_note_frame_style()
	var bg_col: Color = f_style.get("bg", Color(0.95, 0.90, 0.72)) as Color
	var bd_col: Color = f_style.get("border", Color(0.56, 0.42, 0.22)) as Color

	var note := Panel.new()
	note.name = "StampNote_" + brain_id
	note.position = pos
	note.size = sz
	note.rotation_degrees = -2.0
	note.pivot_offset = sz * 0.5
	note.mouse_filter = Control.MOUSE_FILTER_PASS

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = bd_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(2, 3)
	note.add_theme_stylebox_override("panel", sb)

	var top_y := 4.0
	if show_brain_title:
		var tr := BrainTraitCatalog.get_trait(brain_id)
		var b_lbl := _lbl(str(tr.get("name", brain_id)), Vector2(6, 4), Vector2(sz.x - 12, 20), 12, Color(0.18, 0.11, 0.05))
		note.add_child(b_lbl)
		top_y = 24.0

	var max_asc := MetaProgressionService.get_brain_max_ascension(brain_id)
	var hdr_txt := ("便利贴 %d/6 · A%d" % [stamps.size(), max_asc]) if max_asc >= 0 else ("通关便利贴 %d/6" % stamps.size())
	var hdr := _lbl(hdr_txt, Vector2(4, top_y), Vector2(sz.x - 8, 16), 10, Color(0.32, 0.20, 0.08))
	note.add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(6, top_y + 18.0)
	grid.size = Vector2(sz.x - 12.0, sz.y - top_y - 22.0)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(grid)

	var cell_w := maxf(24.0, (grid.size.x - 8.0) / 3.0)
	var cell_h := maxf(20.0, (grid.size.y - 4.0) / 2.0)
	var tip_lines: Array[String] = ["便利贴边框：%s（%d/6 印章）" % [str(f_style.get("name", "牛皮便利贴")), stamps.size()]]
	for s_v in MetaProgressionService.STAMP_SLOTS:
		var sd := s_v as Dictionary
		var key := str(sd["key"])
		var has_it := key in stamps
		var ink: Color = sd["color"] as Color
		var cell := Panel.new()
		cell.custom_minimum_size = Vector2(cell_w, cell_h)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(ink.r, ink.g, ink.b, 0.90) if has_it else Color(0.55, 0.50, 0.42, 0.20)
		csb.border_color = Color(ink.lightened(0.35), 1.0) if has_it else Color(0.42, 0.36, 0.28, 0.35)
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(4)
		cell.add_theme_stylebox_override("panel", csb)
		var cl := _lbl(str(sd["label"]), Vector2.ZERO, Vector2(cell_w, cell_h), 11 if sz.x < 130.0 else 13, Color(1.0, 0.97, 0.88) if has_it else Color(0.42, 0.36, 0.28, 0.72), not has_it)
		cl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cell.add_child(cl)
		grid.add_child(cell)
		tip_lines.append("%s %s" % ["✓" if has_it else "○", str(sd["title"])])

	note.tooltip_text = "\n".join(tip_lines)
	parent.add_child(note)
	return note


static func add_mini_dots(parent: Control, brain_id: String, pos: Vector2) -> HBoxContainer:
	var stamps := MetaProgressionService.get_brain_stamps(brain_id)
	var row := HBoxContainer.new()
	row.position = pos
	row.size = Vector2(56, 10)
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s_v in MetaProgressionService.STAMP_SLOTS:
		var sd := s_v as Dictionary
		var has_it := str(sd["key"]) in stamps
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(7, 7)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ink: Color = sd["color"] as Color
		dot.color = ink if has_it else Color(0.45, 0.42, 0.38, 0.35)
		row.add_child(dot)
	parent.add_child(row)
	return row


static func _lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, clean_ink: bool = true) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if clean_ink:
		FontStyles.apply_clean_ink(l, col, fsz, false)
	else:
		l.add_theme_font_size_override("font_size", fsz)
		l.add_theme_color_override("font_color", col)
	return l
