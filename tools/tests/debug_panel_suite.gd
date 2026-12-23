extends RefCounted
class_name DebugPanelSuite

## 调试控制台功能与零泄漏回归测试套件


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func run(r: Node) -> void:
	print("\n--- [Suite DebugPanel] 调试面板功能验收 ---")

	# 1. 自定义关卡节点构造
	var node := DebugActions.build_custom_battle_node(r.get_tree(), {
		"act": 2,
		"node_type": "conveyor",
		"terrain_preset": "pool_canal",
		"time_of_day": "night",
		"weather": "thunderstorm",
	})
	_ok(r, node != null and node.act_index == 2 and node.terrain_preset == "pool_canal" and node.time_of_day == "night" and str(node.wave_mod.get("id", "")) == "conveyor" and str(node.env_hazard.get("primary", "")) == "thunderstorm",
		"DebugPanel: 自定义关卡节点正确写入幕次/地形/时辰/天气/传送带词条")

	# 2. UI 实例化与 4 分页切换 + 清理无泄漏
	var cp := r.get_tree().root.get_node_or_null("CheatPanel")
	var ui := DebugPanelUI.new()
	ui.setup(cp)
	r.add_child(ui)
	await r.get_tree().process_frame
	ui.set_panel_open(true)
	var tabs_ok := true
	for i in range(5):
		ui.switch_tab(i)
		tabs_ok = tabs_ok and (ui.get("_tab_hosts")[i] as Control).visible
	_ok(r, ui.is_panel_open() and tabs_ok and ui.get_node_or_null("DebugToggleBtn") == null, "DebugPanel: UI 五分页（含饰品）切换正常且已移除左下角悬浮按钮")
	ui.queue_free()
	await r.get_tree().process_frame

	# 2b. SettingsMenu 侧栏包含调试按钮且点击后自动关闭设置
	var sm := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	r.add_child(sm)
	await r.get_tree().process_frame
	sm.show_menu(false)
	var dbg_btn := sm.side_buttons.get_node_or_null("DebugPanelButton") as Button
	var sm_has_dbg := dbg_btn != null
	if dbg_btn != null:
		dbg_btn.pressed.emit()
	_ok(r, sm_has_dbg and (not sm.visible), "DebugPanel: 设置菜单包含调试面板按钮且点击后关闭设置弹窗")
	sm.queue_free()
	await r.get_tree().process_frame

	# 2b2. 桌面端地图「设置」按钮打开完整 MapSettingsMenu 且含 DebugPanelButton
	PlatformProfile.reset_override()
	var ls_dbg := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	r.get_tree().root.add_child(ls_dbg)
	await r.get_tree().process_frame
	MobileUiInspectHelper.open_map_settings(ls_dbg)
	await r.get_tree().process_frame
	var map_sm_d := ls_dbg.get_node_or_null("MapSettingsMenu") as SettingsMenu
	var map_dbg_btn := map_sm_d.side_buttons.get_node_or_null("DebugPanelButton") as Button if map_sm_d != null else null
	var map_dbg_ok := map_sm_d != null and map_sm_d.visible and map_dbg_btn != null
	if map_dbg_btn != null:
		map_dbg_btn.pressed.emit()
	map_dbg_ok = map_dbg_ok and (not map_sm_d.visible)
	_ok(r, map_dbg_ok, "DebugPanel: 地图设置弹窗在桌面端也包含调试面板按钮并可打开")
	ls_dbg.queue_free()
	await r.get_tree().process_frame

	# 2c. MainMenu 三个花盆按钮对齐、互不重叠并具备高亮悬浮贴图
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.add_child(mm)
	await r.get_tree().process_frame
	var kb := mm.keybind_button; var hb := mm.help_button; var qb := mm.quit_button
	var rk := Rect2(kb.position, kb.size); var rh := Rect2(hb.position, hb.size); var rq := Rect2(qb.position, qb.size)
	var no_overlap := (not rk.intersects(rh)) and (not rh.intersects(rq)) and (not rk.intersects(rq))
	var ok_hl := true
	for btn in [kb, hb, qb]:
		var ov := btn.get_node_or_null("VaseHoverOverlay") as TextureRect
		if ov == null or ov.texture == null:
			ok_hl = false
			break
		btn.mouse_entered.emit()
		var vis_on := ov.visible
		btn.mouse_exited.emit()
		if (not vis_on) or ov.visible:
			ok_hl = false
			break
	_ok(r, no_overlap and ok_hl, "MainMenu: 选项/帮助/退出花盆按钮互不重叠且悬浮高亮贴图切换正常")
	mm.queue_free()
	await r.get_tree().process_frame

	# 2d. KeybindSettingsOverlay 三段式防穿模、一屏免滚动与静音/冲突/解绑检查
	var kb_ov := KeybindSettingsOverlay.new()
	r.add_child(kb_ov)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var kb_modal := kb_ov.find_child("SettingsModal", true, false) as PanelContainer
	var kb_audio := kb_ov.find_child("AudioPanel", true, false) as PanelContainer
	var kb_scroll := kb_ov.find_child("KeybindScroll", true, false) as ScrollContainer
	var kb_footer := kb_ov.find_child("FooterBox", true, false) as HBoxContainer
	var ra := kb_audio.get_global_rect() if kb_audio != null else Rect2()
	var rs := kb_scroll.get_global_rect() if kb_scroll != null else Rect2()
	var rf := kb_footer.get_global_rect() if kb_footer != null else Rect2()
	var no_kb_overlap := kb_audio != null and kb_scroll != null and kb_footer != null \
		and (not ra.intersects(rs)) and (not rs.intersects(rf)) and (not ra.intersects(rf)) \
		and ra.end.y <= rs.position.y + 1.0 and rs.end.y <= rf.position.y + 1.0
	var kb_btns := kb_ov.get("_action_buttons") as Dictionary
	var vbar := kb_scroll.get_v_scroll_bar() if kb_scroll != null else null
	var fits_one_screen := kb_modal != null and kb_modal.size.y <= 700.0 and (vbar == null or not vbar.visible)
	var kb_dbg_btn := kb_footer.get_node_or_null("DebugPanelButton") as Button if kb_footer != null else null
	_ok(r, no_kb_overlap and fits_one_screen and kb_btns.size() == SaveService.KEYBIND_ACTIONS.size() and kb_dbg_btn != null,
		"KeybindOverlay: 三段式零穿模、21 项键位一屏免滚动展示完整且含调试入口",
		"no_ov=%s fit=%s btns=%d dbg=%s modal=%s audio=%s scroll=%s footer=%s vbar=%s" % [
			str(no_kb_overlap), str(fits_one_screen), kb_btns.size(), str(kb_dbg_btn != null),
			str(kb_modal.size if kb_modal != null else Vector2.ZERO),
			str(ra), str(rs), str(rf), str(vbar.visible if vbar != null else false)
		])
	var mute_b := kb_ov.find_child("MuteToggleBtn", true, false) as Button
	var mute_ok := mute_b != null and mute_b.text in ["静音", "已静音"]
	if mute_b != null:
		var was_p := mute_b.button_pressed
		mute_b.button_pressed = not was_p
		var txt_toggled := mute_b.text
		mute_b.button_pressed = was_p
		mute_ok = mute_ok and (txt_toggled == ("已静音" if (not was_p) else "静音"))
	_ok(r, mute_ok, "KeybindOverlay: 置顶音频条静音胶囊状态切换正常")
	kb_ov.queue_free()
	await r.get_tree().process_frame

	# 3. 战斗中任意种植（含无视地形）、橡皮擦、任意放僵尸（含词缀/Boss）、直接过关
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 20261222)
	RunData.ensure_map_initialized()
	var gm_n: Node = await r.call("_spawn_game")
	var gm := gm_n as GameManager
	if gm != null:
		gm.lives = 10; gm.current_sun = 100
		await r.get_tree().process_frame

		# 无视地形在墓碑格强行种植物
		var grave_cell := gm.grid_manager.get_cell(2, 6)
		if grave_cell != null:
			grave_cell.set_terrain_type(TerrainRule.TerrainType.GRAVE)
		var placed := DebugActions.place_plant_at(gm, Vector2i(6, 2), "snow_pea", 3, true)
		_ok(r, placed != null and placed.star_level == 3 and grave_cell != null and grave_cell.current_plant == placed,
			"DebugPanel: 任意种植支持 3 阶且可无视墓碑地形强制种植")

		var replaced := DebugActions.place_plant_at(gm, Vector2i(6, 2), "gloom_shroom", 3, true)
		_ok(r, replaced != null and replaced.plant_data != null and replaced.plant_data.plant_id == "gloom_shroom" and grave_cell != null and grave_cell.current_plant == replaced,
			"DebugPanel: 在已有植物格覆盖种植忧郁蘑菇不触发 null queue_free 崩溃")

		var cleared := DebugActions.clear_cell_plants(gm, Vector2i(6, 2))
		_ok(r, cleared == 1 and (grave_cell == null or grave_cell.current_plant == null),
			"DebugPanel: 橡皮擦可一键清空指定格植物")

		# 任意放僵尸（词缀 + Boss）
		var wp := gm.grid_manager.grid_to_world(1, 5)
		var zs := DebugActions.spawn_zombie_at(gm, wp, 1, "cone", 2, "giant", true)
		_ok(r, zs.size() == 2 and zs[0].is_boss and zs[0].affix_id == "giant" and zs[0].row == 1,
			"DebugPanel: 可在任意位置批量放置词缀+Boss僵尸")

		# 加阳光 / 全植物入库
		DebugActions.add_sun(r.get_tree(), 1000)
		_ok(r, gm.current_sun >= 1100, "DebugPanel: 一键 +1000 阳光生效")

		# 暂停出僵尸 / 暂停关卡进度 / 僵尸定身 / 房门无敌 / 倍速
		var sp := gm.zombie_spawner
		if sp != null and cp != null:
			cp.call("set_pause_spawning", true)
			await r.get_tree().process_frame
			var q0 := sp.spawn_queue.size()
			var t0 := sp.wave_delay_timer if sp.is_waiting_for_wave else sp.spawn_timer
			for _f in range(10):
				await r.get_tree().process_frame
			var t1 := sp.wave_delay_timer if sp.is_waiting_for_wave else sp.spawn_timer
			var sp_paused_ok := sp.debug_pause_spawning and sp.spawn_queue.size() == q0 and is_equal_approx(t0, t1)

			cp.call("set_pause_progress", true)
			cp.call("set_god_mode", true)
			cp.call("set_freeze_zombies", true)
			cp.call("set_debug_time_scale", 2.0)
			await r.get_tree().process_frame
			var lives0 := gm.lives
			gm.call("_on_zombie_reached_house", null)
			var god_ok := gm.lives == lives0
			var frz_ok := is_equal_approx(zs[0].speed_factors.get_product(), 0.0) if (zs.size() > 0 and is_instance_valid(zs[0])) else false
			var spd_ok := is_equal_approx(FactorComposer.get_time_scale_product(), 2.0)
			# 清空队列与僵尸后，因 pause_progress 锁住，不得进入 WAVE_CLEAR
			sp.spawn_queue.clear()
			sp.is_spawning = false
			sp.is_waiting_for_wave = false
			DebugActions.kill_all_zombies(r.get_tree())
			await r.get_tree().process_frame
			await r.get_tree().process_frame
			var prog_locked_ok := gm.game_state == GameManager.GameState.PLAYING and (not sp.clear_emitted)
			cp.call("reset_debug_flags")
			_ok(r, sp_paused_ok and prog_locked_ok and god_ok and frz_ok and spd_ok,
				"DebugPanel: 暂停出怪/暂停进度/房门无敌/僵尸定身/倍速全部生效",
				"sp=%s pg=%s god=%s frz=%s spd=%s" % [str(sp_paused_ok), str(prog_locked_ok), str(god_ok), str(frz_ok), str(spd_ok)])

		# 一键直接过关（多小波关卡一次直接结算，即使之前开着暂停进度也可强制过关）
		if cp != null:
			cp.call("set_pause_progress", true)
			await r.get_tree().process_frame
		var win_ok := DebugActions.instant_win(r.get_tree())
		await r.get_tree().process_frame
		_ok(r, win_ok and gm.game_state == GameManager.GameState.WAVE_CLEAR,
			"DebugPanel: 一键直接过关可跳过全部小波进入胜利结算")
		if cp != null:
			cp.call("reset_debug_flags")

		await r.call("_free_game", gm)

	RunData.reset_run()
