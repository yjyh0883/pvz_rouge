extends CanvasLayer
class_name BossHpBar

## 战斗专属首领单轨铁木细血槽（PvZ1 风格 / 双端白栅栏避让 / 窄顶栏自动右路竖槽 / 点击穿透与点按详显）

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
var _timer_lbl: Label = null
var _pip_host: Control = null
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
var _bar_w: float = 354.0
var _was_active: bool = false
var _fade_tween: Tween = null
var _single_row: bool = true
var _vertical: bool = false
var _compact_level: int = 0
var _warn_mode: bool = false; var _warn_urgency: float = 0.0; var _warn_pulse_t: float = 0.0; var _strong_push_seen: bool = false
var _has_timer: bool = false
var _exiting: bool = false
var _exit_mode: String = ""
var _highlight_t: float = 0.0
var _exact_hp_t: float = 0.0
var _hovering_medallion: bool = false
var _base_o_t: float = 10.0
var _base_o_b: float = 50.0


static func attach_to_boss(ctrl: Node, zb: ZombieBase, cfg: BossSkillConfig) -> BossHpBar:
	if ctrl == null or zb == null or not is_instance_valid(zb): return null
	var existing := ctrl.get_node_or_null("BossHpBar") as BossHpBar
	if existing != null:
		existing.setup(zb, cfg); return existing
	var bar := BossHpBar.new(); bar.name = "BossHpBar"; bar.setup(zb, cfg); ctrl.add_child(bar); return bar


static func notify_boss_exit(zb: ZombieBase, escaped: bool, is_fatal: bool = false) -> void:
	if zb == null or not is_instance_valid(zb): return
	var ctrl: Node = zb.get_node_or_null("BossFsmController")
	if ctrl != null:
		var bar := ctrl.get_node_or_null("BossHpBar") as BossHpBar
		if bar != null: bar.begin_exit(escaped, is_fatal); return
	var tree: SceneTree = zb.get_tree() if zb.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	if tree == null: return
	for bv: Variant in tree.get_nodes_in_group(BossHpBarStyle.BAR_GROUP):
		var b := bv as BossHpBar
		if b != null and is_instance_valid(b) and b.boss == zb: b.begin_exit(escaped, is_fatal); return


func get_theme_id() -> String:
	return _theme_id


func _on_medallion_inspect() -> void:
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	if not BossHpBarFx.is_gameplay_interactive(tree): return
	if boss != null and is_instance_valid(boss) and boss.get_parent() != null:
		BossPatrolZoneOverlay.ensure(boss.get_parent()).pulse_inspect(boss, 2.5)
	var th: Dictionary = BossHpBarThemes.get_theme(_theme_id)
	var accent: Color = config.accent_color if config != null else (th["medallion_border"] as Color)
	BossHpBarFx.show_boss_intro_card(tree, boss, config, accent)


func _input(event: InputEvent) -> void:
	if _exiting or _panel == null or not _panel.visible: return
	if (not PlatformProfile.is_mobile()) and (event is InputEventMouseMotion):
		check_passive_hover_at((event as InputEventMouseMotion).position)
		return
	var press_pos := Vector2(-9999.0, -9999.0)
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT: press_pos = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed: press_pos = (event as InputEventScreenTouch).position
	if press_pos.x > -9000.0: check_passive_press_at(press_pos)


func check_passive_hover_at(screen_pos: Vector2) -> bool:
	if _exiting or _panel == null or not _panel.visible or _portrait_bg == null:
		_hovering_medallion = false; return false
	if not BossHpBarFx.is_gameplay_interactive(get_tree() if is_inside_tree() else null):
		_hovering_medallion = false; return false
	var inside: bool = _portrait_bg.get_global_rect().has_point(screen_pos)
	if inside and not _hovering_medallion:
		_hovering_medallion = true; _on_medallion_inspect(); return true
	if not inside: _hovering_medallion = false
	return inside


