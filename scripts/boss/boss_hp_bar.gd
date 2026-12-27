extends CanvasLayer
class_name BossHpBar

## 战斗专属首领血条（多 Boss 独立皮肤 / 移动端顶栏原地替换进度条 / PC 端隐藏进度条并底部居中大铭牌）

var boss: ZombieBase = null
var config: BossSkillConfig = null
var _theme_id: String = "classic_iron"
var _panel: Panel = null
var _decor_host: Control = null
var _portrait_bg: Panel = null
var _portrait: TextureRect = null
var _name_lbl: Label = null
var _phase_pill: Panel = null
var _phase_lbl: Label = null
var _track: Panel = null
var _shield_fill: ColorRect = null
var _trail_fill: ColorRect = null
var _hp_fill: Panel = null
var _hp_gloss: ColorRect = null
var _divider_host: Control = null
var _hp_lbl: Label = null
var _flash_rect: ColorRect = null
var _last_phase: int = -1
var _max_total_hp: float = 1.0
var _cur_hp: float = 1.0
var _trail_hp: float = 1.0
var _bar_w: float = 504.0
var _was_active: bool = false
var _fade_tween: Tween = null


static func attach_to_boss(ctrl: Node, zb: ZombieBase, cfg: BossSkillConfig) -> BossHpBar:
	if ctrl == null or zb == null or not is_instance_valid(zb): return null
	var existing := ctrl.get_node_or_null("BossHpBar") as BossHpBar
	if existing != null:
		existing.setup(zb, cfg); return existing
	var bar := BossHpBar.new(); bar.name = "BossHpBar"; bar.setup(zb, cfg); ctrl.add_child(bar); return bar


func get_theme_id() -> String:
	return _theme_id


func setup(p_boss: ZombieBase, p_cfg: BossSkillConfig) -> void:
	boss = p_boss; config = p_cfg; layer = 28
	_theme_id = BossHpBarThemes.resolve_theme_id(boss, config); _last_phase = -1
	if _panel == null: _build_ui()
	_apply_theme_and_layout(); _refresh_static(); _refresh_hp(1, true)


func _ready() -> void:
	add_to_group(BossHpBarStyle.BAR_GROUP)
	if _panel == null: _build_ui()
	_apply_theme_and_layout(); _refresh_static()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(refresh_layout):
		get_viewport().size_changed.connect(refresh_layout)
	if is_inside_tree(): BossHpBarStyle.sync_wave_meter_visibility(get_tree())
	set_process(false)


func _exit_tree() -> void:
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill()
	_fade_tween = null
	if get_viewport() != null and get_viewport().size_changed.is_connected(refresh_layout):
		get_viewport().size_changed.disconnect(refresh_layout)
	if is_in_group(BossHpBarStyle.BAR_GROUP): remove_from_group(BossHpBarStyle.BAR_GROUP)
	if is_inside_tree(): BossHpBarStyle.sync_wave_meter_visibility(get_tree())


func _build_ui() -> void:
	_panel = Panel.new(); _panel.name = "BossBarPanel"; _panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_panel)
	_decor_host = Control.new(); _decor_host.name = "ThemeDecor"; _decor_host.mouse_filter = Control.MOUSE_FILTER_IGNORE; _panel.add_child(_decor_host)
	_portrait_bg = Panel.new(); _portrait_bg.name = "BossMedallion"; _portrait_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; _panel.add_child(_portrait_bg)
	_portrait = TextureRect.new(); _portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE; _portrait_bg.add_child(_portrait)
	_name_lbl = Label.new(); _name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _name_lbl.clip_text = true
	_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; _name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.98))
	_name_lbl.add_theme_constant_override("outline_size", 4); _panel.add_child(_name_lbl)
	_phase_pill = Panel.new(); _phase_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE; _panel.add_child(_phase_pill)
	_phase_lbl = Label.new(); _phase_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _phase_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; _phase_lbl.add_theme_constant_override("outline_size", 2)
	_phase_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02, 0.98)); _phase_pill.add_child(_phase_lbl)
	_shield_fill = ColorRect.new(); _shield_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; _panel.add_child(_shield_fill)
	_track = Panel.new(); _track.name = "HpTrack"; _track.clip_contents = true; _track.mouse_filter = Control.MOUSE_FILTER_IGNORE; _panel.add_child(_track)
	_trail_fill = ColorRect.new(); _trail_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; _track.add_child(_trail_fill)
	_hp_fill = Panel.new(); _hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; _track.add_child(_hp_fill)
	_hp_gloss = ColorRect.new(); _hp_gloss.color = Color(1.0, 0.96, 0.90, 0.30); _hp_gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE; _track.add_child(_hp_gloss)
	_flash_rect = ColorRect.new(); _flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.92, 0.65, 0.0); _flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE; _track.add_child(_flash_rect)
	_divider_host = Control.new(); _divider_host.name = "PhaseDividers"; _divider_host.mouse_filter = Control.MOUSE_FILTER_IGNORE; _track.add_child(_divider_host)
	_hp_lbl = Label.new(); _hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; _hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	_hp_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02, 0.98))
	_hp_lbl.add_theme_constant_override("outline_size", 4); _track.add_child(_hp_lbl)


