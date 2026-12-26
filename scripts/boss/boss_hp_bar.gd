extends CanvasLayer
class_name BossHpBar

## 战斗中底部居中专属首领血条（黑曜石金边铭牌 / 延迟掉血残影 / 护盾细条 / 顶沿阶段刻度 / P1-P3 徽章）

var boss: ZombieBase = null
var config: BossSkillConfig = null
var _panel: Panel = null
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
var _hp_lbl: Label = null
var _last_phase: int = -1
var _max_total_hp: float = 1.0
var _cur_hp: float = 1.0
var _trail_hp: float = 1.0
var _bar_w: float = 496.0


static func attach_to_boss(ctrl: Node, zb: ZombieBase, cfg: BossSkillConfig) -> BossHpBar:
	if ctrl == null or zb == null or not is_instance_valid(zb):
		return null
	var existing := ctrl.get_node_or_null("BossHpBar") as BossHpBar
	if existing != null:
		existing.setup(zb, cfg)
		return existing
	var bar := BossHpBar.new()
	bar.name = "BossHpBar"
	bar.setup(zb, cfg)
	ctrl.add_child(bar)
	return bar


func setup(p_boss: ZombieBase, p_cfg: BossSkillConfig) -> void:
	boss = p_boss
	config = p_cfg
	layer = 28
	if _panel == null:
		_build_ui()
	_refresh_static()
	_refresh_hp(1, true)


func _ready() -> void:
	if _panel == null:
		_build_ui()
	_refresh_static()
	set_process(false)


