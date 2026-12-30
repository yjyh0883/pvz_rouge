extends RefCounted
class_name BossHpBarStyle

## 首领单轨铁木凹槽样式、波次进度条整体替换与首领旗帜徽记辅助器（零 Autoload 静态引用）

const BAR_GROUP := "boss_hp_bars"
const CREST_NAME := "BossWaveCrest"


static func apply_mobile_name_backdrop(n_lbl: Label, mob: bool) -> void:
	if n_lbl == null:
		return
	if not mob:
		n_lbl.remove_theme_stylebox_override("normal")
		if n_lbl.has_meta("_mob_name_bg"): n_lbl.remove_meta("_mob_name_bg")
		return
	if n_lbl.has_meta("_mob_name_bg"):
		return
	var grad := Gradient.new()
	grad.set_color(0, Color(0.08, 0.05, 0.03, 0.72))
	grad.set_color(1, Color(0.08, 0.05, 0.03, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad; gt.width = 96; gt.height = 8
	gt.fill_from = Vector2(0.0, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	var sb := StyleBoxTexture.new()
	sb.texture = gt
	sb.content_margin_left = 6.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	n_lbl.add_theme_stylebox_override("normal", sb)
	n_lbl.set_meta("_mob_name_bg", true)


static func make_plaque_style(_phase_col: Color, _theme_id: String = "classic_iron", _single_row: bool = false) -> StyleBoxFlat:
	# 去背板单轨制：外层容器完全透明，无厚矩形背板
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.set_border_width_all(0)
	sb.shadow_size = 0
	return sb


static func make_medallion_style(accent: Color, theme_id: String = "classic_iron", _single_row: bool = false, radius: int = 19) -> StyleBoxFlat:
	var th := BossHpBarThemes.get_theme(theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = th["medallion_bg"] as Color
	sb.border_color = (th["medallion_border"] as Color).lerp(accent, 0.18)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


static func make_trough_style(theme_id: String = "classic_iron") -> StyleBoxFlat:
	var th := BossHpBarThemes.get_theme(theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = th["trough_bg"] as Color
	sb.border_color = th["trough_border"] as Color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func make_hp_fill_style(phase: int, theme_id: String = "classic_iron") -> StyleBoxFlat:
	var col := get_phase_fill_color(phase, theme_id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = col.darkened(0.36)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	return sb


static func get_phase_fill_color(phase: int, theme_id: String = "classic_iron") -> Color:
	return BossHpBarThemes.get_phase_fill_color(theme_id, phase)


static func get_phase_badge_color(phase: int, theme_id: String = "classic_iron") -> Color:
	return BossHpBarThemes.get_phase_badge_color(theme_id, phase)


static func add_rivets_and_trim(decor_host: Control, panel_w: float, panel_h: float, theme_id: String = "classic_iron", track_left: float = 36.0) -> void:
	BossHpBarThemes.build_theme_decorations(decor_host, theme_id, panel_w, panel_h, track_left)


static func add_phase_dividers(host: Control, bar_w: float, track_h: float, p2_r: float, p3_r: float, theme_id: String = "classic_iron") -> void:
	BossHpBarMarkers.build_milestone_dividers(host, bar_w, track_h, null, null, theme_id, false)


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
	return not BossHpBarLayout.get_active_bars(tree).is_empty()


static func sync_all_bars(tree: SceneTree) -> void:
	sync_wave_meter_visibility(tree)
	refresh_all_bars(tree)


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
	outer.color = Color(0.92, 0.78, 0.38, 0.96)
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
	return BossHpBarLayout.compute_bar_layout(null, mob, vp, tree)


static func build_bar_widgets(bar: CanvasLayer) -> void:
	var panel := Panel.new(); panel.name = "BossBarPanel"; panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.add_child(panel)
	var decor := Control.new(); decor.name = "ThemeDecor"; decor.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(decor)
	var sh := ColorRect.new(); sh.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(sh)
	var track := Panel.new(); track.name = "HpTrack"; track.clip_contents = true; track.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(track)
	var trail := ColorRect.new(); trail.mouse_filter = Control.MOUSE_FILTER_IGNORE; track.add_child(trail)
	var fill := Panel.new(); fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; track.add_child(fill)
	var gloss := ColorRect.new(); gloss.color = Color(1.0, 0.96, 0.88, 0.34); gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE; track.add_child(gloss)
	var flash := ColorRect.new(); flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.92, 0.65, 0.0); flash.mouse_filter = Control.MOUSE_FILTER_IGNORE; track.add_child(flash)
	var divs := Control.new(); divs.name = "PhaseDividers"; divs.mouse_filter = Control.MOUSE_FILTER_IGNORE; track.add_child(divs)
	var hp_lbl := Label.new(); hp_lbl.name = "BossHpReadout"; hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_lbl.offset_right = -5.0; hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	hp_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.98))
	hp_lbl.add_theme_constant_override("outline_size", 3); track.add_child(hp_lbl)
	var n_lbl := Label.new(); n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; n_lbl.clip_text = true
	n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.98))
	n_lbl.add_theme_constant_override("outline_size", 3); panel.add_child(n_lbl)
	var t_lbl := Label.new(); t_lbl.name = "BossTimerLabel"; t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t_lbl.clip_text = true; t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; t_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.98))
	t_lbl.add_theme_constant_override("outline_size", 3); panel.add_child(t_lbl)
	var pbg := Panel.new(); pbg.name = "BossMedallion"; pbg.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(pbg)
	var port := TextureRect.new(); port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE; pbg.add_child(port)
	var pill := Panel.new(); pill.name = "PhaseCornerBadge"; pill.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(pill)
	var ph_lbl := Label.new(); ph_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	ph_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ph_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ph_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; ph_lbl.add_theme_constant_override("outline_size", 2)
	ph_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.98)); pill.add_child(ph_lbl)
	var pips := Control.new(); pips.name = "BossEnergyPips"; pips.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_child(pips)
	bar.set("_panel", panel); bar.set("_decor_host", decor); bar.set("_portrait_bg", pbg); bar.set("_portrait", port)
	bar.set("_name_lbl", n_lbl); bar.set("_phase_pill", pill); bar.set("_phase_lbl", ph_lbl); bar.set("_timer_lbl", t_lbl)
	bar.set("_shield_fill", sh); bar.set("_track", track); bar.set("_trail_fill", trail); bar.set("_hp_fill", fill)
	bar.set("_hp_gloss", gloss); bar.set("_flash_rect", flash); bar.set("_divider_host", divs); bar.set("_hp_lbl", hp_lbl)
	bar.set("_pip_host", pips)