func refresh_layout() -> void:
	if _panel != null and is_instance_valid(_panel):
		_apply_theme_and_layout(); _apply_bar_widths()


func _apply_theme_and_layout() -> void:
	if _panel == null: return
	var mob := PlatformProfile.is_mobile()
	var th := BossHpBarThemes.get_theme(_theme_id)
	var accent := config.accent_color if config != null else (th["medallion_border"] as Color)
	var cur_p := maxi(1, _last_phase)
	var m := BossHpBarStyle.compute_bar_layout(mob, get_viewport() if is_inside_tree() else null, get_tree() if is_inside_tree() else null)
	var panel_w := float(m["panel_w"]); var panel_h := float(m["panel_h"])
	var top_h := float(m["top_h"]); var pill_w := float(m["pill_w"])
	var track_y := float(m["track_y"]); var track_h := float(m["track_h"])
	var med_sz := float(m["med_sz"]); var track_left := float(m["track_left"])
	var fill_h := track_h - 6.0; _bar_w = float(m["bar_w"])
	_panel.anchor_left = float(m["a_l"]); _panel.anchor_right = float(m["a_r"])
	_panel.anchor_top = float(m["a_t"]); _panel.anchor_bottom = float(m["a_b"])
	_panel.offset_left = float(m["o_l"]); _panel.offset_right = float(m["o_r"])
	_panel.offset_top = float(m["o_t"]); _panel.offset_bottom = float(m["o_b"])
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_END if mob else Control.GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size = Vector2(panel_w, panel_h)
	_panel.size = Vector2(panel_w, panel_h); _panel.pivot_offset = _panel.size * 0.5
	_decor_host.size = Vector2(panel_w, panel_h)
	BossHpBarThemes.build_theme_decorations(_decor_host, _theme_id, panel_w, panel_h, track_left)
	_portrait_bg.position = Vector2(-6.0, (panel_h - med_sz) * 0.5 - 2.0); _portrait_bg.size = Vector2(med_sz, med_sz)
	_portrait_bg.add_theme_stylebox_override("panel", BossHpBarStyle.make_medallion_style(accent, _theme_id))
	_portrait.position = Vector2(8.0, 8.0); _portrait.size = Vector2(med_sz - 16.0, med_sz - 16.0)
	_name_lbl.position = Vector2(track_left, 8.0); _name_lbl.size = Vector2(maxf(80.0, panel_w - track_left - pill_w - 28.0), top_h)
	_name_lbl.add_theme_color_override("font_color", th["title_color"] as Color); FontStyles.apply_title(_name_lbl, 17)
	_phase_pill.position = Vector2(panel_w - pill_w - 20.0, 8.0); _phase_pill.size = Vector2(pill_w, top_h)
	FontStyles.apply_title(_phase_lbl, 12); _apply_phase_style(cur_p)
	_shield_fill.position = Vector2(track_left, track_y - 4.0); _shield_fill.size.y = 3.0; _shield_fill.color = th["shield_color"] as Color
	_track.position = Vector2(track_left, track_y); _track.size = Vector2(_bar_w + 6.0, track_h)
	_track.add_theme_stylebox_override("panel", BossHpBarStyle.make_trough_style(_theme_id))
	_trail_fill.position = Vector2(3.0, 3.0); _trail_fill.size.y = fill_h; _trail_fill.color = th["trail_color"] as Color
	_hp_fill.position = Vector2(3.0, 3.0); _hp_fill.size.y = fill_h
	_hp_gloss.position = Vector2(3.0, 3.0); _hp_gloss.size.y = maxf(5.0, fill_h * 0.36)
	var p2_r := config.phase2_hp_ratio if config != null else 0.65
	var p3_r := config.phase3_hp_ratio if config != null else 0.30
	_divider_host.size = _track.size
	BossHpBarStyle.add_phase_dividers(_divider_host, _bar_w, track_h, p2_r, p3_r, _theme_id)
	FontStyles.apply_title(_hp_lbl, 13)


func _apply_phase_style(cur_phase: int) -> void:
	var p_col := BossHpBarStyle.get_phase_badge_color(cur_phase, _theme_id)
	_phase_lbl.text = BossHpBarThemes.get_phase_label(_theme_id, cur_phase)
	_phase_lbl.add_theme_color_override("font_color", p_col)
	var ph_sb := StyleBoxFlat.new()
	ph_sb.bg_color = Color(p_col.r * 0.24, p_col.g * 0.16, p_col.b * 0.18, 0.96)
	ph_sb.border_color = p_col; ph_sb.set_border_width_all(2); ph_sb.set_corner_radius_all(6)
	_phase_pill.add_theme_stylebox_override("panel", ph_sb)
	_hp_fill.add_theme_stylebox_override("panel", BossHpBarStyle.make_hp_fill_style(cur_phase, _theme_id))
	_panel.add_theme_stylebox_override("panel", BossHpBarStyle.make_plaque_style(p_col, _theme_id))


