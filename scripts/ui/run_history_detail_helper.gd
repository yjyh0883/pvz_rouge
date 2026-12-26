extends RefCounted
class_name RunHistoryDetailHelper

## 对局记录右侧详情渲染器（头卡/种子操作、KPI 网格、阵容墙、圣物饰品墙、逐战明细、增益轨迹）


static func render_detail(parent: Control, rec: Dictionary, callbacks: Dictionary) -> void:
	for c: Node in parent.get_children():
		parent.remove_child(c); c.queue_free()
	if rec.is_empty():
		var empty_l: Label = _lbl("请选择左侧一条对局记录查看详细战报", 15, Color(0.76, 0.72, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
		empty_l.custom_minimum_size = Vector2(620 if PlatformProfile.is_mobile() else 660, 260); empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		parent.add_child(empty_l); return
	var won: bool = bool(rec.get("victory", false))
	var mode: String = str(rec.get("mode", "main"))
	var accent: Color = Color(1.0, 0.86, 0.28) if won else (Color(0.46, 0.86, 1.0) if mode == "travel" else Color(0.94, 0.44, 0.36))
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = ml.root.get_node_or_null("DataRegistry") if ml != null else null
	parent.add_child(_build_header_card(rec, accent, mode, callbacks))
	var def_node: String = str(rec.get("defeat_node", ""))
	if def_node != "" and not won:
		var banner: PanelContainer = make_box(Color(0.24, 0.11, 0.09, 0.94), Color(0.92, 0.44, 0.34, 0.85))
		banner.add_child(_lbl("失守节点：" + def_node, 13, Color(1.0, 0.82, 0.74), HORIZONTAL_ALIGNMENT_LEFT, true))
		parent.add_child(banner)
	parent.add_child(_build_kpi_section(rec, mode))
	parent.add_child(_build_deck_section(rec, mode, dr))
	if mode != "izombie":
		var relics_sec: Control = _build_relics_items_section(rec, dr)
		if relics_sec != null: parent.add_child(relics_sec)
		var b_log: Variant = rec.get("battle_log", [])
		if b_log is Array and not (b_log as Array).is_empty(): parent.add_child(_build_battle_log_section(b_log as Array))
		var g_log: Variant = rec.get("buff_log", [])
		if g_log is Array and not (g_log as Array).is_empty(): parent.add_child(_build_buff_log_section(g_log as Array))


static func _build_header_card(rec: Dictionary, accent: Color, mode: String, callbacks: Dictionary) -> Control:
	var card: PanelContainer = make_box(Color(0.15, 0.11, 0.06, 0.97), accent)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); card.add_child(vb)
	var top: HBoxContainer = HBoxContainer.new(); top.add_theme_constant_override("separation", 12); vb.add_child(top)
	var ico: TextureRect = TextureRect.new(); ico.custom_minimum_size = Vector2(68, 68) if PlatformProfile.is_mobile() else Vector2(54, 54)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = get_brain_icon(str(rec.get("brain_id", "")), mode); top.add_child(ico)
	var info: VBoxContainer = VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2); top.add_child(info)
	info.add_child(_lbl(str(rec.get("ending_title", "对局战报")), 18, accent))
	var asc: int = int(rec.get("ascension", 0))
	var arch_n: String = str(rec.get("archetype_name", ""))
	info.add_child(_lbl("%s · %s · %s%s%s" % [str(rec.get("brain_name", "")), str(rec.get("mode_label", "")), str(rec.get("difficulty_name", "")), (" · A%d" % asc) if asc > 0 else "", (" · " + arch_n) if arch_n != "" else ""], 13, Color(0.94, 0.92, 0.84)))
	var dur: float = float(rec.get("total_duration_sec", 0.0))
	info.add_child(_lbl("%s%s" % [str(rec.get("date_str", "")), (" · 耗时 %s" % RunHistoryService.format_duration(dur)) if dur > 0.0 else ""], 12, Color(0.76, 0.72, 0.62)))

	var badge: PanelContainer = make_box(Color(0.22, 0.15, 0.07, 0.98), accent); badge.custom_minimum_size = Vector2(116, 72) if PlatformProfile.is_mobile() else Vector2(96, 52)
	var bvb: VBoxContainer = VBoxContainer.new(); bvb.alignment = BoxContainer.ALIGNMENT_CENTER; bvb.add_theme_constant_override("separation", 0)
	bvb.add_child(_lbl(str(rec.get("grade", "")), 20, accent, HORIZONTAL_ALIGNMENT_CENTER))
	bvb.add_child(_lbl(str(rec.get("grade_label", "")), 10, Color(0.92, 0.88, 0.76), HORIZONTAL_ALIGNMENT_CENTER))
	badge.add_child(bvb); top.add_child(badge)

	var actions: Container = HFlowContainer.new() if PlatformProfile.is_mobile() else HBoxContainer.new()
	if PlatformProfile.is_mobile():
		actions.add_theme_constant_override("h_separation", 8); actions.add_theme_constant_override("v_separation", 6)
	else: actions.add_theme_constant_override("separation", 8)
	vb.add_child(actions)
	var seed_str: String = str(rec.get("seed_str", ""))
	if seed_str != "":
		var s_lbl: Label = _lbl("种子：%s" % seed_str, 12, Color(0.86, 0.82, 0.66))
		s_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if PlatformProfile.is_mobile(): s_lbl.custom_minimum_size.x = 268; s_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		actions.add_child(s_lbl)
		var copy_btn: Button = _small_btn("CopySeedButton", "复制种子", false)
		copy_btn.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(seed_str); copy_btn.text = "已复制!"
			var cb: Variant = callbacks.get("on_copy_seed")
			if cb is Callable and (cb as Callable).is_valid(): (cb as Callable).call(seed_str)
		)
		actions.add_child(copy_btn)
		if mode != "izombie":
			var replay_btn: Button = _small_btn("ReplaySeedButton", "用此种子开局", true)
			replay_btn.pressed.connect(func() -> void:
				var cb: Variant = callbacks.get("on_replay_seed")
				if cb is Callable and (cb as Callable).is_valid(): (cb as Callable).call(rec)
			)
			actions.add_child(replay_btn)
	if not PlatformProfile.is_mobile():
		var spacer: Control = Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; actions.add_child(spacer)
	var del_btn: Button = _small_btn("DeleteRecordButton", "删除此条", false)
	del_btn.pressed.connect(func() -> void:
		if not bool(del_btn.get_meta("armed", false)):
			del_btn.set_meta("armed", true); del_btn.text = "确认删除?"; del_btn.add_theme_color_override("font_color", Color(1.0, 0.56, 0.44)); return
		var cb: Variant = callbacks.get("on_delete")
		if cb is Callable and (cb as Callable).is_valid(): (cb as Callable).call(str(rec.get("id", "")))
	)
	actions.add_child(del_btn)
	return card


