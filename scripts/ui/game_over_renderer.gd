extends RefCounted
class_name GameOverRenderer

## 极简终局结算首屏渲染器 v2.0（去框化留白、独立植物立绘、单行合并名称★N、14枚图标上限、条件新解锁）

const MAX_RELIC_ICONS: int = 14


static func build_summary(root: Control, snapshot: Dictionary, callbacks: Dictionary = {}) -> Control:
	var old: Node = root.get_node_or_null("SummaryRoot")
	if old != null:
		root.remove_child(old); old.queue_free()

	var summary := Control.new()
	summary.name = "SummaryRoot"
	summary.position = Vector2(40.0, 16.0)
	summary.size = Vector2(1200.0, 594.0)
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(summary)

	_build_subtitle_and_identity(summary, snapshot)
	_build_core_stats_row(summary, snapshot)
	_build_active_lineup(summary, root, snapshot)
	_build_relic_icon_strip(summary, root, snapshot, callbacks)
	_build_new_unlock_line(summary, snapshot)
	return summary


static func _build_subtitle_and_identity(summary: Control, snap: Dictionary) -> void:
	var outcome: String = str(snap.get("outcome", "victory"))
	var sub_txt: String = ""
	var sub_col: Color = Color(0.98, 0.94, 0.80)
	match outcome:
		"victory":
			var epi: String = str(snap.get("epilogue", ""))
			sub_txt = epi if epi != "" else ("三幕家园远征" if not bool(snap.get("is_special_ending", false)) else "异界远征全破")
			sub_col = Color(1.0, 0.94, 0.72)
		"survival":
			var si: Dictionary = snap.get("survival_info", {}) as Dictionary
			var pen: int = int(si.get("escape_penalty", 0))
			var bname: String = str(si.get("boss_name", "终局首领"))
			sub_txt = "消耗 %d♥，从%s手中逃生 · 本局未计通关" % [pen, bname]
			sub_col = Color(1.0, 0.82, 0.48)
		"travel_end":
			var tr_r: int = maxi(1, int(snap.get("travel_round", 1)))
			var tr_b: int = maxi(int(snap.get("travel_cleared_round", 0)), int(snap.get("travel_best_round", 0)))
			sub_txt = "止步第 %d 轮 · 历史最佳第 %d 轮" % [tr_r, tr_b]
			sub_col = Color(0.82, 0.88, 1.0)
		_:
			var dctx: Dictionary = snap.get("defeat_context", {}) as Dictionary
			var gf: int = int(snap.get("global_floor", 1))
			var tf: int = int(snap.get("total_floors", 36))
			var act_s: String = str(dctx.get("act_name", "第 %d 幕" % int(snap.get("act", 1))))
			var n_name: String = str(dctx.get("node_name", "防线失守"))
			var hz: String = str(dctx.get("hazard_name", ""))
			sub_txt = "%s · 第 %d/%d 层 · %s%s" % [act_s, gf, tf, n_name, (" · " + hz) if hz != "" else ""]
			sub_col = Color(1.0, 0.80, 0.74)

	var sub_l := _make_lbl(sub_txt, 17, sub_col, HORIZONTAL_ALIGNMENT_CENTER, true)
	sub_l.name = "OutcomeSubtitle"
	sub_l.position = Vector2(100.0, 62.0); sub_l.size = Vector2(1000.0, 30.0)
	summary.add_child(sub_l)

	var asc: int = int(snap.get("ascension", 0))
	var id_txt: String = "%s · %s%s" % [str(snap.get("brain_name", "")), str(snap.get("difficulty_name", "标准")), (" · A%d" % asc) if asc > 0 else ""]
	var id_l := _make_lbl(id_txt, 15, Color(0.88, 0.84, 0.74), HORIZONTAL_ALIGNMENT_CENTER, false)
	id_l.name = "IdentityLine"
	id_l.position = Vector2(160.0, 92.0); id_l.size = Vector2(880.0, 26.0)
	summary.add_child(id_l)