func check_passive_press_at(screen_pos: Vector2) -> bool:
	if _exiting or _panel == null or not _panel.visible: return false
	if not BossHpBarFx.is_gameplay_interactive(get_tree() if is_inside_tree() else null): return false
	if _portrait_bg != null and _portrait_bg.get_global_rect().has_point(screen_pos):
		_on_medallion_inspect(); return true
	if _track != null and _track.get_global_rect().has_point(screen_pos):
		_exact_hp_t = 3.0; _sync_hp_readout(); set_process(true); return true
	return false


func setup(p_boss: ZombieBase, p_cfg: BossSkillConfig) -> void:
	boss = p_boss; config = p_cfg; layer = 28; _exiting = false; _exit_mode = ""
	_theme_id = BossHpBarThemes.resolve_theme_id(boss, config); _last_phase = -1
	if _panel == null: _build_ui()
	_apply_theme_and_layout(); _refresh_static(); _refresh_hp(1, true)


func _ready() -> void:
	BossHpBarLayout.assign_spawn_order(self)
	add_to_group(BossHpBarStyle.BAR_GROUP)
	if _panel == null: _build_ui()
	_apply_theme_and_layout(); _refresh_static()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(refresh_layout):
		get_viewport().size_changed.connect(refresh_layout)
	if is_inside_tree(): BossHpBarStyle.sync_all_bars(get_tree())
	set_process(false)


func _exit_tree() -> void:
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill()
	_fade_tween = null
	if get_viewport() != null and get_viewport().size_changed.is_connected(refresh_layout): get_viewport().size_changed.disconnect(refresh_layout)
	if is_in_group(BossHpBarStyle.BAR_GROUP): remove_from_group(BossHpBarStyle.BAR_GROUP)
	if is_inside_tree() and get_tree() != null: BossHpBarStyle.sync_all_bars(get_tree())

func _build_ui() -> void: BossHpBarStyle.build_bar_widgets(self)

func refresh_layout() -> void:
	if _exiting or _panel == null or not is_instance_valid(_panel): return
	_apply_theme_and_layout(); _apply_bar_widths()


func _apply_theme_and_layout() -> void:
	if _panel == null: return
	var mob: bool = PlatformProfile.is_mobile()
	var th: Dictionary = BossHpBarThemes.get_theme(_theme_id)
	var accent: Color = config.accent_color if config != null else (th["medallion_border"] as Color)
	var m: Dictionary = BossHpBarLayout.compute_bar_layout(self, mob, get_viewport() if is_inside_tree() else null, get_tree() if is_inside_tree() else null, _warn_mode, _has_timer)
	_vertical = bool(m.get("vertical", false)); _single_row = true; _compact_level = int(m["compact_level"])
	_bar_w = float(m["bar_w"]); _base_o_t = float(m["o_t"]); _base_o_b = float(m["o_b"])
	BossHpBarFx.apply_rects_to_bar(self, m, mob, _theme_id, accent, config)
	_apply_phase_style(maxi(1, _last_phase)); _sync_hp_readout()


func _apply_phase_style(cur_phase: int) -> void:
	var p_col: Color = BossHpBarStyle.get_phase_badge_color(cur_phase, _theme_id)
	_phase_lbl.text = BossHpBarThemes.get_short_phase_label(cur_phase)
	_phase_lbl.add_theme_color_override("font_color", p_col.lightened(0.22))
	var ph_sb := StyleBoxFlat.new()
	ph_sb.bg_color = Color(0.14, 0.09, 0.05, 0.98)
	ph_sb.border_color = p_col; ph_sb.set_border_width_all(2); ph_sb.set_corner_radius_all(5)
	_phase_pill.add_theme_stylebox_override("panel", ph_sb)
	_hp_fill.add_theme_stylebox_override("panel", BossHpBarStyle.make_hp_fill_style(cur_phase, _theme_id))
	_panel.add_theme_stylebox_override("panel", BossHpBarStyle.make_plaque_style(p_col, _theme_id, true))


