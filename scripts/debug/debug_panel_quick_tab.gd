extends RefCounted
class_name DebugPanelQuickTab

## 调试面板「⚡快捷」分页构建器（4 语义色 / 状态灯 2×4 开关区 / 高频节拍条 / 场景降级 / 即时气象）


static func _style_toggle(btn: Button, active: bool, active_col: Color) -> void:
	DebugThemeHelper.style_toggle(btn, active, active_col)


static func _notify_ui(cp: Node, msg: String) -> void:
	var ui_n: Variant = cp.get("ui") if cp != null else null
	if ui_n is Node and is_instance_valid(ui_n) and (ui_n as Node).has_method("notify_action"):
		(ui_n as Node).call("notify_action", msg)


static func build(host: Control, cp: Node) -> Callable:
	var syncing := [false]
	var notify := func(msg: String) -> void: _notify_ui(cp, msg)
	var combat_only: Array[Control] = []

	# 非战斗场景警示条 + 一键进沙盒战
	var warn_bar := PanelContainer.new()
	warn_bar.add_theme_stylebox_override("panel", DebugThemeHelper.make_flat_box(Color(0.24, 0.18, 0.08, 0.92), DebugThemeHelper.COL_AMBER, 1, 4, 6.0, 3.0))
	var wh := HBoxContainer.new(); wh.add_theme_constant_override("separation", 6)
	var wlbl := DebugThemeHelper.make_label("当前非战斗场景，战斗指令已置灰", DebugThemeHelper.COL_AMBER, 10)
	wlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wlbl.clip_text = true
	wh.add_child(wlbl)
	var enter_sb := DebugThemeHelper.make_flat_btn("⚡ 进沙盒战", DebugThemeHelper.COL_ACTIVE_OK, func() -> void:
		cp.call("toggle_sandbox_mode", true)
		DebugActions.jump_to_custom_battle(cp.get_tree(), {"act": 1, "node_type": "battle", "terrain_preset": "standard", "time_of_day": "day", "weather": "clear"})
	, 22.0, 10)
	enter_sb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	wh.add_child(enter_sb)
	warn_bar.add_child(wh)
	host.add_child(warn_bar)

	# 1. 顶部高频节拍条（1 行）
	var tempo_card := DebugThemeHelper.make_card()
	var tempo := HBoxContainer.new(); tempo.add_theme_constant_override("separation", 3)
	tempo_card.add_child(tempo)
	var spd_btns: Dictionary = {}
	for mult in [0.5, 1.0, 2.0, 4.0]:
		var m_val: float = float(mult)
		var lbl := "%.1f×" % m_val if m_val < 1.0 else "%d×" % int(m_val)
		var sb := DebugThemeHelper.make_flat_btn(lbl, DebugThemeHelper.COL_NEUTRAL, func() -> void:
			cp.call("set_debug_time_scale", m_val)
			notify.call("倍速 -> %s" % lbl)
		, 24.0, 10)
		sb.custom_minimum_size = Vector2(34.0, 24.0)
		tempo.add_child(sb)
		spd_btns[m_val] = sb
	var sep := VSeparator.new(); sep.custom_minimum_size = Vector2(2.0, 16.0); tempo.add_child(sep)
	var next_btn := DebugThemeHelper.make_flat_btn("⏭ 下波 F4", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		cp.call("skip_sub_wave"); notify.call("已跳过当前小波")
	, 24.0, 10)
	var kill_btn := DebugThemeHelper.make_flat_btn("💀 清场 F2", DebugThemeHelper.COL_DANGER, func() -> void:
		cp.call("kill_all_zombies"); notify.call("已清空场上僵尸")
	, 24.0, 10)
	tempo.add_child(next_btn); tempo.add_child(kill_btn)
	combat_only.append(next_btn); combat_only.append(kill_btn)
	host.add_child(tempo_card)

	# 2. 持续状态开关区（紧凑 2×4 状态灯网格 + 内嵌 [全关 (N)]）
	var sw_card := DebugThemeHelper.make_card()
	var sw_v := VBoxContainer.new(); sw_v.add_theme_constant_override("separation", 4)
	sw_card.add_child(sw_v)
	var sw_hdr := HBoxContainer.new(); sw_hdr.add_theme_constant_override("separation", 4)
	sw_hdr.add_child(DebugThemeHelper.make_label("持续开关（点击切换状态灯）", DebugThemeHelper.TXT_MUTED, 10))
	var spc := Control.new(); spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sw_hdr.add_child(spc)
	var reset_btn := DebugThemeHelper.make_flat_btn("全关 (0)", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		cp.call("reset_debug_flags"); notify.call("已复位全部开关")
	, 19.0, 10)
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sw_hdr.add_child(reset_btn)
	sw_v.add_child(sw_hdr)

	var sw_grid := GridContainer.new(); sw_grid.columns = 2
	sw_grid.add_theme_constant_override("h_separation", 4)
	sw_grid.add_theme_constant_override("v_separation", 3)
	sw_v.add_child(sw_grid)

	var make_sw := func(title: String, col: Color, cb: Callable, tip: String = "") -> Button:
		var b := DebugThemeHelper.make_toggle_btn(title, col, func(v: bool) -> void:
			if not bool(syncing[0]): cb.call(v)
		, 24.0)
		if tip != "": b.tooltip_text = tip
		sw_grid.add_child(b)
		return b

	var sandbox_btn: Button = make_sw.call("沙盒模式", DebugThemeHelper.COL_ACTIVE_OK, func(v: bool) -> void:
		cp.call("toggle_sandbox_mode", v); notify.call("沙盒模式 %s" % ("开启" if v else "关闭"))
	, "一键开启/关闭：停刷怪 + 停进度 + 房门无敌")
	var god_btn: Button = make_sw.call("房门无敌", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void:
		cp.call("set_god_mode", v)
	, "开启后僵尸进屋不扣血量（仍正常移除并推进清场，也不播放进屋警报音）")
	var frz_z_btn: Button = make_sw.call("僵尸定身", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void: cp.call("set_freeze_zombies", v))
	var cd_btn: Button = make_sw.call("无冷却", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void: cp.set("no_cooldown", v); cp.call("_notify_ui_sync"))
	var sun_btn: Button = make_sw.call("无限阳光", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void: cp.call("set_infinite_sun", v))
	var pause_sp_btn: Button = make_sw.call("停刷怪 F3", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void: cp.call("set_pause_spawning", v))
	var pause_pg_btn: Button = make_sw.call("停进度 F5", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void: cp.call("set_pause_progress", v))
	var auto_sun_btn: Button = make_sw.call("自动拾阳", DebugThemeHelper.COL_ACTIVE, func(v: bool) -> void: cp.call("set_auto_collect_sun", v))
	host.add_child(sw_card)

	# 3. 即时资源与战局指令（2 行）
	var act_card := DebugThemeHelper.make_card()
	var act_v := VBoxContainer.new(); act_v.add_theme_constant_override("separation", 4)
	act_card.add_child(act_v)
	var r_res := HBoxContainer.new(); r_res.add_theme_constant_override("separation", 4)
	var b_sun := DebugThemeHelper.make_flat_btn("+1000☀", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		if DebugActions.add_sun(cp.get_tree(), 1000): notify.call("+1000☀ 已发放")
	, 24.0, 10)
	var b_gold := DebugThemeHelper.make_flat_btn("+500G", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		if DebugActions.add_gold(cp.get_tree(), 500): notify.call("+500G 已发放")
	, 24.0, 10)
	var b_heal := DebugThemeHelper.make_flat_btn("满血修车", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		if DebugActions.heal_full(cp.get_tree()): notify.call("已回满生命并修复小推车")
	, 24.0, 10)
	var b_deck := DebugThemeHelper.make_flat_btn("12槽全植", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		var n := DebugActions.unlock_all_plants_to_deck(cp.get_tree())
		notify.call("已解锁全部 %d 种植物" % n)
	, 24.0, 10)
	r_res.add_child(b_sun); r_res.add_child(b_gold); r_res.add_child(b_heal); r_res.add_child(b_deck)
	act_v.add_child(r_res)

	var r_war := HBoxContainer.new(); r_war.add_theme_constant_override("separation", 4)
	var b_win := DebugThemeHelper.make_flat_btn("🏆 一键过关", DebugThemeHelper.COL_DANGER, func() -> void:
		cp.call("instant_win"); notify.call("已触发直接过关")
	, 25.0, 11)
	var b_rel := DebugThemeHelper.make_flat_btn("🔄 重载场景 [F6]", DebugThemeHelper.COL_DANGER, func() -> void:
		cp.call("_reload_scene")
	, 25.0, 11)
	r_war.add_child(b_win); r_war.add_child(b_rel)
	act_v.add_child(r_war)
	for bc in [b_sun, b_heal, b_win]: combat_only.append(bc)
	host.add_child(act_card)

	# 4. 即时气象与时间（下拉选中即生效）
	var env_ctx := DebugPanelEnvSection.build(host, cp, syncing, notify)
	var env_sync: Callable = env_ctx["sync"] as Callable

	var sync_fn := func() -> void:
		if not is_instance_valid(host) or cp == null:
			return
		syncing[0] = true
		var in_combat := DebugActions.get_game_manager(cp.get_tree()) != null
		warn_bar.visible = not in_combat
		for c in combat_only:
			if is_instance_valid(c) and c is BaseButton:
				(c as BaseButton).disabled = not in_combat
		var psp := bool(cp.get("pause_spawning"))
		var ppg := bool(cp.get("pause_progress"))
		var fz := bool(cp.get("freeze_zombies"))
		var gm_on := bool(cp.get("god_mode"))
		var inf_s := bool(cp.get("infinite_sun"))
		var ncd := bool(cp.get("no_cooldown"))
		var asun := bool(cp.get("auto_collect_sun"))
		var sb_on := psp and ppg and gm_on
		var cur_spd := float(cp.get("debug_time_scale"))
		for pair in [
			[sandbox_btn, sb_on, DebugThemeHelper.COL_ACTIVE_OK],
			[god_btn, gm_on, DebugThemeHelper.COL_ACTIVE],
			[frz_z_btn, fz, DebugThemeHelper.COL_ACTIVE],
			[cd_btn, ncd, DebugThemeHelper.COL_ACTIVE],
			[sun_btn, inf_s, DebugThemeHelper.COL_ACTIVE],
			[pause_sp_btn, psp, DebugThemeHelper.COL_ACTIVE],
			[pause_pg_btn, ppg, DebugThemeHelper.COL_ACTIVE],
			[auto_sun_btn, asun, DebugThemeHelper.COL_ACTIVE],
		]:
			var b := pair[0] as Button
			var on := bool(pair[1])
			if is_instance_valid(b):
				b.button_pressed = on
				DebugThemeHelper.style_toggle(b, on, pair[2] as Color)
		for mk_v in spd_btns:
			var is_cur := is_equal_approx(cur_spd, float(mk_v))
			DebugThemeHelper.style_button(spd_btns[mk_v] as Button, DebugThemeHelper.COL_ACTIVE if is_cur else DebugThemeHelper.COL_NEUTRAL, DebugThemeHelper.TXT_ON if is_cur else DebugThemeHelper.TXT_MAIN)
		var active_n := int(cp.call("get_active_toggle_count")) if cp.has_method("get_active_toggle_count") else 0
		reset_btn.text = "全关 (%d)" % active_n
		DebugThemeHelper.style_button(reset_btn, DebugThemeHelper.COL_DANGER.darkened(0.18) if active_n > 0 else DebugThemeHelper.COL_NEUTRAL, DebugThemeHelper.TXT_ON if active_n > 0 else DebugThemeHelper.TXT_MUTED)
		env_sync.call(in_combat)
		syncing[0] = false
	sync_fn.call()
	return sync_fn