func _build_ui() -> void:
	var accent := _harmonize_accent(config.accent_color if config != null else Color(0.88, 0.32, 0.36, 1.0))
	var mob := PlatformProfile.is_mobile()
	var panel_h := 80.0 if mob else 66.0; var top_h := 28.0 if mob else 22.0; var pill_w := 108.0 if mob else 82.0
	var track_y := 44.0 if mob else 35.0; var track_h := 28.0 if mob else 22.0; var fill_h := track_h - 4.0
	_panel = Panel.new()
	_panel.name = "BossBarPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -296.0; _panel.offset_right = 296.0; _panel.offset_top = -(panel_h + 12.0); _panel.offset_bottom = -12.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size = Vector2(592.0, panel_h)
	_panel.size = Vector2(592.0, panel_h)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.08, 0.06, 0.09, 0.94)
	p_sb.border_color = Color(0.78, 0.62, 0.32, 0.95)
	p_sb.set_border_width_all(2)
	p_sb.border_width_bottom = 3
	p_sb.set_corner_radius_all(10)
	p_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	p_sb.shadow_size = 10
	p_sb.shadow_offset = Vector2(0.0, 3.0)
	_panel.add_theme_stylebox_override("panel", p_sb)
	add_child(_panel)

	var top_trim := ColorRect.new()
	top_trim.position = Vector2(14.0, 2.0)
	top_trim.size = Vector2(564.0, 1.0)
	top_trim.color = Color(1.0, 0.88, 0.58, 0.32)
	top_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(top_trim)

	_portrait_bg = Panel.new()
	_portrait_bg.position = Vector2(8.0, (panel_h - 50.0) * 0.5)
	_portrait_bg.size = Vector2(50.0, 50.0)
	_portrait_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb_sb := StyleBoxFlat.new()
	pb_sb.bg_color = Color(0.16, 0.11, 0.15, 0.98)
	pb_sb.border_color = accent.lightened(0.15)
	pb_sb.set_border_width_all(2)
	pb_sb.set_corner_radius_all(8)
	_portrait_bg.add_theme_stylebox_override("panel", pb_sb)
	_panel.add_child(_portrait_bg)

	_portrait = TextureRect.new()
	_portrait.position = Vector2(3.0, 3.0)
	_portrait.size = Vector2(44.0, 44.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_bg.add_child(_portrait)

	_name_lbl = Label.new()
	_name_lbl.position = Vector2(70.0, 7.0); _name_lbl.size = Vector2(592.0 - 70.0 - pill_w - 22.0, top_h)
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.clip_text = true; _name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(_name_lbl, 16)
	_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.06, 0.95))
	_name_lbl.add_theme_constant_override("outline_size", 3)
	_panel.add_child(_name_lbl)

	_phase_pill = Panel.new()
	_phase_pill.position = Vector2(592.0 - pill_w - 14.0, 7.0); _phase_pill.size = Vector2(pill_w, top_h)
	_phase_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_phase_pill)

	_phase_lbl = Label.new()
	_phase_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(_phase_lbl, 12)
	_phase_lbl.add_theme_constant_override("outline_size", 2)
	_phase_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05, 0.95))
	_phase_pill.add_child(_phase_lbl)

	_shield_fill = ColorRect.new()
	_shield_fill.position = Vector2(70.0, track_y - 4.0)
	_shield_fill.size = Vector2(0.0, 3.0)
	_shield_fill.color = Color(0.56, 0.90, 1.0, 0.95)
	_shield_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_shield_fill)

	_track = Panel.new()
	_track.name = "HpTrack"
	_track.position = Vector2(70.0, track_y); _track.size = Vector2(_bar_w + 4.0, track_h)
	_track.clip_contents = true
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr_sb := StyleBoxFlat.new()
	tr_sb.bg_color = Color(0.05, 0.03, 0.05, 0.96)
	tr_sb.border_color = Color(0.42, 0.34, 0.24, 0.92)
	tr_sb.set_border_width_all(1)
	tr_sb.set_corner_radius_all(5)
	_track.add_theme_stylebox_override("panel", tr_sb)
	_panel.add_child(_track)

	_trail_fill = ColorRect.new()
	_trail_fill.position = Vector2(2.0, 2.0); _trail_fill.size = Vector2(_bar_w, fill_h)
	_trail_fill.color = Color(1.0, 0.88, 0.56, 0.78)
	_trail_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_trail_fill)

	_hp_fill = Panel.new()
	_hp_fill.position = Vector2(2.0, 2.0); _hp_fill.size = Vector2(_bar_w, fill_h)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hf_sb := StyleBoxFlat.new()
	hf_sb.bg_color = accent
	hf_sb.border_color = accent.darkened(0.35)
	hf_sb.border_width_bottom = 2
	hf_sb.set_corner_radius_all(3)
	_hp_fill.add_theme_stylebox_override("panel", hf_sb)
	_track.add_child(_hp_fill)

	_hp_gloss = ColorRect.new()
	_hp_gloss.position = Vector2(2.0, 2.0)
	_hp_gloss.size = Vector2(_bar_w, 6.0)
	_hp_gloss.color = Color(1.0, 0.95, 0.92, 0.24)
	_hp_gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_hp_gloss)

	var p2_r := config.phase2_hp_ratio if config != null else 0.65
	var p3_r := config.phase3_hp_ratio if config != null else 0.30
	for r_val: float in [p3_r, p2_r]:
		var notch := ColorRect.new()
		notch.position = Vector2(2.0 + _bar_w * clampf(r_val, 0.05, 0.95) - 1.0, 0.0)
		notch.size = Vector2(2.0, 6.0)
		notch.color = Color(1.0, 0.88, 0.50, 0.90)
		notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_track.add_child(notch)

	_hp_lbl = Label.new()
	_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(_hp_lbl, 12)
	_hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	_hp_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.04, 0.96))
	_hp_lbl.add_theme_constant_override("outline_size", 3)
	_track.add_child(_hp_lbl)


func _harmonize_accent(raw: Color) -> Color:
	var h := raw.h
	var s := clampf(raw.s, 0.48, 0.72)
	var v := clampf(raw.v, 0.56, 0.78)
	return Color.from_hsv(h, s, v, 1.0)


func _refresh_static() -> void:
	if _panel == null:
		return
	var zid := boss.zombie_data.zombie_id if (boss != null and boss.zombie_data != null) else ""
	var title := config.boss_title if (config != null and config.boss_title != "") else (boss.zombie_data.zombie_name if (boss != null and boss.zombie_data != null) else "阶段首领")
	_name_lbl.text = title
	var p_path := config.boss_portrait_path if (config != null and config.boss_portrait_path != "") else ""
	var tex: Texture2D = VisualAssets.get_texture(p_path) if p_path != "" else null
	if tex == null:
		tex = VisualAssets.get_boss_portrait(zid)
	_portrait.texture = tex


func sync_state(cur_phase: int, max_total: float) -> void:
	_max_total_hp = maxf(1.0, max_total)
	_refresh_hp(cur_phase, false)