static func _build_kpi_section(rec: Dictionary, mode: String) -> Control:
	var sec: VBoxContainer = _make_section("关键战局数据", Color(1.0, 0.88, 0.34))
	var grid: GridContainer = GridContainer.new(); grid.columns = 3 if PlatformProfile.is_mobile() or mode == "izombie" else 4
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); sec.add_child(grid)
	var items: Array[Dictionary] = []
	if mode == "izombie":
		items = [
			{"t": "抵达关卡", "v": "第 %d/10 关" % int(rec.get("izombie_stage", 1)), "c": Color(0.58, 0.96, 0.62)},
			{"t": "吃掉大脑", "v": "%d 颗" % int(rec.get("izombie_brains", 0)), "c": Color(0.96, 0.62, 0.86)},
			{"t": "僵王金币", "v": "%dG" % int(rec.get("izombie_coins", 0)), "c": Color(1.0, 0.88, 0.32)},
			{"t": "剩余阳光", "v": "%d ☀" % int(rec.get("total_sun_collected", 0)), "c": Color(1.0, 0.94, 0.42)},
			{"t": "派出僵尸", "v": "%d 只" % int(rec.get("izombie_deployed", 0)), "c": Color(1.0, 0.56, 0.46)},
			{"t": "种子码", "v": str(rec.get("seed_str", "—")), "c": Color(0.68, 0.88, 1.0)},
		]
	else:
		var prog: String = ("R%d (通%d)" % [int(rec.get("travel_round", 1)), int(rec.get("travel_cleared_round", 0))]) if mode == "travel" else ("%d / %d 层" % [int(rec.get("global_floor", 1)), int(rec.get("total_floors", 36))])
		items = [
			{"t": "推进进度", "v": prog, "c": Color(0.55, 0.95, 0.65)},
			{"t": "击杀僵尸", "v": "%d 只" % int(rec.get("total_zombies_killed", 0)), "c": Color(1.0, 0.54, 0.45)},
			{"t": "总伤 / DPS", "v": "%d / %.0f" % [int(round(float(rec.get("total_damage", 0.0)))), float(rec.get("avg_dps", 0.0))], "c": Color(1.0, 0.72, 0.38)},
			{"t": "战时 / 场次", "v": "%s · %d战" % [RunHistoryService.format_duration(float(rec.get("total_duration_sec", 0.0))), int(rec.get("battles_fought", 0))], "c": Color(0.56, 0.88, 1.0)},
			{"t": "累计金币", "v": "%dG" % int(rec.get("total_gold_earned", 0)), "c": Color(1.0, 0.88, 0.30)},
			{"t": "大脑等级", "v": "Lv.%d" % int(rec.get("player_level", 1)), "c": Color(0.96, 0.62, 0.86)},
			{"t": "种植次数", "v": "%d 株" % int(rec.get("total_plants_placed", 0)), "c": Color(0.58, 0.94, 0.54)},
			{"t": "剩余生命", "v": "♥ %d" % int(rec.get("lives_left", 0)), "c": Color(1.0, 0.46, 0.48)},
		]
	for kd: Dictionary in items:
		var box: PanelContainer = make_box(Color(0.10, 0.08, 0.05, 0.94), Color(0.42, 0.32, 0.16, 0.88))
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if PlatformProfile.is_mobile(): box.custom_minimum_size.x = 196
		var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 1)
		vb.add_child(_lbl(str(kd["t"]), 10, Color(0.76, 0.74, 0.66))); vb.add_child(_lbl(str(kd["v"]), 14, kd["c"] as Color))
		box.add_child(vb); grid.add_child(box)
	return sec


