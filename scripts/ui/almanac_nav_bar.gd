extends RefCounted
class_name AlmanacNavBar

## 统一 4 页签「郊区图鉴」连体折页书签栏（内置各栏实时进度、去重总百分比、红底 × 关闭）

const TABS := [
	{"id": "plant", "label": "植物", "bg": Color(0.24, 0.56, 0.22, 0.98), "bd": Color(0.62, 0.92, 0.46, 1.0)},
	{"id": "item", "label": "饰品", "bg": Color(0.74, 0.46, 0.14, 0.98), "bd": Color(1.0, 0.80, 0.36, 1.0)},
	{"id": "zombie", "label": "僵尸", "bg": Color(0.42, 0.30, 0.58, 0.98), "bd": Color(0.78, 0.64, 0.94, 1.0)},
	{"id": "weather", "label": "天气", "bg": Color(0.22, 0.46, 0.68, 0.98), "bd": Color(0.58, 0.86, 1.0, 1.0)},
]


static func get_tab_progress_counts(tree: SceneTree) -> Dictionary:
	var out := {
		"plant": {"cur": 0, "tot": 0},
		"item": {"cur": 0, "tot": 0},
		"zombie": {"cur": 0, "tot": 0},
		"weather": {"cur": 0, "tot": WeatherAlmanacOverlay.WEATHER_ORDER.size()},
	}
	var w_cur := 0
	for we: Dictionary in WeatherAlmanacOverlay.WEATHER_ORDER:
		if WeatherAlmanacOverlay.is_weather_unlocked(str(we["id"])):
			w_cur += 1
	out["weather"] = {"cur": w_cur, "tot": WeatherAlmanacOverlay.WEATHER_ORDER.size()}
	var dr := tree.root.get_node_or_null("DataRegistry") if (tree != null and tree.root != null) else null
	if dr == null:
		return out
	var pids: Array = dr.call("get_all_plant_ids")
	var p_cur := 0
	for pid_v: Variant in pids:
		if UnlockService.is_plant_unlocked(str(pid_v)):
			p_cur += 1
	out["plant"] = {"cur": p_cur, "tot": pids.size()}
	var items: Array = dr.call("get_all_items")
	var i_cur := ItemRelicAlmanacHelper.count_unlocked_relics()
	for iv: Variant in items:
		if iv is ItemData and UnlockService.is_item_unlocked((iv as ItemData).item_id):
			i_cur += 1
	out["item"] = {"cur": i_cur, "tot": items.size() + TowerActConfig.BOSS_RELICS.size()}
	var zs: Array = dr.call("get_all_zombies")
	var z_cur := 0
	for zv: Variant in zs:
		if zv is ZombieData and ZombieAlmanacOverlay.is_zombie_unlocked((zv as ZombieData).zombie_id):
			z_cur += 1
	out["zombie"] = {"cur": z_cur, "tot": zs.size()}
	return out