func _process(delta: float) -> void:
	if _panel == null or not _panel.visible:
		set_process(false)
		return
	if _trail_hp > _cur_hp:
		_trail_hp = move_toward(_trail_hp, _cur_hp, maxf(_max_total_hp * 0.35, (_trail_hp - _cur_hp) * 4.5) * delta)
		_trail_fill.size.x = _bar_w * clampf(_trail_hp / _max_total_hp, 0.0, 1.0)
	else:
		_trail_hp = _cur_hp
		_trail_fill.size.x = _bar_w * clampf(_trail_hp / _max_total_hp, 0.0, 1.0)
		set_process(false)


func _refresh_hp(cur_phase: int, instant: bool) -> void:
	if _panel == null or boss == null or not is_instance_valid(boss) or not boss.is_active:
		if _panel != null:
			_panel.visible = false
		set_process(false)
		return
	_panel.visible = true
	var armor := maxf(0.0, boss.current_armor_health)
	var cur := maxf(0.0, boss.current_health + armor)
	_max_total_hp = maxf(_max_total_hp, cur)
	_cur_hp = cur
	if instant or cur > _trail_hp:
		_trail_hp = cur
	elif _trail_hp > _cur_hp:
		set_process(true)
	var hp_ratio := clampf(cur / _max_total_hp, 0.0, 1.0)
	var fill_w := _bar_w * hp_ratio
	_hp_fill.size.x = fill_w
	_hp_gloss.size.x = maxf(0.0, fill_w - 2.0)
	_trail_fill.size.x = _bar_w * clampf(_trail_hp / _max_total_hp, 0.0, 1.0)
	var sh_base := maxf(1.0, maxf(armor, boss.zombie_data.armor_health * boss.custom_hp_mult if boss.zombie_data != null else 1.0))
	_shield_fill.size.x = (_bar_w + 4.0) * clampf(armor / sh_base, 0.0, 1.0) if armor > 0.0 else 0.0
	_hp_lbl.text = "%d / %d" % [int(round(cur)), int(round(_max_total_hp))]
	var bone := BoneMarshalBattle.get_for(boss)
	if bone != null:
		_name_lbl.text = "%s  骨令 %d/4%s" % [config.boss_title, bone.stock, "  骨甲 %d" % int(bone.shield) if bone.shield > 0 else ""]
		if bone.shield > 0: _shield_fill.size.x = (_bar_w+4.0)*clampf(bone.shield/BoneMarshalBattle.SHIELD_CAP,0,1)
	if ZombieBoneLord.is_lord(boss): _name_lbl.text = "%s  刀势 %d/3%s" % [config.boss_title,int(boss.trait_state.get("lord_stance",0)), "  破势!" if str(boss.trait_state.get("lord_pose",""))=="stance_break" else ""]
	if ZombieRedEyeTyrant.is_tyrant(boss): _name_lbl.text = "%s  震势 %d/3%s" % [config.boss_title, int(boss.trait_state.get("tyrant_rage", 0)), "  破势!" if str(boss.trait_state.get("tyrant_pose", "")) == "stance_break" else ""]
	if ZombossBattleController.is_zomboss(boss): _name_lbl.text = ZombossBattleController.format_hp_title(boss, config)
	if cur_phase != _last_phase:
		_last_phase = cur_phase
		var p_col := Color(1.0, 0.42, 0.34) if cur_phase >= 3 else (Color(1.0, 0.72, 0.30) if cur_phase == 2 else Color(0.98, 0.88, 0.50))
		var p_txt := ("P%d 狂暴" if cur_phase >= 3 else ("P%d 激斗" if cur_phase == 2 else "P%d 阶段")) % cur_phase
		_phase_lbl.text = p_txt
		_phase_lbl.add_theme_color_override("font_color", p_col)
		var ph_sb := StyleBoxFlat.new()
		ph_sb.bg_color = Color(p_col.r * 0.24, p_col.g * 0.18, p_col.b * 0.16, 0.94)
		ph_sb.border_color = p_col
		ph_sb.set_border_width_all(1)
		ph_sb.set_corner_radius_all(5)
		_phase_pill.add_theme_stylebox_override("panel", ph_sb)
		if not instant and is_inside_tree():
			_panel.scale = Vector2(1.03, 1.06)
			var tw := create_tween()
			tw.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