static func _build_core_stats_row(summary: Control, snap: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.name = "CoreStatsRow"
	row.position = Vector2(200.0, 126.0); row.size = Vector2(800.0, 36.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 46)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.add_child(row)

	var lv: int = int(snap.get("lives_left", 0))
	var mlv: int = maxi(1, int(snap.get("max_lives", 5)))
	row.add_child(_make_lbl("♥ %d/%d" % [lv, mlv], 18, Color(1.0, 0.56, 0.52), HORIZONTAL_ALIGNMENT_CENTER))

	var kills: int = int(snap.get("total_zombies_killed", 0))
	row.add_child(_make_lbl("☠ %d" % kills, 18, Color(0.96, 0.93, 0.84), HORIZONTAL_ALIGNMENT_CENTER))

	var dur: float = float(snap.get("total_duration_sec", 0.0))
	var third_txt: String = ("◷ %s" % RunHistoryService.format_duration(dur)) if dur > 0.5 else ("第 %d/%d 层" % [int(snap.get("global_floor", 1)), int(snap.get("total_floors", 36))])
	row.add_child(_make_lbl(third_txt, 18, Color(0.96, 0.90, 0.68), HORIZONTAL_ALIGNMENT_CENTER))


static func _build_active_lineup(summary: Control, root: Control, snap: Dictionary) -> void:
	var sec := Control.new()
	sec.name = "DeckSummarySection"
	sec.position = Vector2(10.0, 174.0); sec.size = Vector2(1180.0, 266.0)
	sec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.add_child(sec)

	var raw_list: Variant = snap.get("battle_deck", [])
	var list: Array = raw_list as Array if (raw_list is Array and not (raw_list as Array).is_empty()) else (snap.get("deck", []) as Array if snap.get("deck") is Array else [])
	if list.is_empty():
		var emp := _make_lbl("本局无出战植物", 16, Color(0.84, 0.80, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
		emp.set_anchors_preset(Control.PRESET_FULL_RECT); emp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sec.add_child(emp); return

	var cnt: int = list.size()
	var is_two_row: bool = cnt >= 9
	var sprite_sz: float = 88.0 if cnt <= 6 else (74.0 if cnt <= 8 else 62.0)
	var slot_w: float = 164.0 if cnt <= 6 else (136.0 if cnt <= 8 else 176.0)
	var gap_x: float = 16.0 if cnt <= 6 else (8.0 if cnt <= 8 else 12.0)
	var slot_h: float = sprite_sz + (52.0 if is_two_row else 56.0)

	var rows_data: Array[Array] = []
	if is_two_row:
		var top_n: int = int(ceil(float(cnt) * 0.5))
		rows_data.append(list.slice(0, top_n))
		rows_data.append(list.slice(top_n, cnt))
	else:
		rows_data.append(list)

	var row_gap: float = 12.0
	var total_h: float = float(rows_data.size()) * slot_h + float(maxi(0, rows_data.size() - 1)) * row_gap
	var start_y: float = maxf(4.0, (sec.size.y - total_h) * 0.5)

	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = loop.root.get_node_or_null("DataRegistry") if loop != null else null
	for ri: int in range(rows_data.size()):
		var r_list: Array = rows_data[ri]
		var r_w: float = float(r_list.size()) * slot_w + float(maxi(0, r_list.size() - 1)) * gap_x
		var cur_x: float = (sec.size.x - r_w) * 0.5
		var cur_y: float = start_y + float(ri) * (slot_h + row_gap)
		for s_v: Variant in r_list:
			if not (s_v is Dictionary): continue
			var s: Dictionary = s_v as Dictionary
			var slot := _build_plant_slot(root, s, dr, Vector2(cur_x, cur_y), Vector2(slot_w, slot_h), sprite_sz)
			sec.add_child(slot)
			cur_x += slot_w + gap_x


static func _build_plant_slot(root: Control, s: Dictionary, dr: Node, pos: Vector2, sz: Vector2, sprite_sz: float) -> Control:
	var pid: String = str(s.get("plant_id", "peashooter"))
	var tier: int = clampi(int(s.get("star", 1)), 1, 4)
	var is_im: bool = bool(s.get("is_imitater", false))
	var ins_id: String = str(s.get("inscription", ""))
	var pd: Resource = dr.call("get_plant", pid) as Resource if dr != null else null
	var pname: String = ("仿·" if is_im else "") + (str(pd.get("plant_name")) if pd != null else pid)
	var tc: Color = StatPipeline.get_star_color(tier)

	var holder := Control.new()
	holder.name = "PlantSlot_" + pid
	holder.position = pos; holder.size = sz
	holder.mouse_filter = Control.MOUSE_FILTER_STOP

	var shadow := Panel.new()
	shadow.position = Vector2((sz.x - sprite_sz * 0.72) * 0.5, sprite_sz - 6.0)
	shadow.size = Vector2(sprite_sz * 0.72, 12.0)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh_sb := StyleBoxFlat.new()
	sh_sb.bg_color = Color(0.0, 0.0, 0.0, 0.38); sh_sb.set_corner_radius_all(8)
	shadow.add_theme_stylebox_override("panel", sh_sb)
	holder.add_child(shadow)

	var ico := TextureRect.new()
	ico.position = Vector2((sz.x - sprite_sz) * 0.5, 0.0); ico.size = Vector2(sprite_sz, sprite_sz)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_plant_portrait(pid)
	holder.add_child(ico)

	if ins_id != "" and CardInscriptionService.is_valid(ins_id):
		var idef: Dictionary = CardInscriptionService.get_def(ins_id)
		var dia := Label.new()
		dia.name = "InscriptionDiamond"
		dia.text = "◆"
		dia.position = Vector2((sz.x + sprite_sz) * 0.5 - 12.0, -2.0); dia.size = Vector2(20.0, 20.0)
		dia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dia.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dia.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 18))
		dia.add_theme_color_override("font_color", idef.get("color", Color(1.0, 0.84, 0.24)) as Color)
		dia.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
		dia.add_theme_constant_override("outline_size", 2)
		holder.add_child(dia)

	var lbl_h: float = maxf(28.0, sz.y - sprite_sz - 4.0)
	var name_row := RichTextLabel.new()
	name_row.bbcode_enabled = true; name_row.fit_content = false; name_row.scroll_active = false
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.position = Vector2(0.0, sprite_sz + 4.0); name_row.size = Vector2(sz.x, lbl_h)
	var fsz: int = FontStyles.sz(15, 18, 20)
	name_row.add_theme_font_size_override("normal_font_size", fsz)
	name_row.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	name_row.add_theme_constant_override("outline_size", 2)
	FontStyles.apply_body(name_row)
	var star_hex: String = tc.lightened(0.28).to_html(false)
	name_row.text = "[center][color=#fbf6e8]%s[/color] [color=#%s]★%d[/color][/center]" % [pname, star_hex, tier]
	holder.add_child(name_row)

	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.flat = true; btn.focus_mode = Control.FOCUS_NONE
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func() -> void:
		var lines: Array[String] = []
		if is_im: lines.append("模仿者拟态（本阶 %d）" % int(s.get("imitater_tier", tier)))
		if ins_id != "" and CardInscriptionService.is_valid(ins_id):
			var idf: Dictionary = CardInscriptionService.get_def(ins_id)
			lines.append("铭文【%s】：%s" % [str(idf.get("name", ins_id)), str(idf.get("desc", ""))])
		var tr_map: Dictionary = PlantGrowthService.TIER_TRAITS.get(pid, {}) as Dictionary
		if tier >= 3 and tr_map.has(tier):
			lines.append(str((tr_map[tier] as Dictionary).get("desc", "")))
		if lines.is_empty():
			lines.append("本局出战阵容成员")
		GameOverPopoverHelper.show_popover(root, holder.global_position + Vector2(sz.x * 0.5, 8.0), "%s  ★%d" % [pname, tier], "出战植物", "\n".join(lines), tc)
	)
	holder.add_child(btn)
	return holder