static func _build_deck_section(rec: Dictionary, mode: String, dr: Node) -> Control:
	var sec: VBoxContainer = _make_section("出战僵尸阵容" if mode == "izombie" else "终局植物阵容", Color(0.58, 0.96, 0.54))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6); flow.add_theme_constant_override("v_separation", 6); sec.add_child(flow)
	var deck_v: Variant = rec.get("deck", [])
	if not (deck_v is Array) or (deck_v as Array).is_empty():
		sec.add_child(_lbl("暂无阵容记录", 12, Color(0.72, 0.68, 0.60))); return sec
	for s_v: Variant in (deck_v as Array):
		if not (s_v is Dictionary): continue
		var s: Dictionary = s_v as Dictionary
		if mode == "izombie":
			var zid: String = str(s.get("zombie_id", "basic"))
			var zd: Resource = dr.call("get_zombie", zid) as Resource if dr != null else null
			flow.add_child(_make_unit_card(VisualAssets.get_zombie_portrait(zid), str(zd.get("zombie_name")) if zd != null else zid, "僵尸", Color(0.68, 0.58, 0.88)))
		else:
			var pid: String = str(s.get("plant_id", "peashooter")); var tier: int = int(s.get("star", 1))
			var pd: Resource = dr.call("get_plant", pid) as Resource if dr != null else null
			var pname: String = ("仿·" if bool(s.get("is_imitater", false)) else "") + (str(pd.get("plant_name")) if pd != null else pid)
			flow.add_child(_make_unit_card(VisualAssets.get_plant_portrait(pid), pname, StatPipeline.get_star_text(tier), StatPipeline.get_star_color(tier)))
	return sec