static func attach(win: Panel, owner: CanvasLayer, active_tab: String, icon_path: String, _title_text: String = "") -> void:
	if win == null or owner == null:
		return
	var host := owner.get_parent()
	var ly := owner.layer
	var win_w := win.size.x
	var mob := PlatformProfile.is_mobile()

	var head_path := icon_path if icon_path != "" else "res://assets/ui/ui_almanac.png"
	var head_ico := VisualAssets.make_icon(head_path, 32.0 if mob else 28.0)
	head_ico.position = Vector2(18.0, 13.0)
	win.add_child(head_ico)

	var title_lbl := Label.new()
	title_lbl.name = "AlmanacTitle"
	title_lbl.position = Vector2(54.0, 10.0)
	title_lbl.size = Vector2(138.0, 36.0)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.text = "郊区图鉴"
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 26))
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02))
	title_lbl.add_theme_constant_override("outline_size", 3)
	FontStyles.apply_title(title_lbl)
	win.add_child(title_lbl)

	var counts := get_tab_progress_counts(owner.get_tree())
	var close_sz := 44.0 if mob else 40.0
	var close_x := win_w - 16.0 - close_sz
	var guide_w := 78.0
	var guide_x := close_x - 10.0 - guide_w
	var tab_area_start := 188.0 if not mob else 198.0
	var tab_area_w := maxf(480.0, guide_x - 14.0 - tab_area_start)
	var gap := 8.0
	var active_bg := Color(0.24, 0.56, 0.22, 0.98)

	var base_widths: Array[float] = []
	var sum_w := 0.0
	for t_v: Variant in TABS:
		var tid := str((t_v as Dictionary)["id"])
		var cnt_d := counts.get(tid, {"cur": 0, "tot": 0}) as Dictionary
		var label_txt := "%s %d/%d" % [str((t_v as Dictionary)["label"]), int(cnt_d["cur"]), int(cnt_d["tot"])]
		var w := 178.0 if (tid == "item" or int(cnt_d["tot"]) >= 100) else 154.0
		if not mob:
			w = 156.0 if (tid == "item" or int(cnt_d["tot"]) >= 100) else 138.0
		base_widths.append(w)
		sum_w += w
	var scale_x := minf(1.0, (tab_area_w - gap * float(TABS.size() - 1)) / maxf(1.0, sum_w))

	var x := tab_area_start
	var tab_bar_bottom := 56.0
	for i: int in range(TABS.size()):
		var t := TABS[i] as Dictionary
		var tid := str(t["id"])
		var cnt_d := counts.get(tid, {"cur": 0, "tot": 0}) as Dictionary
		var tw := floorf(base_widths[i] * scale_x)
		var active := (tid == active_tab)
		var bg := t["bg"] as Color
		var bd := t["bd"] as Color
		if active:
			active_bg = bg.lightened(0.14)
		var th := 48.0 if active else (40.0 if mob else 36.0)
		var ty := (tab_bar_bottom - th) if active else (tab_bar_bottom - th - 3.0)
		var btn := Button.new()
		btn.name = "TabBtn_" + tid
		btn.position = Vector2(x, ty)
		btn.size = Vector2(tw, th)
		btn.text = "%s %d/%d" % [str(t["label"]), int(cnt_d["cur"]), int(cnt_d["tot"])]
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 19) if scale_x >= 0.90 else FontStyles.sz(14, 18, 18))
		AlmanacStyleHelper.apply_connected_tab_style(btn, bg, bd, active)
		btn.pressed.connect(func() -> void:
			if tid == active_tab:
				return
			Sfx.play("paper_flip", 0.04)
			if host != null:
				_open_tab(host, tid, ly)
			owner.queue_free()
		)
		win.add_child(btn)
		x += tw + gap

	var seam := ColorRect.new()
	seam.name = "TabSeamBar"
	seam.position = Vector2(18.0, tab_bar_bottom - 1.0)
	seam.size = Vector2(win_w - 36.0, 4.0)
	seam.color = active_bg
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(seam)

	var guide_btn := Button.new()
	guide_btn.position = Vector2(guide_x, 10.0)
	guide_btn.size = Vector2(guide_w, 40.0 if mob else 38.0)
	guide_btn.text = "玩法"
	guide_btn.focus_mode = Control.FOCUS_NONE
	guide_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 20))
	AlmanacStyleHelper.apply_filter_btn_style(guide_btn, false)
	guide_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if host != null:
			CoreGuideOverlay.open(host, maxi(ly + 2, 122))
	)
	win.add_child(guide_btn)
	AlmanacBookHelper.make_close_button(win, Vector2(close_x, 8.0), owner.queue_free, close_sz)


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
		tex.self_modulate = Color(0.30, 0.32, 0.36, 0.90) if state == "locked" else Color.WHITE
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
		# 右上角金色圆点，避免与植物卡左上角阳光费用徽章重叠
		pill.size = Vector2(14.0, 14.0)
		pill.position = Vector2(card_w - pill.size.x - 7.0, 7.0)
		pill.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(1.0, 0.86, 0.22, 1.0), Color(0.46, 0.26, 0.04, 1.0), 2, 7))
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