func _apply_bar_widths() -> void:
	var fill_w := _bar_w * clampf(_cur_hp / maxf(1.0, _max_total_hp), 0.0, 1.0)
	_hp_fill.size.x = fill_w; _hp_gloss.size.x = maxf(0.0, fill_w - 2.0)
	_trail_fill.size.x = _bar_w * clampf(_trail_hp / maxf(1.0, _max_total_hp), 0.0, 1.0)


func _refresh_static() -> void:
	if _panel == null: return
	var zid := boss.zombie_data.zombie_id if (boss != null and boss.zombie_data != null) else ""
	var title := config.boss_title if (config != null and config.boss_title != "") else (boss.zombie_data.zombie_name if (boss != null and boss.zombie_data != null) else "阶段首领")
	_name_lbl.text = title
	var p_path := config.boss_portrait_path if (config != null and config.boss_portrait_path != "") else ""
	var tex: Texture2D = VisualAssets.get_texture(p_path) if p_path != "" else null
	_portrait.texture = tex if tex != null else VisualAssets.get_boss_portrait(zid)


func sync_state(cur_phase: int, max_total: float) -> void:
	_max_total_hp = maxf(1.0, max_total); _refresh_hp(cur_phase, false)


func _process(delta: float) -> void:
	if _panel == null or not _panel.visible:
		set_process(false); return
	if _trail_hp > _cur_hp:
		_trail_hp = move_toward(_trail_hp, _cur_hp, maxf(_max_total_hp * 0.35, (_trail_hp - _cur_hp) * 4.5) * delta)
		_trail_fill.size.x = _bar_w * clampf(_trail_hp / _max_total_hp, 0.0, 1.0)
	else:
		_trail_hp = _cur_hp; _trail_fill.size.x = _bar_w * clampf(_trail_hp / _max_total_hp, 0.0, 1.0)
		set_process(false)


func _refresh_hp(cur_phase: int, instant: bool) -> void:
	var active := _panel != null and boss != null and is_instance_valid(boss) and boss.is_active
	if not active:
		if _panel != null: _panel.visible = false
		_was_active = false; set_process(false)
		if is_inside_tree(): BossHpBarStyle.sync_wave_meter_visibility(get_tree())
		return
	_panel.visible = true
	if not _was_active:
		_was_active = true
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill()
			_panel.modulate.a = 0.0; _fade_tween = create_tween(); _fade_tween.tween_property(_panel, "modulate:a", 1.0, 0.22)
	if is_inside_tree(): BossHpBarStyle.sync_wave_meter_visibility(get_tree())

	var armor := maxf(0.0, boss.current_armor_health)
	var cur := maxf(0.0, boss.current_health + armor)
	_max_total_hp = maxf(_max_total_hp, cur); _cur_hp = cur
	if instant or cur > _trail_hp: _trail_hp = cur
	elif _trail_hp > _cur_hp: set_process(true)
	_apply_bar_widths()
	var sh_base := maxf(1.0, maxf(armor, boss.zombie_data.armor_health * boss.custom_hp_mult if boss.zombie_data != null else 1.0))
	_shield_fill.size.x = (_bar_w + 6.0) * clampf(armor / sh_base, 0.0, 1.0) if armor > 0.0 else 0.0
	_hp_lbl.text = "%d / %d" % [int(round(cur)), int(round(_max_total_hp))]

	var bone := BoneMarshalBattle.get_for(boss)
	if bone != null:
		_name_lbl.text = "%s  骨令 %d/4%s" % [config.boss_title, bone.stock, "  骨甲 %d" % int(bone.shield) if bone.shield > 0 else ""]
		if bone.shield > 0: _shield_fill.size.x = (_bar_w + 6.0) * clampf(bone.shield / BoneMarshalBattle.SHIELD_CAP, 0.0, 1.0)
	if ZombieBoneLord.is_lord(boss):
		_name_lbl.text = "%s  刀势 %d/3%s" % [config.boss_title, int(boss.trait_state.get("lord_stance", 0)), "  破势!" if str(boss.trait_state.get("lord_pose", "")) == "stance_break" else ""]
	if ZombieRedEyeTyrant.is_tyrant(boss):
		_name_lbl.text = "%s  震势 %d/3%s" % [config.boss_title, int(boss.trait_state.get("tyrant_rage", 0)), "  破势!" if str(boss.trait_state.get("tyrant_pose", "")) == "stance_break" else ""]
	if ZombossBattleController.is_zomboss(boss):
		_name_lbl.text = ZombossBattleController.format_hp_title(boss, config)

	if cur_phase != _last_phase:
		_last_phase = cur_phase; _apply_phase_style(cur_phase)
		if not instant and is_inside_tree():
			_panel.scale = Vector2(1.035, 1.07)
			var tw := create_tween(); tw.tween_property(_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if _flash_rect != null:
				_flash_rect.color = Color(1.0, 0.92, 0.65, 0.72)
				var ftw := create_tween(); ftw.tween_property(_flash_rect, "color:a", 0.0, 0.28)