static func _build_relics_items_section(rec: Dictionary, dr: Node) -> Control:
	var relics: Array = rec.get("boss_relics", []) as Array if rec.get("boss_relics") is Array else []
	var items: Array = rec.get("owned_items", []) as Array if rec.get("owned_items") is Array else []
	if relics.is_empty() and items.is_empty(): return null
	var sec: VBoxContainer = _make_section("首领圣物与饰品 (%d / %d)" % [relics.size(), items.size()], Color(0.46, 0.88, 1.0))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6); flow.add_theme_constant_override("v_separation", 6); sec.add_child(flow)
	for rv: Variant in relics:
		var r: Dictionary = TowerActConfig.get_boss_relic(str(rv))
		if not r.is_empty(): flow.add_child(_make_chip(str(r.get("name", rv)), "圣物", str(r.get("icon_path", "")), r.get("accent", Color(1.0, 0.84, 0.28)) as Color, str(r.get("desc", ""))))
	var counts: Dictionary = {}
	for iv: Variant in items:
		var iid: String = str(iv); counts[iid] = int(counts.get(iid, 0)) + 1
	for iid_v: Variant in counts:
		var iid: String = str(iid_v); var it: ItemData = dr.call("get_item", iid) as ItemData if dr != null else null
		if it == null: continue
		var qty: int = int(counts[iid]); var is_c: bool = PowerCurseItemEffects.is_curse_item(it); var is_e: bool = EndingRouteService.is_ending_item(it)
		var col: Color = Color(0.78, 0.34, 0.96) if is_c else (Color(1.0, 0.84, 0.28) if it.rarity == "legend" else (Color(0.95, 0.72, 0.25) if it.rarity == "epic" else (Color(0.45, 0.82, 1.0) if it.rarity == "rare" else Color(0.55, 0.90, 0.55))))
		flow.add_child(_make_chip(it.item_name + ("×%d" % qty if qty > 1 else ""), "诅咒" if is_c else ("印记" if is_e else "饰品"), it.icon_path if it.icon_path != "" else "res://assets/ui/icon_gift.png", col, it.description))
	return sec


static func _build_battle_log_section(b_log: Array) -> Control:
	var sec: VBoxContainer = _make_section("逐战明细 (%d 场)" % b_log.size(), Color(0.96, 0.76, 0.44))
	var box: PanelContainer = make_box(Color(0.09, 0.07, 0.04, 0.92), Color(0.44, 0.34, 0.18, 0.82)); sec.add_child(box)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 3); box.add_child(vb)
	for entry_v: Variant in b_log:
		if not (entry_v is Dictionary): continue
		var e: Dictionary = entry_v as Dictionary; var won: bool = bool(e.get("victory", false))
		var mw: int = int(e.get("mowers", 0))
		var line: String = "%s  第%d幕 F%d · %s%s  |  %.0fs  |  DPS %.0f  |  杀%d  |  ♥%d%s" % ["✓胜" if won else "✕负", int(e.get("act", 1)), int(e.get("floor", 1)), str(e.get("node_type", "战斗")), " ★BOSS" if str(e.get("boss_id", "")) != "" else "", float(e.get("dur_sec", 0.0)), float(e.get("dps", 0.0)), int(e.get("kills", 0)), int(e.get("lives", 0)), (" · 车%d" % mw) if mw > 0 else ""]
		vb.add_child(_lbl(line, 11, Color(0.72, 0.96, 0.68) if won else Color(1.0, 0.60, 0.52)))
	return sec


static func _build_buff_log_section(g_log: Array) -> Control:
	var sec: VBoxContainer = _make_section("关键增益轨迹", Color(1.0, 0.88, 0.38))
	var lines: Array[String] = []
	for i: int in range(maxi(0, g_log.size() - 8), g_log.size()):
		if g_log[i] is Dictionary:
			var g: Dictionary = g_log[i] as Dictionary
			lines.append("• [F%d] %s：%s" % [int(g.get("floor", 1)), str(g.get("title", "")), str(g.get("detail", ""))])
	var box: PanelContainer = make_box(Color(0.09, 0.07, 0.04, 0.92), Color(0.44, 0.34, 0.18, 0.82))
	box.add_child(_lbl("\n".join(lines), 11, Color(0.94, 0.92, 0.82), HORIZONTAL_ALIGNMENT_LEFT, true)); sec.add_child(box)
	return sec


static func get_brain_icon(brain_id: String, mode: String) -> Texture2D:
	if mode == "izombie" or brain_id == "izombie": return VisualAssets.get_zombie_portrait("basic")
	var ip: String = str(BrainTraitCatalog.get_trait(brain_id).get("icon_path", ""))
	return VisualAssets.get_texture(ip) if (ip != "" and ResourceLoader.exists(ip)) else VisualAssets.get_texture("res://assets/ui/icon_brain.png")


