extends RefCounted
class_name BossHpBarFx

## 首领细血槽交互判定、精简文案、护盾读数、暂驻简介卡与入场/击杀/逃生退场辅助器（零 Autoload 静态引用）


static func is_gameplay_interactive(tree: SceneTree) -> bool:
	if tree == null or tree.paused:
		return false
	var gm: Node = tree.get_first_node_in_group("game_manager")
	if gm == null or not is_instance_valid(gm):
		return false
	if int(gm.get("game_state")) != 1:
		return false
	var hud: Node = gm.get("hud") as Node
	if hud != null and is_instance_valid(hud):
		var pm: CanvasItem = hud.get("pause_menu") as CanvasItem
		var sm: CanvasItem = hud.get("settings_menu") as CanvasItem
		if (pm != null and pm.visible) or (sm != null and sm.visible):
			return false
	return true


static func is_holding_tool_on_row5(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var gm: Node = tree.get_first_node_in_group("game_manager")
	if gm == null or not is_instance_valid(gm):
		return false
	var row5: int = GridManager.ROWS - 1
	var pp: Node = gm.get("placement_preview") as Node
	if pp != null and is_instance_valid(pp):
		var in_grid: bool = bool(pp.get("_hover_in_grid"))
		var gpos_v: Variant = pp.get("_hover_grid")
		if in_grid and gpos_v is Vector2i and (gpos_v as Vector2i).y == row5:
			var holding: bool = pp.get("_active_plant") != null \
				or bool(pp.get("_is_shovel")) \
				or bool(pp.get("_is_glove")) \
				or bool(pp.get("_is_focus"))
			if holding:
				return true
	var zen: Node = gm.get("zen_tool_controller") as Node
	if zen != null and is_instance_valid(zen) and str(zen.get("active_tool")) != "":
		var grid: Node = gm.get("grid_manager") as Node
		if grid != null and is_instance_valid(grid) and grid is Node2D:
			var mpos: Vector2 = (grid as Node2D).get_global_mouse_position()
			var gp: Vector2i = grid.call("world_to_grid", mpos) as Vector2i
			if gp.y == row5:
				return true
	return false


static func compute_target_alpha(tree: SceneTree, _mob: bool, warn_mode: bool, highlight_active: bool, bar_rect: Rect2 = Rect2()) -> float:
	if warn_mode or highlight_active:
		return 1.0
	if BossHpBarMarkers.has_row1_overlap(tree, bar_rect):
		return 0.45
	return 0.96


static func compute_decor_alpha(tree: SceneTree) -> float:
	if tree == null:
		return 1.0
	var cam: Node = tree.get_first_node_in_group("battle_camera")
	if cam is Camera2D and (cam as Camera2D).zoom.x > 1.02:
		return 0.55
	return 1.0


static func format_title(boss: ZombieBase, cfg: BossSkillConfig, compact_level: int) -> String:
	var base: String = cfg.boss_title if (cfg != null and cfg.boss_title != "") else (boss.zombie_data.zombie_name if (boss != null and boss.zombie_data != null) else "阶段首领")
	if boss == null or not is_instance_valid(boss):
		return base
	if ZombieBoneLord.is_lord(boss) and str(boss.trait_state.get("lord_pose", "")) == "stance_break":
		return base + ("!" if compact_level >= 2 else " 破势!")
	if ZombieRedEyeTyrant.is_tyrant(boss) and str(boss.trait_state.get("tyrant_pose", "")) == "stance_break":
		return base + ("!" if compact_level >= 2 else " 破势!")
	return base


static func format_hp_text(cur: float, max_hp: float, compact_level: int, show_exact: bool = false, vertical: bool = false) -> String:
	return BossHpBarMarkers.format_compact_hp(cur, max_hp, show_exact, vertical or compact_level >= 2)


static func format_timer_badge(_boss: ZombieBase, _compact_level: int = 0, _vertical: bool = false) -> Dictionary:
	return {"text": "", "warn": false}


static func get_warning_state(boss: ZombieBase) -> Dictionary:
	if boss == null or not is_instance_valid(boss) or not BossEscapeService.is_timed_boss(boss) or not boss.trait_state.has("_boss_timer_start_sec"):
		return {"warn": false, "urgency": 0.0, "strong_push": BossPatrolHelper.is_strong_push(boss), "pre_push_u": 0.0, "unstoppable": BossControlService.is_unstoppable(boss)}
	var sp: bool = BossPatrolHelper.is_strong_push(boss); var unstop: bool = BossControlService.is_unstoppable(boss)
	if not BossEscapeService.has_hard_timeout(boss):
		return {"warn": false, "urgency": 0.0, "strong_push": sp, "pre_push_u": BossControlFx.get_pre_push_urgency(boss), "unstoppable": unstop}
	var rem: float = BossEscapeService.get_remaining_timeout_sec(boss); var warn: bool = rem <= BossEscapeService.WARN_WINDOW_SEC
	return {"warn": warn, "urgency": clampf(1.0 - rem / BossEscapeService.WARN_WINDOW_SEC, 0.0, 1.0) if warn else 0.0, "strong_push": sp, "pre_push_u": 0.0, "unstoppable": unstop}


static func apply_warn_pulse(bar: CanvasLayer, pulse_t: float, urgency: float, strong_push: bool, theme_id: String, accent: Color) -> void:
	if bar == null: return
	var track := bar.get("_track") as Panel; var pbg := bar.get("_portrait_bg") as Panel; var fl := bar.get("_flash_rect") as ColorRect
	var th := BossHpBarThemes.get_theme(theme_id); var hi_t := float(bar.get("_highlight_t"))
	var t_sb := BossHpBarStyle.make_trough_style(theme_id)
	var m_sb := BossHpBarStyle.make_medallion_style(accent, theme_id, true, int(pbg.size.x * 0.5) if pbg != null else 19)
	if urgency > 0.0:
		var w: float = 0.75 if DisplayServer.get_name() == "headless" else (0.5 + 0.5 * sin(pulse_t * (5.0 + urgency * 10.0)))
		t_sb.border_color = (th["trough_border"] as Color).lerp(Color(1.0, 0.24, 0.18, 1.0), 0.55 + 0.45 * w)
		m_sb.border_color = accent.lerp(Color(1.0, 0.26, 0.20, 1.0), 0.5 + 0.5 * w)
		if fl != null and hi_t <= 0.0: fl.color = Color(1.0, 0.20, 0.16, 0.08 + (0.14 + urgency * 0.16) * w)
	elif strong_push:
		t_sb.border_color = Color(0.76, 0.28, 0.22, 0.98)
		if fl != null and hi_t <= 0.0: fl.color = Color(1.0, 0.92, 0.65, 0.0)
	else:
		var zb := bar.get("boss") as ZombieBase
		BossControlFx.apply_bar_extra_pulse(t_sb, m_sb, fl, hi_t, pulse_t, BossControlFx.get_pre_push_urgency(zb), BossControlService.is_unstoppable(zb), theme_id, accent)
	if track != null: track.add_theme_stylebox_override("panel", t_sb)
	if pbg != null: pbg.add_theme_stylebox_override("panel", m_sb)
static func get_shield_visual(boss: ZombieBase, th: Dictionary) -> Dictionary:
	var def_col: Color = th.get("shield_color", Color(0.72, 0.86, 0.96, 0.95)) as Color
	if boss == null or not is_instance_valid(boss): return {"ratio": 0.0, "color": def_col, "phase_shield": false}
	if BossPhaseShieldHelper.is_shield_active(boss):
		var ps: Dictionary = boss.trait_state.get("phase_shield", {}) as Dictionary
		var shp: float = maxf(0.0, float(ps.get("hp", 0.0)))
		var smax: float = maxf(1.0, float(ps.get("max_hp", shp)))
		return {"ratio": clampf(shp / smax, 0.0, 1.0), "color": Color(0.62, 0.86, 0.96, 0.96), "phase_shield": true}
	var bone: BoneMarshalBattle = BoneMarshalBattle.get_for(boss)
	if bone != null and bone.shield > 0.0:
		return {"ratio": clampf(bone.shield / BoneMarshalBattle.SHIELD_CAP, 0.0, 1.0), "color": def_col, "phase_shield": false}
	var armor: float = maxf(0.0, boss.current_armor_health)
	if armor > 0.0:
		var base: float = maxf(1.0, maxf(armor, boss.zombie_data.armor_health * boss.custom_hp_mult if boss.zombie_data != null else 1.0))
		return {"ratio": clampf(armor / base, 0.0, 1.0), "color": def_col, "phase_shield": false}
	return {"ratio": 0.0, "color": def_col, "phase_shield": false}


static func show_boss_intro_card(tree: SceneTree, boss: ZombieBase, cfg: BossSkillConfig, accent: Color) -> void:
	var hud: Node = BossHpBarStyle.find_hud(tree)
	if hud == null:
		return
	var toast: Node = hud.get("left_hint_toast") as Node
	if toast == null or not is_instance_valid(toast) or not toast.has_method("show_transient_hint"):
		return
	var zid: String = boss.zombie_data.zombie_id if (boss != null and is_instance_valid(boss) and boss.zombie_data != null) else ""
	var title_txt: String = format_title(boss, cfg, 0)
	var body_txt: String = ""
	var ms_v: Variant = cfg.get("mechanic_summary") if cfg != null else null
	if ms_v != null and str(ms_v) != "":
		body_txt = str(ms_v)
	elif zid != "":
		var info_v: Variant = LeftHintToast.ZOMBIE_TIPS.get(zid, {})
		body_txt = str((info_v as Dictionary).get("body", "")) if info_v is Dictionary else ""
	if body_txt == "" and zid != "":
		body_txt = ZombieDlcCatalog.get_trait_label(zid)
	var tex: Texture2D = ZombiePortraitCropHelper.get_headshot_texture(zid) if (zid != "" and DisplayServer.get_name() != "headless") else null
	toast.call("show_transient_hint", title_txt, body_txt, accent, tex)


static func play_entrance(bar: Node, panel: Panel, flash_rect: ColorRect, vertical: bool, base_o_t: float, base_o_b: float, target_alpha: float) -> Tween:
	if panel == null or not is_instance_valid(panel):
		return null
	panel.offset_top = base_o_t
	panel.offset_bottom = base_o_b
	panel.modulate = Color(1.0, 1.0, 1.0, target_alpha)
	if bar == null or not bar.is_inside_tree() or DisplayServer.get_name() == "headless":
		return null
	panel.modulate.a = 0.0
	var tw: Tween = bar.create_tween().set_parallel(true)
	if vertical:
		var base_l: float = panel.offset_left; var base_r: float = panel.offset_right
		panel.offset_left = base_l + 24.0; panel.offset_right = base_r + 24.0
		tw.tween_property(panel, "offset_left", base_l, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "offset_right", base_r, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		panel.offset_top = base_o_t - 16.0; panel.offset_bottom = base_o_b - 16.0
		tw.tween_property(panel, "offset_top", base_o_t, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "offset_bottom", base_o_b, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", target_alpha, 0.25)
	if flash_rect != null and is_instance_valid(flash_rect):
		flash_rect.color = Color(1.0, 0.96, 0.80, 0.36)
		tw.tween_property(flash_rect, "color:a", 0.0, 0.32)
	return tw


static func play_exit(bar: Node, panel: Panel, flash_rect: ColorRect, escaped: bool, is_fatal: bool) -> Tween:
	if panel == null or not is_instance_valid(panel):
		return null
	var headless: bool = (bar == null or not bar.is_inside_tree() or DisplayServer.get_name() == "headless")
	if escaped:
		panel.modulate = Color(1.0, 0.46, 0.42, 1.0) if is_fatal else Color(0.62, 0.64, 0.68, 0.96)
		if headless:
			panel.offset_top += 34.0; panel.offset_bottom += 34.0; return null
		_reparent_for_exit(bar)
		var tw_e: Tween = bar.create_tween().set_parallel(true)
		tw_e.tween_property(panel, "offset_top", panel.offset_top + 34.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_e.tween_property(panel, "offset_bottom", panel.offset_bottom + 34.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_e.tween_property(panel, "modulate:a", 0.0, 0.38)
		tw_e.chain().tween_callback(bar.queue_free)
		return tw_e
	if flash_rect != null and is_instance_valid(flash_rect):
		flash_rect.color = Color(1.0, 0.90, 0.42, 0.82)
	if headless:
		panel.visible = false; return null
	_reparent_for_exit(bar)
	var tw_k: Tween = bar.create_tween().set_parallel(true)
	if flash_rect != null and is_instance_valid(flash_rect):
		tw_k.tween_property(flash_rect, "color:a", 0.0, 0.32)
	tw_k.tween_property(panel, "modulate:a", 0.0, 0.38)
	tw_k.chain().tween_callback(bar.queue_free)
	return tw_k


static func _reparent_for_exit(bar: Node) -> void:
	if bar == null or not bar.is_inside_tree():
		return
	var tree: SceneTree = bar.get_tree()
	var gm: Node = tree.get_first_node_in_group("game_manager") if tree != null else null
	if gm != null and is_instance_valid(gm) and bar.get_parent() != gm:
		bar.reparent(gm, false)


static func apply_rects_to_bar(bar: CanvasLayer, m: Dictionary, _mob: bool, theme_id: String, accent: Color, cfg: BossSkillConfig) -> void:
	var panel := bar.get("_panel") as Panel
	if panel == null: return
	var vertical: bool = bool(m.get("vertical", false))
	var panel_w: float = float(m["panel_w"]); var panel_h: float = float(m["panel_h"])
	var track_h: float = float(m["track_h"]); var track_left: float = float(m["track_left"])
	var bar_w: float = float(m["bar_w"])
	var o_t: float = float(m["o_t"]); var o_b: float = float(m["o_b"])
	panel.custom_minimum_size = Vector2(panel_w, panel_h)
	panel.anchor_left = float(m["a_l"]); panel.anchor_right = float(m["a_r"])
	panel.anchor_top = float(m["a_t"]); panel.anchor_bottom = float(m["a_b"])
	panel.offset_left = float(m["o_l"]); panel.offset_right = float(m["o_r"])
	panel.offset_top = o_t; panel.offset_bottom = o_b
	panel.grow_horizontal = Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.size = Vector2(panel_w, panel_h); panel.pivot_offset = panel.size * 0.5; panel.scale = Vector2.ONE
	var decor := bar.get("_decor_host") as Control
	decor.size = Vector2(panel_w, panel_h)
	BossHpBarThemes.build_theme_decorations(decor, theme_id, panel_w, panel_h, track_left)
	var med_r: Rect2 = m["med_rect"] as Rect2
	var pbg := bar.get("_portrait_bg") as Panel
	pbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pbg.position = med_r.position; pbg.size = med_r.size
	pbg.add_theme_stylebox_override("panel", BossHpBarStyle.make_medallion_style(accent, theme_id, true, int(med_r.size.x * 0.5)))
	var port := bar.get("_portrait") as TextureRect
	port.position = Vector2(3.0, 3.0); port.size = med_r.size - Vector2(6.0, 6.0)
	var th: Dictionary = BossHpBarThemes.get_theme(theme_id)
	var n_lbl := bar.get("_name_lbl") as Label
	var name_r: Rect2 = m["name_rect"] as Rect2
	n_lbl.visible = name_r.size.x > 0.0; n_lbl.position = name_r.position; n_lbl.size = name_r.size
	n_lbl.add_theme_color_override("font_color", th["title_color"] as Color); FontStyles.apply_title(n_lbl, int(m["name_fs"])); BossHpBarStyle.apply_mobile_name_backdrop(n_lbl, _mob)
	var pill := bar.get("_phase_pill") as Panel
	var pill_r: Rect2 = m["pill_rect"] as Rect2
	pill.position = pill_r.position; pill.size = pill_r.size
	var pl := bar.get("_phase_lbl") as Label
	pl.add_theme_font_override("font", FontStyles.get_title_font()); pl.add_theme_font_size_override("font_size", int(m["pill_fs"]))
	var pips := bar.get("_pip_host") as Control
	if pips != null: pips.position = m.get("pip_pos", Vector2(track_left, panel_h)) as Vector2
	var t_lbl := bar.get("_timer_lbl") as Label
	t_lbl.visible = false; t_lbl.text = ""
	var sh := bar.get("_shield_fill") as ColorRect
	var sh_r: Rect2 = m["shield_rect"] as Rect2
	sh.position = sh_r.position
	if vertical: sh.size.x = sh_r.size.x
	else: sh.size.y = sh_r.size.y
	var track := bar.get("_track") as Panel
	var tr_r: Rect2 = m["track_rect"] as Rect2
	track.position = tr_r.position; track.size = tr_r.size
	track.add_theme_stylebox_override("panel", BossHpBarStyle.make_trough_style(theme_id))
	var trail := bar.get("_trail_fill") as ColorRect
	var fill := bar.get("_hp_fill") as Panel
	var gloss := bar.get("_hp_gloss") as ColorRect
	if vertical:
		trail.position = Vector2(2.0, 2.0); trail.size.x = track_h - 4.0; trail.color = th["trail_color"] as Color
		fill.position = Vector2(2.0, 2.0); fill.size.x = track_h - 4.0
		gloss.position = Vector2(2.0, 2.0); gloss.size.x = 2.0
	else:
		var fill_h: float = track_h - 4.0
		trail.position = Vector2(2.0, 2.0); trail.size.y = fill_h; trail.color = th["trail_color"] as Color
		fill.position = Vector2(2.0, 2.0); fill.size.y = fill_h
		gloss.position = Vector2(2.0, 2.0); gloss.size.y = 2.0
	var divs := bar.get("_divider_host") as Control; divs.size = track.size
	BossHpBarMarkers.build_milestone_dividers(divs, bar_w, track_h, bar.get("boss") as ZombieBase, cfg, theme_id, vertical)
	var hp_lbl := bar.get("_hp_lbl") as Label
	if vertical:
		if hp_lbl.get_parent() != panel: hp_lbl.reparent(panel, false)
		var hr: Rect2 = m.get("hp_rect", Rect2(-4.0, 200.0, 42.0, 18.0)) as Rect2
		hp_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		hp_lbl.position = hr.position; hp_lbl.size = hr.size
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		if hp_lbl.get_parent() != track: hp_lbl.reparent(track, false)
		hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		hp_lbl.offset_left = 0.0; hp_lbl.offset_top = 0.0; hp_lbl.offset_right = -5.0; hp_lbl.offset_bottom = 0.0
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_lbl.add_theme_font_override("font", FontStyles.get_title_font())
	hp_lbl.add_theme_font_size_override("font_size", int(m["hp_fs"]))