static func _build_relic_icon_strip(summary: Control, root: Control, snap: Dictionary, callbacks: Dictionary) -> void:
	var strip := HBoxContainer.new()
	strip.name = "BuffSummarySection"
	strip.position = Vector2(100.0, 448.0); strip.size = Vector2(1000.0, 52.0)
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 8)
	summary.add_child(strip)

	var entries: Array[Dictionary] = GameOverPopoverHelper.collect_relic_entries(snap)
	if entries.is_empty():
		strip.visible = false; return

	var show_n: int = mini(MAX_RELIC_ICONS, entries.size())
	for i: int in range(show_n):
		strip.add_child(GameOverPopoverHelper.make_relic_icon_btn(root, entries[i]))

	if entries.size() > MAX_RELIC_ICONS:
		var extra: int = entries.size() - MAX_RELIC_ICONS
		var more_btn := Button.new()
		more_btn.name = "RelicsOverflowButton"
		more_btn.custom_minimum_size = Vector2(48.0, 48.0)
		more_btn.text = "+%d" % extra
		more_btn.focus_mode = Control.FOCUS_NONE
		more_btn.process_mode = Node.PROCESS_MODE_ALWAYS
		more_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
		VisualAssets.apply_stone_button_style(more_btn)
		more_btn.pressed.connect(func() -> void:
			var cb: Variant = callbacks.get("on_open_report")
			if cb is Callable and (cb as Callable).is_valid(): (cb as Callable).call("ReportRelicsSection")
		)
		strip.add_child(more_btn)


static func _build_new_unlock_line(summary: Control, snap: Dictionary) -> void:
	var raw_u: Variant = snap.get("newly_earned_unlocks", [])
	if not (raw_u is Array) or (raw_u as Array).is_empty():
		return
	var parts: Array[String] = []
	for uv: Variant in (raw_u as Array):
		parts.append(str(uv))
	var line := _make_lbl("★ " + " · ".join(parts), 15, Color(1.0, 0.90, 0.44), HORIZONTAL_ALIGNMENT_CENTER, true)
	line.name = "NewUnlockLine"
	line.position = Vector2(120.0, 514.0); line.size = Vector2(960.0, 36.0)
	summary.add_child(line)


static func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 1), maxi(22, sz + 4)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", 2)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