static func format_live_status(cp: Node) -> String:
	if cp == null:
		return ""
	var fps := Engine.get_frames_per_second()
	var rd: Node = cp.get_tree().root.get_node_or_null("RunData") if cp.get_tree() != null else null
	var seed_hex: String = "#%X" % (absi(int(rd.get("run_seed"))) & 0xFFFF) if (rd != null and rd.get("run_seed") != null) else "#----"
	var gm: GameManager = DebugActions.get_game_manager(cp.get_tree())
	var act_n: int = int(cp.call("get_active_toggle_count")) if cp.has_method("get_active_toggle_count") else 0
	var sw_tag: String = (" | ●%d" % act_n) if act_n > 0 else ""
	if gm == null:
		var sc_name: String = str(cp.get_tree().current_scene.name) if (cp.get_tree() != null and cp.get_tree().current_scene != null) else "菜单"
		return "FPS:%d | %s | 波:-/- | 怪:0 | %s%s" % [fps, sc_name, seed_hex, sw_tag]
	var wave_cur := (gm.wave_director.sub_index + 1) if gm.wave_director != null else 1
	var wave_tot := maxi(1, gm.wave_director.total_waves) if gm.wave_director != null else 1
	var alive := ZombieSpatialCache.count_alive(cp.get_tree())
	return "FPS:%d | 战斗 | 波:%d/%d | 怪:%d | %s%s" % [fps, wave_cur, wave_tot, alive, seed_hex, sw_tag]