func _apply_bar_widths() -> void:
	var r_cur: float = clampf(_cur_hp / maxf(1.0, _max_total_hp), 0.0, 1.0)
	var r_trl: float = clampf(_trail_hp / maxf(1.0, _max_total_hp), 0.0, 1.0)
	if _vertical:
		var fh: float = _bar_w * r_cur; var th: float = _bar_w * r_trl
		_hp_fill.position.y = 2.0 + (_bar_w - fh); _hp_fill.size.y = fh
		_hp_gloss.position.y = _hp_fill.position.y; _hp_gloss.size.y = maxf(0.0, fh - 2.0)
		_trail_fill.position.y = 2.0 + (_bar_w - th); _trail_fill.size.y = th
	else:
		var fw: float = _bar_w * r_cur
		_hp_fill.position.y = 2.0; _hp_fill.size.x = fw
		_hp_gloss.position.y = 2.0; _hp_gloss.size.x = maxf(0.0, fw - 2.0)
		_trail_fill.position.y = 2.0; _trail_fill.size.x = _bar_w * r_trl


func _sync_hp_readout() -> void:
	if _hp_lbl == null: return
	var exact: bool = _exact_hp_t > 0.0 and not _vertical
	_hp_lbl.text = BossHpBarFx.format_hp_text(_cur_hp, _max_total_hp, _compact_level, exact, _vertical)
	if not _vertical:
		_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if exact else HORIZONTAL_ALIGNMENT_RIGHT
		_hp_lbl.offset_right = 0.0 if exact else -5.0


func _refresh_static() -> void:
	if _panel == null: return
	var zid: String = boss.zombie_data.zombie_id if (boss != null and boss.zombie_data != null) else ""
	_name_lbl.text = BossHpBarFx.format_title(boss, config, _compact_level)
	var tex: Texture2D = ZombiePortraitCropHelper.get_headshot_texture(zid) if zid != "" else null
	if tex == null and config != null and config.boss_portrait_path != "": tex = VisualAssets.get_texture(config.boss_portrait_path)
	_portrait.texture = tex if tex != null else VisualAssets.get_boss_portrait(zid)

func sync_state(cur_phase: int, max_total: float) -> void:
	if _exiting: return
	_max_total_hp = maxf(1.0, max_total); _refresh_hp(cur_phase, false)


func begin_exit(escaped: bool, is_fatal: bool = false) -> void:
	if _exiting: return
	_exiting = true; _exit_mode = "escape" if escaped else "kill"; _was_active = false; set_process(false)
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill()
	_fade_tween = null
	if _panel != null:
		if not escaped: _cur_hp = 0.0; _trail_hp = 0.0; _apply_bar_widths(); _sync_hp_readout()
		if _timer_lbl != null: _timer_lbl.visible = false; _timer_lbl.text = ""
	if is_inside_tree(): BossHpBarStyle.sync_all_bars(get_tree())
	_fade_tween = BossHpBarFx.play_exit(self, _panel, _flash_rect, escaped, is_fatal)


func _process(delta: float) -> void:
	if _exiting or _panel == null or not _panel.visible: set_process(false); return
	var busy: bool = false
	if _trail_hp > _cur_hp:
		_trail_hp = move_toward(_trail_hp, _cur_hp, maxf(_max_total_hp * 0.35, (_trail_hp - _cur_hp) * 4.5) * delta)
		_apply_bar_widths(); busy = _trail_hp > _cur_hp
	else:
		_trail_hp = _cur_hp; _apply_bar_widths()
	if _highlight_t > 0.0:
		_highlight_t = maxf(0.0, _highlight_t - delta); busy = busy or _highlight_t > 0.0
	if _exact_hp_t > 0.0:
		_exact_hp_t = maxf(0.0, _exact_hp_t - delta)
		if _exact_hp_t <= 0.0: _sync_hp_readout()
		else: busy = true
	if _warn_mode and _warn_urgency > 0.0:
		_warn_pulse_t += delta; busy = true
		var acc: Color = config.accent_color if config != null else (BossHpBarThemes.get_theme(_theme_id)["medallion_border"] as Color)
		BossHpBarFx.apply_warn_pulse(self, _warn_pulse_t, _warn_urgency, _strong_push_seen, _theme_id, acc)
	if not busy: set_process(false)


