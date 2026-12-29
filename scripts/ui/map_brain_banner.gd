extends RefCounted
class_name MapBrainBanner




static func build_brain_banner(parent: Control, opts: Dictionary) -> Panel:
	var pos: Vector2 = opts.get("position", Vector2(10.0, 50.0)) as Vector2
	var sz: Vector2 = opts.get("size", Vector2(816.0, 34.0)) as Vector2
	var brain_id: = str(opts.get("brain_id", ""))
	var hero_id: = str(opts.get("hero_id", ""))
	var bs: Dictionary = opts.get("brain_state", {}) as Dictionary
	var dr: Node = opts.get("data_registry", null) as Node

	var t: Dictionary = BrainTraitCatalog.get_trait(brain_id)
	var accent: Color = Color(0.84, 0.56, 0.88, 1.0)
	var title_txt: = ""
	var intro_txt: = ""
	var tip_txt: = ""

	if not t.is_empty():
		accent = t.get("accent", accent) as Color
		var b_name: = str(t.get("name", ""))
		var b_tag: = str(t.get("tag", ""))
		var b_sum: = str(t.get("summary", ""))
		var b_pros: = str(t.get("pros", ""))
		var b_cons: = str(t.get("cons", ""))
		var stack_suffix: = _format_persistent_stacks(brain_id, bs)
		title_txt = "%s · %s" % [b_name, b_tag] if not b_tag.is_empty() else b_name
		intro_txt = "%s%s｜%s" % [b_sum, stack_suffix, b_pros]
		tip_txt = "%s\n＋ %s\n－ %s" % [title_txt, b_pros, b_cons]
		if not stack_suffix.is_empty():
			tip_txt += "\n局内积累：%s" % stack_suffix.strip_edges()
	else:
		var h_name: = "经典园丁"
		var h_desc: = "均衡常规流派配置"
		if dr != null and dr.has_method("get_hero") and not hero_id.is_empty():
			var hero_v: Variant = dr.call("get_hero", hero_id)
			if hero_v is Object:
				var hero_obj: = hero_v as Object
				var dn: = str(hero_obj.get("display_name"))
				if not dn.is_empty():
					h_name = dn
				var desc: = str(hero_obj.get("description"))
				if not desc.is_empty():
					h_desc = desc
		title_txt = h_name
		intro_txt = h_desc
		tip_txt = "%s\n%s" % [h_name, h_desc]

	var box: = Panel.new()
	box.name = "MapBrainBanner"
	box.position = pos;box.size = sz
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.tooltip_text = tip_txt
	box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.09, 0.06, 0.94), accent.darkened(0.12)))
	parent.add_child(box)

	var ico_path: = str(t.get("icon_path", "")) if not t.is_empty() else ""
	var use_custom: = ico_path != "" and ResourceLoader.exists(ico_path)
	var ico_sz: = 24.0 if use_custom else 20.0
	var icon: = TextureRect.new()
	icon.position = Vector2(8.0 if use_custom else 10.0, (sz.y - ico_sz) * 0.5);icon.size = Vector2(ico_sz, ico_sz)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = VisualAssets.get_texture(ico_path if use_custom else "res://assets/ui/icon_brain.png")
	box.add_child(icon)

	var title_lbl: = _make_lbl(title_txt, Vector2(36.0, 3.0), Vector2(210.0, sz.y - 6.0), 13, accent, HORIZONTAL_ALIGNMENT_LEFT, true)
	box.add_child(title_lbl)

	var hint_lbl: = _make_lbl("", Vector2(sz.x - 86.0, 3.0), Vector2(76.0, sz.y - 6.0), 11, Color(0.84, 0.78, 0.62, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, false)
	box.add_child(hint_lbl)

	var rs: = int(opts.get("run_seed", 0))
	var boss_n: = str(opts.get("boss_name", ""))
	var right_w: = 250.0 if (boss_n != "" and rs > 0) else (150.0 if (boss_n != "" or rs > 0) else 86.0)
	var intro_lbl: = _make_lbl(intro_txt, Vector2(252.0, 3.0), Vector2(maxf(100.0, sz.x - 262.0 - right_w), sz.y - 6.0), 12, Color(0.94, 0.93, 0.86, 0.96), HORIZONTAL_ALIGNMENT_LEFT, true)
	var parts: Array[String] = []
	if boss_n != "":
		parts.append("%s" % boss_n)
		box.tooltip_text += "\n本幕首领：%s" % boss_n
	if rs > 0:
		var s_str: = RunRngService.format_seed(rs)
		parts.append("种子:%s" % s_str)
		box.tooltip_text += "\n本局种子：%s" % s_str
	if not parts.is_empty():
		hint_lbl.text = "  ".join(parts)
		hint_lbl.position.x = sz.x - right_w - 8.0
		hint_lbl.size.x = right_w
	box.add_child(intro_lbl)
	return box


static func _format_persistent_stacks(brain_id: String, bs: Dictionary) -> String:
	if brain_id == "ocd":
		var perm: = int(bs.get("ocd_perm", 0))
		if perm > 0:
			return " [永久 %d/10层]" % perm
	elif brain_id == "masochist":
		var ms: Dictionary = MasochistBloodHelper.get_state()
		var p_st: int = int(ms.get("perm_start_stacks", 0))
		var pend_st: int = int(ms.get("pending_stacks", 0))
		var parts: Array[String] = []
		if p_st > 0: parts.append("永久起手+%d/%d" % [p_st, MasochistBloodHelper.PERM_START_CAP])
		if pend_st > 0: parts.append("下战血怒+%d" % pend_st)
		if not parts.is_empty():
			return " [%s]" % " · ".join(parts)
	return ""


static func _make_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, align: int, clip_ellipsis: bool = false) -> Label:
	var l: = Label.new()
	if clip_ellipsis:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	l.text = txt;l.position = pos;l.size = sz
	return l
