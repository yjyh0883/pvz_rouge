extends RefCounted
class_name AlmanacNavBar

## 统一 4 页签郊区图鉴书签栏（植物/饰品与圣物/僵尸/天气）、红底 × 关闭与羊皮纸高对比状态文案

const TABS := [
	{"id": "plant", "label": "植物图鉴", "bg": Color(0.24, 0.56, 0.22, 0.98), "bd": Color(0.62, 0.92, 0.46, 1.0)},
	{"id": "item", "label": "饰品与圣物", "bg": Color(0.74, 0.46, 0.14, 0.98), "bd": Color(1.0, 0.80, 0.36, 1.0)},
	{"id": "zombie", "label": "僵尸图鉴", "bg": Color(0.42, 0.30, 0.58, 0.98), "bd": Color(0.78, 0.64, 0.94, 1.0)},
	{"id": "weather", "label": "天气图鉴", "bg": Color(0.22, 0.46, 0.68, 0.98), "bd": Color(0.58, 0.86, 1.0, 1.0)},
]


static func attach(win: Panel, owner: CanvasLayer, active_tab: String, icon_path: String, title_text: String) -> void:
	if win == null or owner == null:
		return
	var host := owner.get_parent()
	var ly := owner.layer
	var win_w := win.size.x
	var mob := PlatformProfile.is_mobile()

	if icon_path != "":
		var ico_sz := 32.0 if mob else 28.0
		var head_ico := VisualAssets.make_icon(icon_path, ico_sz)
		head_ico.position = Vector2(18.0, 13.0)
		win.add_child(head_ico)

	var title_x := 56.0 if icon_path != "" else 20.0
	var title_lbl := Label.new()
	title_lbl.name = "AlmanacTitle"
	title_lbl.position = Vector2(title_x, 10.0)
	title_lbl.size = Vector2(215.0, 36.0)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.text = title_text
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 26))
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02))
	title_lbl.add_theme_constant_override("outline_size", 3)
	FontStyles.apply_title(title_lbl)
	win.add_child(title_lbl)

	var foot := Label.new()
	foot.name = "AlmanacGlobalFoot"
	foot.position = Vector2(title_x + 214.0, 11.0)
	foot.size = Vector2(106.0, 34.0)
	foot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	foot.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	foot.add_theme_constant_override("outline_size", 1)
	FontStyles.apply_body(foot)
	var dr := owner.get_tree().root.get_node_or_null("DataRegistry") if owner.get_tree() != null else null
	if dr != null:
		var pids: Array = dr.call("get_all_plant_ids")
		var iids: Array = []
		for iv: Variant in (dr.call("get_all_items") as Array):
			if iv is ItemData:
				iids.append((iv as ItemData).item_id)
		var rids: Array = []
		for rv: Variant in TowerActConfig.BOSS_RELICS:
			rids.append(str((rv as Dictionary).get("id", "")))
		var sum := UnlockService.get_global_summary(pids, iids, rids)
		var tot := maxi(1, int(sum["total"]))
		foot.text = "总 %d%%" % int(round(float(sum["unlocked"]) * 100.0 / float(tot)))
		foot.tooltip_text = "已解锁 %d/%d · 已收录 %d/%d" % [int(sum["unlocked"]), tot, int(sum["discovered"]), tot]
	var pill_bg := Panel.new()
	pill_bg.position = foot.position
	pill_bg.size = foot.size
	pill_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_bg.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.16, 0.10, 0.04, 0.96), Color(0.84, 0.64, 0.28, 0.95), 1, 10))
	win.add_child(pill_bg)
	win.add_child(foot)

	var tab_h := 42.0 if mob else 38.0
	var x := title_x + 328.0
	for t_v: Variant in TABS:
		var t := t_v as Dictionary
		var tid := str(t["id"])
		var tw := 134.0 if tid == "item" else 120.0
		var active := (tid == active_tab)
		var btn := _make_bookmark_btn(win, Vector2(x, 7.0 if active else 11.0), Vector2(tw, tab_h + (4.0 if active else 0.0)), str(t["label"]), FontStyles.sz(16, 19, 20), t["bg"] as Color, t["bd"] as Color, active)
		btn.pressed.connect(func() -> void:
			if tid == active_tab:
				return
			Sfx.play("paper_flip", 0.04)
			if host != null:
				_open_tab(host, tid, ly)
			owner.queue_free()
		)
		x += tw + 8.0

	var close_sz := 44.0 if mob else 40.0
	var close_x := win_w - 16.0 - close_sz
	var guide_w := 76.0
	var guide_btn := _make_bookmark_btn(win, Vector2(close_x - 10.0 - guide_w, 10.0), Vector2(guide_w, tab_h), "玩法", FontStyles.sz(16, 19, 20), Color(0.38, 0.40, 0.48, 0.98), Color(0.74, 0.78, 0.88, 1.0), false)
	guide_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if host != null:
			CoreGuideOverlay.open(host, maxi(ly + 2, 122))
	)
	AlmanacBookHelper.make_close_button(win, Vector2(close_x, 8.0), owner.queue_free, close_sz)


