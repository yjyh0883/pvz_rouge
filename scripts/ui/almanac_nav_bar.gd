extends RefCounted
class_name AlmanacNavBar



const TABS: = [
	{"id": "plant", "label": "植物图鉴"}, 
	{"id": "item", "label": "饰品与圣物"}, 
	{"id": "zombie", "label": "僵尸图鉴"}, 
	{"id": "weather", "label": "天气图鉴"}, 
]


static func attach(win: Panel, owner: CanvasLayer, active_tab: String, icon_path: String, title_text: String) -> void :
	if win == null or owner == null:
		return
	var host: = owner.get_parent()
	var ly: = owner.layer
	if icon_path != "":
		var head_ico: = VisualAssets.make_icon(icon_path, 28.0)
		head_ico.position = Vector2(18, 16)
		win.add_child(head_ico)
	var title_lbl: = Label.new()
	title_lbl.name = "AlmanacTitle"
	title_lbl.position = Vector2(52 if icon_path != "" else 22, 14)
	title_lbl.size = Vector2(304, 34)
	title_lbl.text = title_text
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(20, 22))
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	FontStyles.apply_title(title_lbl)
	win.add_child(title_lbl)

	var x: = 366.0
	for t in TABS:
		var tid: = str(t["id"])
		var tw: = 112.0 if tid == "item" else 104.0
		var btn: = _make_top_btn(win, Vector2(x, 12), Vector2(tw, 36), str(t["label"]), FontStyles.sz(13, 15), tid == active_tab)
		btn.pressed.connect( func() -> void :
			if tid == active_tab: return
			Sfx.play("paper_flip", 0.04)
			if host != null:
				_open_tab(host, tid, ly)
			owner.queue_free()
		)
		x += tw + 9.0

	var ach_btn: = _make_top_btn(win, Vector2(832, 12), Vector2(74, 36), "成就", FontStyles.sz(13, 15), false)
	ach_btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.04)
		if host != null: AchievementsOverlay.open(host)
	)
	var guide_btn: = _make_top_btn(win, Vector2(914, 12), Vector2(74, 36), "玩法", FontStyles.sz(13, 15), false)
	guide_btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.04)
		if host != null: CoreGuideOverlay.open(host, maxi(ly + 2, 122))
	)
	var close_btn: = _make_top_btn(win, Vector2(996, 12), Vector2(72, 36), "ESC", FontStyles.sz(13, 15), false)
	close_btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.04)
		owner.queue_free()
	)

	var foot: = Label.new()
	foot.name = "AlmanacGlobalFoot"
	foot.position = Vector2(22, 603)
	foot.size = Vector2(1044, 18)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_theme_font_size_override("font_size", FontStyles.sz(12, 14))
	foot.add_theme_color_override("font_color", Color(0.84, 0.82, 0.72))
	FontStyles.apply_body(foot)
	var dr: = owner.get_tree().root.get_node_or_null("DataRegistry") if owner.get_tree() != null else null
	if dr != null:
		var pids: Array = dr.call("get_all_plant_ids")
		var iids: Array = []
		for iv in (dr.call("get_all_items") as Array):
			if iv is ItemData: iids.append((iv as ItemData).item_id)
		var rids: Array = []
		for rv in TowerActConfig.BOSS_RELICS:
			rids.append(str((rv as Dictionary).get("id", "")))
		var sum: = UnlockService.get_global_summary(pids, iids, rids)
		var tot: = maxi(1, int(sum["total"]))
		foot.text = "解锁 %d/%d %d%%  收录 %d/%d" % [int(sum["unlocked"]), tot, int(round(float(sum["unlocked"]) * 100.0 / float(tot))), int(sum["discovered"]), tot]
	win.add_child(foot)


static func _make_top_btn(parent: Node, pos: Vector2, sz: Vector2, txt: String, fsz: int, active: bool) -> Button:
	var btn: = Button.new()
	btn.position = pos;btn.size = sz;btn.text = txt
	btn.add_theme_font_size_override("font_size", fsz)
	VisualAssets.apply_stone_button_style(btn)
	btn.modulate = Color(1.0, 0.94, 0.56) if active else Color(0.9, 0.92, 0.9)
	parent.add_child(btn)
	return btn


static func _open_tab(host: Node, tid: String, ly: int) -> void :
	match tid:
		"plant":
			var pv: = PlantAlmanacOverlay.new()
			pv.layer = ly
			host.add_child(pv)
		"item":
			ItemAlmanacOverlay.open(host, ly, "all")
		"relic":
			ItemAlmanacOverlay.open(host, ly, "relic")
		"zombie":
			ZombieAlmanacOverlay.open(host, ly)
		"weather":
			WeatherAlmanacOverlay.open(host, ly)


static func apply_state_badge(btn: Control, tex: TextureRect, state: String) -> void :
	if tex != null:
		tex.self_modulate = Color(0.1, 0.1, 0.12, 0.92) if state == "locked" else Color.WHITE
	if btn == null or state == "discovered":
		return
	var pill: = Panel.new()
	pill.name = "StateBadge"
	var mob: bool = PlatformProfile.is_touch_ui()
	pill.size = Vector2(28, 22) if mob else Vector2(24, 17)
	pill.position = Vector2(btn.custom_minimum_size.x - (pill.size.x + 4.0) if btn.custom_minimum_size.x > 40.0 else 66.0, 3.0 if mob else 4.0)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.42, 0.24, 0.08, 0.96) if state == "locked" else Color(0.14, 0.44, 0.18, 0.96)
	sb.border_color = Color(0.96, 0.72, 0.26) if state == "locked" else Color(0.55, 1.0, 0.58)
	sb.set_border_width_all(1);sb.set_corner_radius_all(3)
	pill.add_theme_stylebox_override("panel", sb)
	if state == "locked":
		var ic: = UiLockIconHelper.make_lock_icon(12.0)
		ic.position = (pill.size - ic.size) * 0.5
		pill.add_child(ic)
	else:
		var lbl: = Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = "新"
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(10, 12, 14))
		lbl.add_theme_color_override("font_color", Color(0.84, 1.0, 0.84))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
	btn.add_child(pill)


static func format_state_bbcode(kind: String, id: String, pick_label: String = "累计获取") -> String:
	var st: = UnlockService.get_entry_state(kind, id)
	var prog: = UnlockService.get_rule_progress(kind, id)
	if st == "locked":
		return "[color=#FFB24A]条件：%s[/color]\n进度：%d / %d\n\n" % [str(prog["desc"]), int(prog["cur"]), int(prog["target"])]
	if st == "unlocked":
		return "[color=#78FF90]【待收录】[/color]\n\n"
	var cnt: = UnlockService.get_pick_count(kind, id)
	var tail: = ("\n%s：%d 次" % [pick_label, cnt]) if cnt > 0 else ""
	return "[color=#FFE484]【已收录】[/color]%s\n\n" % tail