static func _make_unit_card(tex: Texture2D, title: String, sub: String, rim: Color) -> Panel:
	var mobile: bool = PlatformProfile.is_mobile()
	var slot: Panel = Panel.new(); slot.custom_minimum_size = Vector2(106, 134) if mobile else Vector2(74, 92)
	if mobile: slot.mouse_filter = Control.MOUSE_FILTER_PASS; slot.tooltip_text = title + " " + sub
	slot.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.15, 0.10, 0.95), rim))
	var ico: TextureRect = TextureRect.new(); ico.position = Vector2(22, 6) if mobile else Vector2(13, 6); ico.size = Vector2(62, 58) if mobile else Vector2(48, 46)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = tex; slot.add_child(ico)
	var nl: Label = _lbl(title, 10, Color(0.96, 0.96, 0.88), HORIZONTAL_ALIGNMENT_CENTER); nl.position = Vector2(3, 64) if mobile else Vector2(3, 54); nl.size = Vector2(100, 42) if mobile else Vector2(68, 16)
	nl.clip_text = true; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; slot.add_child(nl)
	if mobile: nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nl.max_lines_visible = 2
	var tl: Label = _lbl(sub, 10, rim.lightened(0.24) if mobile else rim, HORIZONTAL_ALIGNMENT_CENTER); tl.position = Vector2(3, 107) if mobile else Vector2(3, 70); tl.size = Vector2(100, 24) if mobile else Vector2(68, 16); slot.add_child(tl)
	if mobile: tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	return slot


static func _make_chip(title: String, tag: String, icon_path: String, rim: Color, tip: String) -> Panel:
	var mobile: bool = PlatformProfile.is_mobile()
	var p: Panel = Panel.new(); p.custom_minimum_size = Vector2(196, 78) if mobile else Vector2(118, 48); p.tooltip_text = "%s [%s]\n%s" % [title, tag, tip]
	p.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.11, 0.08, 0.94), rim))
	var ico: TextureRect = TextureRect.new(); ico.position = Vector2(8, 18) if mobile else Vector2(6, 10); ico.size = Vector2(42, 42) if mobile else Vector2(28, 28)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_texture(icon_path); p.add_child(ico)
	var tl: Label = _lbl(tag, 9, rim.lightened(0.24) if mobile else rim); tl.position = Vector2(58, 4) if mobile else Vector2(38, 5); tl.size = Vector2(132, 23) if mobile else Vector2(74, 14); p.add_child(tl)
	if mobile: p.mouse_filter = Control.MOUSE_FILTER_PASS
	var nl: Label = _lbl(title, 10, Color(0.96, 0.94, 0.86)); nl.position = Vector2(58, 28) if mobile else Vector2(38, 19); nl.size = Vector2(132, 46) if mobile else Vector2(74, 24)
	nl.clip_text = true; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; p.add_child(nl)
	if mobile: nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nl.max_lines_visible = 2
	return p


static func _make_section(heading: String, col: Color) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 5); vb.add_child(_lbl(heading, 13, col)); return vb


static func make_box(bg: Color, rim: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new(); var sb: StyleBoxFlat = VisualAssets.make_wood_panel_style(bg, rim)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 8; sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb); return pc


static func _small_btn(btn_name: String, txt: String, cta: bool) -> Button:
	var b: Button = Button.new(); b.name = btn_name; b.text = txt; b.custom_minimum_size = Vector2(118, 42) if PlatformProfile.is_mobile() else Vector2(96, 28)
	if cta: VisualAssets.apply_cta_button_style(b)
	else: VisualAssets.apply_stone_button_style(b)
	b.add_theme_font_size_override("font_size", FontStyles.sz(12, 18, 20) if PlatformProfile.is_mobile() else 12)
	return b


static func _lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l: Label = Label.new(); l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if PlatformProfile.is_mobile():
		sz = FontStyles.sz(sz, 24 if sz >= 18 else (21 if sz >= 14 else 18), 26 if sz >= 18 else 22)
		var bf := FontStyles.get_body_font()
		if bf != null: l.add_theme_font_override("font", bf)
		wrap = true
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