static func _make_bookmark_btn(parent: Node, pos: Vector2, sz: Vector2, txt: String, fsz: int, bg: Color, bd: Color, active: bool) -> Button:
	var btn := Button.new()
	btn.position = pos
	btn.size = sz
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", fsz)
	var base_bg := bg.lightened(0.14) if active else bg.darkened(0.28)
	var base_bd := Color(1.0, 0.92, 0.44, 1.0) if active else bd.darkened(0.22)
	var n := AlmanacBookHelper.make_tile_style(base_bg, base_bd, 3 if active else 2, 8)
	var h := AlmanacBookHelper.make_tile_style(bg.lightened(0.22), Color(1.0, 0.95, 0.62, 1.0), 3, 8)
	var p := AlmanacBookHelper.make_tile_style(bg.darkened(0.15), base_bd, 2, 8)
	for sb: StyleBoxFlat in [n, h, p]:
		sb.border_width_bottom = 1 if active else 3
		sb.content_margin_left = 6; sb.content_margin_right = 6
		sb.content_margin_top = 4; sb.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.84) if active else Color(0.92, 0.90, 0.84))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2)
	FontStyles.apply_title(btn)
	parent.add_child(btn)
	return btn


static func _open_tab(host: Node, tid: String, ly: int) -> void:
	match tid:
		"plant":
			var pv := PlantAlmanacOverlay.new()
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


static func apply_state_badge(btn: Control, tex: TextureRect, state: String) -> void:
	if tex != null:
		tex.self_modulate = Color(0.32, 0.34, 0.38, 0.88) if state == "locked" else Color.WHITE
	if btn == null or state == "discovered":
		return
	var mob := PlatformProfile.is_touch_ui()
	var card_w := btn.custom_minimum_size.x if btn.custom_minimum_size.x > 40.0 else 100.0
	var pill := Panel.new()
	pill.name = "StateBadge"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if state == "locked":
		pill.size = Vector2(28.0, 24.0) if mob else Vector2(22.0, 18.0)
		pill.position = Vector2(card_w - pill.size.x - 5.0, 5.0)
		pill.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.38, 0.24, 0.10, 0.94), Color(0.94, 0.72, 0.28, 1.0), 1, 5))
		var ic := UiLockIconHelper.make_lock_icon(20.0 if mob else 13.0)
		ic.position = (pill.size - ic.size) * 0.5
		pill.add_child(ic)
	else:
		pill.size = Vector2(14.0, 14.0)
		pill.position = Vector2(8.0, 8.0)
		var dot_sb := AlmanacBookHelper.make_tile_style(Color(1.0, 0.86, 0.22, 1.0), Color(0.46, 0.26, 0.04, 1.0), 2, 7)
		pill.add_theme_stylebox_override("panel", dot_sb)
	btn.add_child(pill)


static func format_state_bbcode(kind: String, id: String, pick_label: String = "累计获取") -> String:
	var st := UnlockService.get_entry_state(kind, id)
	var prog := UnlockService.get_rule_progress(kind, id)
	if st == "locked":
		return "[color=#8A140C]条件：%s[/color]\n进度：%d / %d\n\n" % [str(prog["desc"]), int(prog["cur"]), int(prog["target"])]
	if st == "unlocked":
		return "[color=#0F5216]【待收录】[/color]\n\n"
	var cnt := UnlockService.get_pick_count(kind, id)
	var tail := ("\n%s：%d 次" % [pick_label, cnt]) if cnt > 0 else ""
	return "[color=#6E3200]【已收录】[/color]%s\n\n" % tail