func _refresh_hp(cur_phase: int, instant: bool) -> void:
	if _exiting: return
	var active: bool = _panel != null and boss != null and is_instance_valid(boss) and boss.is_active
	if not active:
		if _was_active:
			begin_exit(boss != null and is_instance_valid(boss) and boss.has_meta(BossEscapeService.META_ESCAPING))
		else:
			if _panel != null: _panel.visible = false
			set_process(false)
			if is_inside_tree(): BossHpBarStyle.sync_wave_meter_visibility(get_tree())
		return
	_panel.visible = true
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var just_activated: bool = not _was_active
	if just_activated:
		_was_active = true
		if tree != null: BossHpBarStyle.sync_all_bars(tree)
	var armor: float = maxf(0.0, boss.current_armor_health)
	var cur: float = maxf(0.0, boss.current_health + armor)
	_max_total_hp = maxf(_max_total_hp, cur); _cur_hp = cur
	if instant or cur > _trail_hp: _trail_hp = cur
	elif _trail_hp > _cur_hp: set_process(true)
	var ws: Dictionary = BossHpBarFx.get_warning_state(boss)
	var new_warn: bool = bool(ws["warn"]); _warn_urgency = float(ws["urgency"]); var sp_now: bool = bool(ws["strong_push"]); var extra_pulse: bool = float(ws.get("pre_push_u", 0.0)) > 0.0 or bool(ws.get("unstoppable", false))
	var sp_enter: bool = sp_now and not _strong_push_seen
	if sp_enter: _strong_push_seen = true
	var warn_changed: bool = (new_warn != _warn_mode) or sp_enter or extra_pulse
	_warn_mode = new_warn; _has_timer = false
	_apply_bar_widths()
	var th: Dictionary = BossHpBarThemes.get_theme(_theme_id)
	var accent: Color = config.accent_color if config != null else (th["medallion_border"] as Color)
	var sh_vis: Dictionary = BossHpBarFx.get_shield_visual(boss, th)
	_shield_fill.color = sh_vis["color"] as Color
	if _vertical: _shield_fill.size.y = _track.size.y * float(sh_vis["ratio"])
	else: _shield_fill.size.x = _track.size.x * float(sh_vis["ratio"])
	_sync_hp_readout(); _name_lbl.text = BossHpBarFx.format_title(boss, config, _compact_level)
	BossHpBarMarkers.sync_energy_pips(_pip_host, boss, accent)
	if _timer_lbl != null: _timer_lbl.visible = false; _timer_lbl.text = ""
	if sp_enter and not instant and tree != null and _flash_rect != null:
		_highlight_t = 0.35; _flash_rect.color = Color(1.0, 0.30, 0.22, 0.55); set_process(true)
		create_tween().tween_property(_flash_rect, "color:a", 0.0, 0.35)
	if warn_changed or _warn_mode: BossHpBarFx.apply_warn_pulse(self, _warn_pulse_t, _warn_urgency, _strong_push_seen, _theme_id, accent)
	if _warn_mode or extra_pulse: set_process(true)
	if cur_phase != _last_phase:
		_last_phase = cur_phase; _apply_phase_style(cur_phase)
		if not instant and tree != null:
			_panel.scale = Vector2.ONE; _highlight_t = 0.30; set_process(true)
			if _flash_rect != null:
				_flash_rect.color = Color(1.0, 0.92, 0.65, 0.65)
				var ftw := create_tween(); ftw.tween_property(_flash_rect, "color:a", 0.0, 0.28)
	var target_a: float = BossHpBarFx.compute_target_alpha(tree, PlatformProfile.is_mobile(), _warn_mode, _highlight_t > 0.0, _panel.get_global_rect())
	_decor_host.modulate.a = BossHpBarFx.compute_decor_alpha(tree)
	if just_activated:
		if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill()
		_fade_tween = BossHpBarFx.play_entrance(self, _panel, _flash_rect, _vertical, _base_o_t, _base_o_b, target_a)
	elif DisplayServer.get_name() == "headless": _panel.modulate = Color(1.0, 1.0, 1.0, target_a)
	else: _panel.modulate = Color(1.0, 1.0, 1.0, move_toward(_panel.modulate.a, target_a, 0.08))
