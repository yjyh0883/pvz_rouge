extends RefCounted
class_name BossHpBarStyle

## 首领血条样式构建、波次进度条整体替换与首领旗帜徽记辅助器（零 Autoload 静态引用）

const BAR_GROUP := "boss_hp_bars"
const CREST_NAME := "BossWaveCrest"


static func make_plaque_style(phase_col: Color, theme_id: String = "classic_iron") -> StyleBoxFlat:
	var th := BossHpBarThemes.get_theme(theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = th["plaque_bg"] as Color
	sb.border_color = (th["plaque_border"] as Color).lerp(phase_col, 0.24)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.68)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0.0, 4.0)
	return sb


static func make_medallion_style(accent: Color, theme_id: String = "classic_iron") -> StyleBoxFlat:
	var th := BossHpBarThemes.get_theme(theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = th["medallion_bg"] as Color
	sb.border_color = (th["medallion_border"] as Color).lerp(accent, 0.22)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(int(th.get("medallion_radius", 40)))
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_trough_style(theme_id: String = "classic_iron") -> StyleBoxFlat:
	var th := BossHpBarThemes.get_theme(theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = th["trough_bg"] as Color
	sb.border_color = th["trough_border"] as Color
	sb.set_border_width_all(2)
	sb.border_width_top = 3
	sb.set_corner_radius_all(7)
	return sb


static func make_hp_fill_style(phase: int, theme_id: String = "classic_iron") -> StyleBoxFlat:
	var col := get_phase_fill_color(phase, theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = col.darkened(0.42)
	sb.border_width_bottom = 3
	sb.border_width_right = 1
	sb.set_corner_radius_all(4)
	return sb


static func get_phase_fill_color(phase: int, theme_id: String = "classic_iron") -> Color:
	return BossHpBarThemes.get_phase_fill_color(theme_id, phase)


static func get_phase_badge_color(phase: int, theme_id: String = "classic_iron") -> Color:
	return BossHpBarThemes.get_phase_badge_color(theme_id, phase)


static func add_rivets_and_trim(decor_host: Control, panel_w: float, panel_h: float, theme_id: String = "classic_iron", track_left: float = 78.0) -> void:
	BossHpBarThemes.build_theme_decorations(decor_host, theme_id, panel_w, panel_h, track_left)


static func add_phase_dividers(host: Control, bar_w: float, track_h: float, p2_r: float, p3_r: float, theme_id: String = "classic_iron") -> void:
	BossHpBarThemes.clear_children(host)
	if host == null or not is_instance_valid(host):
		return
	var th := BossHpBarThemes.get_theme(theme_id)
	var div_col := th.get("divider_color", Color(1.0, 0.86, 0.44, 0.88)) as Color
	for r_val: float in [p3_r, p2_r]:
		var nx := 2.0 + bar_w * clampf(r_val, 0.06, 0.94) - 1.0
		var seam := ColorRect.new()
		seam.position = Vector2(nx, 1.0)
		seam.size = Vector2(2.0, track_h - 2.0)
		seam.color = Color(div_col.r, div_col.g, div_col.b, 0.72)
		seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(seam)
		var cap := Polygon2D.new()
		cap.polygon = PackedVector2Array([
			Vector2(nx + 1.0, 0.0),
			Vector2(nx + 5.0, 4.0),
			Vector2(nx + 1.0, 8.0),
			Vector2(nx - 3.0, 4.0),
		])
		cap.color = div_col
		host.add_child(cap)


static func find_hud(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var gm := tree.get_first_node_in_group("game_manager")
	if gm != null and is_instance_valid(gm):
		var h := gm.get("hud") as Node
		if h != null and is_instance_valid(h):
			return h
	var by_grp := tree.get_first_node_in_group("hud")
	return by_grp if (by_grp != null and is_instance_valid(by_grp)) else null


static func _find_wave_meter(tree: SceneTree) -> CanvasItem:
	var hud := find_hud(tree)
	if hud == null:
		return null
	var wm := hud.get("wave_meter") as Node
	if wm == null or not is_instance_valid(wm):
		wm = hud.find_child("PvzWaveMeter", true, false)
	return wm as CanvasItem if (wm != null and is_instance_valid(wm)) else null


static func has_active_boss_bar(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for bv: Variant in tree.get_nodes_in_group(BAR_GROUP):
		var bar := bv as Node
		if bar == null or not is_instance_valid(bar) or bar.is_queued_for_deletion():
			continue
		var zb := bar.get("boss") as Node
		var panel := bar.get("_panel") as CanvasItem
		if zb != null and is_instance_valid(zb) and bool(zb.get("is_active")) and panel != null and panel.visible:
			return true
	return false


static func sync_wave_meter_visibility(tree: SceneTree) -> void:
	var wm := _find_wave_meter(tree)
	if wm == null:
		return
	var show_meter := not has_active_boss_bar(tree)
	wm.visible = show_meter
	if show_meter:
		var wlbl := wm.get("_wave_label") as CanvasItem
		if wlbl != null and is_instance_valid(wlbl):
			wlbl.visible = false


static func set_wave_label_visible(tree: SceneTree, _vis: bool) -> void:
	sync_wave_meter_visibility(tree)


static func refresh_all_bars(tree: SceneTree) -> void:
	if tree == null:
		return
	for bv: Variant in tree.get_nodes_in_group(BAR_GROUP):
		var bar := bv as Node
		if bar != null and is_instance_valid(bar) and not bar.is_queued_for_deletion() and bar.has_method("refresh_layout"):
			bar.call("refresh_layout")


static func _is_boss_encounter(director: Node, spawner: Node) -> Dictionary:
	if director != null and is_instance_valid(director):
		var wm_v: Variant = director.get("_wave_mod")
		if wm_v is Dictionary:
			var wm := wm_v as Dictionary
			if str(wm.get("id", "")) == "boss" or str(wm.get("boss_id", "")) != "" or str(wm.get("early_boss_id", "")) != "":
				return {"is_boss": true, "wave_mod": wm}
	if spawner != null and is_instance_valid(spawner):
		var sq_v: Variant = spawner.get("spawn_queue")
		if sq_v is Array:
			for ev: Variant in (sq_v as Array):
				if ev is Dictionary and bool((ev as Dictionary).get("boss", false)):
					return {"is_boss": true, "wave_mod": {"boss_id": str((ev as Dictionary).get("id", ""))}}
	return {"is_boss": false, "wave_mod": {}}


static func decorate_boss_meter_flag(bar_holder: Control, flags: Array, director: Node, spawner: Node) -> void:
	if bar_holder == null or not is_instance_valid(bar_holder):
		return
	var old := bar_holder.get_node_or_null(CREST_NAME)
	if old != null and is_instance_valid(old):
		bar_holder.remove_child(old)
		old.queue_free()
	if flags.is_empty():
		return
	var info := _is_boss_encounter(director, spawner)
	if not bool(info.get("is_boss", false)):
		return
	var last_flag := flags[flags.size() - 1] as Dictionary
	var flag_ctrl := last_flag.get("flag") as Control
	var cx := (flag_ctrl.position.x + 12.0) if (flag_ctrl != null and is_instance_valid(flag_ctrl)) else 12.0
	var cy := (flag_ctrl.position.y - 4.0) if (flag_ctrl != null and is_instance_valid(flag_ctrl)) else -10.0
	var theme_id := BossHpBarThemes.resolve_theme_id_from_wave_mod(info.get("wave_mod", {}) as Dictionary)
	var accent := BossHpBarThemes.get_phase_fill_color(theme_id, 1)
	var crest := Control.new()
	crest.name = CREST_NAME
	crest.position = Vector2(cx - 8.0, cy - 8.0)
	crest.size = Vector2(16.0, 16.0)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var outer := Polygon2D.new()
	outer.polygon = PackedVector2Array([Vector2(8.0, 0.0), Vector2(16.0, 8.0), Vector2(8.0, 16.0), Vector2(0.0, 8.0)])
	outer.color = Color(0.98, 0.84, 0.34, 0.98)
	crest.add_child(outer)
	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([Vector2(8.0, 2.0), Vector2(14.0, 8.0), Vector2(8.0, 14.0), Vector2(2.0, 8.0)])
	core.color = accent
	crest.add_child(core)
	var eye_l := ColorRect.new()
	eye_l.position = Vector2(5.0, 6.5); eye_l.size = Vector2(2.2, 2.2)
	eye_l.color = Color(1.0, 0.96, 0.84, 0.98); eye_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.add_child(eye_l)
	var eye_r := ColorRect.new()
	eye_r.position = Vector2(8.8, 6.5); eye_r.size = Vector2(2.2, 2.2)
	eye_r.color = Color(1.0, 0.96, 0.84, 0.98); eye_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.add_child(eye_r)
	bar_holder.add_child(crest)


static func compute_bar_layout(mob: bool, vp: Viewport, tree: SceneTree) -> Dictionary:
	var panel_w := 604.0; var panel_h := 80.0 if mob else 68.0
	var top_h := 28.0 if mob else 24.0; var pill_w := 112.0 if mob else 88.0
	var track_y := 44.0 if mob else 36.0; var track_h := 28.0 if mob else 24.0
	var med_sz := 68.0 if mob else 66.0; var track_left := 72.0 if mob else 78.0
	var a_l := 0.5; var a_r := 0.5; var a_t := 1.0; var a_b := 1.0
	var o_l := -panel_w * 0.5; var o_r := panel_w * 0.5
	var o_t := -(panel_h + 10.0); var o_b := -10.0
	var bar_w := panel_w - track_left - 22.0
	if mob:
		var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
		var vw := maxf(1280.0, vsz.x); var sm := PlatformProfile.get_safe_margins_viewport(vp)
		var sl := float(sm["left"]); var st := float(sm["top"]); var sr := float(sm["right"])
		var hud := find_hud(tree) if tree != null else null
		if hud != null:
			var dock := hud.get_node_or_null("MobileSeedDock") as Control
			var gold := hud.get("_gold_panel") as Control
			var le := (dock.position.x + dock.size.x + 10.0) if (dock != null and dock.visible) else (sl + 126.0)
			var re := (gold.position.x - 10.0) if (gold != null and gold.visible and gold.position.x > le + 300.0) else (vw - sr - 462.0)
			var aw := maxf(420.0, re - le)
			panel_w = clampf(aw - 8.0, 420.0, 560.0)
			var xl := le + (aw - panel_w) * 0.5
			a_l = 0.0; a_r = 0.0; a_t = 0.0; a_b = 0.0
			o_l = xl; o_r = xl + panel_w; o_t = st + 6.0; o_b = st + 6.0 + panel_h
		else:
			panel_w = 540.0; a_l = 0.5; a_r = 0.5; a_t = 0.0; a_b = 0.0
			o_l = -panel_w * 0.5; o_r = panel_w * 0.5; o_t = st + 6.0; o_b = st + 6.0 + panel_h
		bar_w = maxf(240.0, panel_w - track_left - 20.0)
	elif tree != null:
		var vsz_d := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
		var vw_d := maxf(1280.0, vsz_d.x)
		var sm_d := PlatformProfile.get_safe_margins_viewport(vp)
		var sr_d := float(sm_d["right"])
		var hud_d := find_hud(tree)
		var dock_bg := hud_d.get_node_or_null("DesktopToolDockBg") as Control if hud_d != null else null
		if dock_bg != null and dock_bg.visible:
			var min_left := dock_bg.position.x + dock_bg.size.x + 18.0
			if vw_d * 0.5 + o_l < min_left:
				var max_r := vw_d - sr_d - 12.0
				panel_w = minf(panel_w, maxf(460.0, max_r - min_left))
				o_l = min_left - vw_d * 0.5
				o_r = o_l + panel_w
				bar_w = maxf(240.0, panel_w - track_left - 22.0)
	return {
		"panel_w": panel_w, "panel_h": panel_h, "top_h": top_h, "pill_w": pill_w,
		"track_y": track_y, "track_h": track_h, "med_sz": med_sz, "track_left": track_left,
		"bar_w": bar_w, "a_l": a_l, "a_r": a_r, "a_t": a_t, "a_b": a_b,
		"o_l": o_l, "o_r": o_r, "o_t": o_t, "o_b": o_b,
	}

