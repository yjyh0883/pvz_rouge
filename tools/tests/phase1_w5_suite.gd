extends RefCounted
class_name Phase1W5Suite

## Phase 1 W5 独立回归套件：僵尸图鉴、1 页核心玩法速查卡、暂停菜单接线与轻量非法候选抽样校验


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- U. Phase 1 W5 僵尸图鉴与速查卡回归 ----------")
	var old_tel: bool = RunTelemetryService.enabled
	RunTelemetryService.enabled = false
	await _test_zombie_almanac(r)
	await _test_core_guide_and_pause_menu(r)
	await _test_illegal_candidate_sampling(r)
	RunTelemetryService.enabled = old_tel
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _test_zombie_almanac(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var all_zombies: Array = dr.call("get_all_zombies") as Array
	var ov := ZombieAlmanacOverlay.open(r, 60)
	_ok(r, ov != null, "W5 僵尸图鉴浮层可打开")
	if ov == null:
		return
	await r.get_tree().process_frame

	var all_ids := ov.get_filtered_ids()
	ov.set_filter("pansidong")
	var pansi_ids := ov.get_filtered_ids()
	ov.set_filter("aquatic")
	var aqua_ids := ov.get_filtered_ids()
	ov.set_filter("other_dlc")
	var other_ids := ov.get_filtered_ids()
	ov.set_filter("all")

	_ok(r, all_ids.size() == all_zombies.size() and all_zombies.size() >= 45, "W5 僵尸图鉴全量收录全部 %d 种僵尸" % all_zombies.size(), "实际=%d" % all_ids.size())
	_ok(r, pansi_ids.size() == 9 and aqua_ids.size() >= 6 and other_ids.size() >= 7, "W5 僵尸图鉴分类筛选数量正确", "pansi=%d aqua=%d other=%d" % [pansi_ids.size(), aqua_ids.size(), other_ids.size()])

	var portraits_ok := true
	var missing_id := ""
	for zd_v in all_zombies:
		var zd := zd_v as ZombieData
		if zd != null and ZombieVisualAssets.get_zombie_portrait(zd.zombie_id) == null:
			portraits_ok = false
			missing_id = zd.zombie_id
			break
	_ok(r, portraits_ok, "W5 全部僵尸缩略立绘加载非空", missing_id)

	ov.select_zombie("pansidong_queen")
	var q_txt := ov._detail_body.text
	ov.select_zombie("basic")
	var b_txt := ov._detail_body.text
	ov.select_zombie("rainforest_totem")
	var t_txt := ov._detail_body.text
	_ok(r, q_txt != "" and b_txt != "" and ("木制图腾" in t_txt) and not ("基础僵尸" in t_txt), "W5 僵尸图鉴选中详情切换及弱点文案正确")

	ov.queue_free()
	await r.get_tree().process_frame


static func _test_core_guide_and_pause_menu(r: Node) -> void:
	var guide := CoreGuideOverlay.open(r, 122)
	_ok(r, guide != null and guide.layer == 122 and guide.process_mode == Node.PROCESS_MODE_ALWAYS and CoreGuideOverlay.CARD_COUNT == 6, "W5 核心玩法速查卡参数与挂接正确")
	if guide != null:
		guide.queue_free()
		await r.get_tree().process_frame

	var ps := load("res://scenes/ui/pause_menu.tscn") as PackedScene
	var pm := ps.instantiate() as PauseMenu
	r.add_child(pm)
	await r.get_tree().process_frame

	var z_btn := pm.find_child("ZombieAlmanacBtn", true, false) as Button
	var g_btn := pm.find_child("CoreGuideBtn", true, false) as Button
	var kb_hdr := pm.find_child("KeybindHeader", true, false) as Label
	_ok(r, z_btn == null and g_btn == null and kb_hdr == null, "W5 暂停菜单已精简移除时停介绍与图鉴/速查按钮")

	pm.show_menu()
	var start_pos := pm.panel.position
	pm.drag_by(Vector2(140.0, -50.0))
	var moved_pos := pm.panel.position
	pm.drag_by(Vector2(9999.0, 9999.0))
	var clamped_pos := pm.panel.position
	pm.hide_menu()
	pm.show_menu()
	var reset_pos := pm.panel.position
	pm.hide_menu()
	_ok(
		r,
		pm.is_draggable and moved_pos.is_equal_approx(start_pos + Vector2(140.0, -50.0)) and clamped_pos.x <= pm.get_viewport().get_visible_rect().size.x - pm.panel.size.x + 0.1 and reset_pos.is_equal_approx(PauseMenu.DEFAULT_PANEL_POS + MobileViewportHelper.compute_centered_stage_offset(pm.get_viewport())),
		"W5 暂停弹窗支持拖动、边界夹紧与重开居中",
		"moved=%s clamped=%s reset=%s" % [str(moved_pos), str(clamped_pos), str(reset_pos)]
	)

	var ss := load("res://scenes/ui/settings_menu.tscn") as PackedScene
	var sm := ss.instantiate() as SettingsMenu
	r.add_child(sm)
	await r.get_tree().process_frame
	sm.show_menu(true)
	var battle_btns_ok := sm.restart_button.visible and sm.export_bug_button.visible and sm.quit_button.visible and sm.resume_button.text == "返回游戏"
	var sm_pos_before := sm.panel.position
	sm.show_menu(false)
	var menu_btns_ok := (not sm.restart_button.visible) and (not sm.export_bug_button.visible) and (not sm.quit_button.visible) and sm.resume_button.text == "确定"
	var orig_p_hp := PvzOptionsStyleHelper.is_plant_hp_bar_visible()
	var orig_z_hp := PvzOptionsStyleHelper.is_zombie_hp_bar_visible()
	var side_inside_ok := sm.side_buttons != null and sm.zombie_hp_button != null and sm.plant_hp_button != null and (sm.side_buttons.position.x >= sm.panel.position.x) and (sm.side_buttons.position.x + sm.side_buttons.size.x <= sm.panel.position.x + sm.panel.size.x) and (sm.side_buttons.position.y + sm.side_buttons.size.y <= sm.panel.position.y + sm.panel.size.y)
	sm.zombie_hp_button.button_pressed = false
	sm.plant_hp_button.button_pressed = false
	var off_ok := (not PvzOptionsStyleHelper.is_zombie_hp_bar_visible()) and (not PvzOptionsStyleHelper.is_plant_hp_bar_visible()) and ("关" in sm.zombie_hp_button.text) and ("关" in sm.plant_hp_button.text)
	var dummy_p := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	r.add_child(dummy_p)
	dummy_p.setup(r.get_node("/root/DataRegistry").call("get_plant", "peashooter"), 2)
	UnitLevelPlate.sync_plant_plate(dummy_p, true, true)
	var plant_bar_hidden := dummy_p.health_bar != null and not dummy_p.health_bar.visible
	var dummy_z := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	r.add_child(dummy_z)
	dummy_z.setup(r.get_node("/root/DataRegistry").call("get_zombie", "basic"))
	UnitLevelPlate.sync_zombie_plate(dummy_z, true, 100.0, 200.0)
	var zombie_bar_hidden := dummy_z.health_bar != null and not dummy_z.health_bar.visible
	sm.zombie_hp_button.button_pressed = true
	sm.plant_hp_button.button_pressed = true
	var on_ok := PvzOptionsStyleHelper.is_zombie_hp_bar_visible() and PvzOptionsStyleHelper.is_plant_hp_bar_visible() and ("开" in sm.zombie_hp_button.text) and ("开" in sm.plant_hp_button.text)
	UnitLevelPlate.sync_plant_plate(dummy_p, true, true)
	UnitLevelPlate.sync_zombie_plate(dummy_z, true, 100.0, 200.0)
	var bars_restored := (dummy_p.health_bar != null and dummy_p.health_bar.visible) and (dummy_z.health_bar != null and dummy_z.health_bar.visible)
	dummy_p.queue_free()
	dummy_z.queue_free()
	PvzOptionsStyleHelper.set_plant_hp_bar_visible(orig_p_hp, r.get_tree())
	PvzOptionsStyleHelper.set_zombie_hp_bar_visible(orig_z_hp, r.get_tree())
	sm.hide_menu()
	_ok(
		r,
		(not sm.is_draggable) and battle_btns_ok and menu_btns_ok and sm.panel.position.is_equal_approx(sm_pos_before) and sm.music_slider != null and sm.sfx_slider != null and sm.mute_check != null and sm.fullscreen_check != null,
		"W5 设置墓碑弹窗不可拖动且战斗/主菜单模式切换正常"
	)
	_ok(
		r,
		side_inside_ok and off_ok and on_ok and plant_bar_hidden and zombie_bar_hidden and bars_restored,
		"W5 设置墓碑内嵌「僵尸显血/植物显血」开关位置与实时显隐联动正常",
		"side=%s off=%s on=%s ph=%s zh=%s res=%s" % [side_inside_ok, off_ok, on_ok, plant_bar_hidden, zombie_bar_hidden, bars_restored]
	)
	sm.queue_free()

	var opened_ov := ZombieAlmanacOverlay.open(r.get_tree().root, 120)
	await r.get_tree().process_frame
	_ok(r, opened_ov != null and opened_ov.layer >= 120 and opened_ov.process_mode == Node.PROCESS_MODE_ALWAYS, "W5 僵尸图鉴独立弹窗位于高层且可暂停响应")

	if opened_ov != null:
		opened_ov.queue_free()
	pm.queue_free()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(r.get_tree())
	await r.get_tree().process_frame


static func _test_illegal_candidate_sampling(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var illegal_upgrade := 0
	var banned_pick := 0
	var scenarios := [
		{"brain": "warlord", "deck": ["peashooter", "wallnut"], "wave": 8},
		{"brain": "ocd", "deck": ["sunflower", "snow_pea"], "wave": 1},
		{"brain": "ocd", "deck": ["sunflower", "snow_pea"], "wave": 8},
		{"brain": "ocd", "deck": ["sunflower", "peashooter", "wallnut"], "wave": 15},
	]
	for si in range(scenarios.size()):
		var sc: Dictionary = scenarios[si]
		rd.call("start_brain_run", str(sc["brain"]), sc["deck"] as Array, "day_frontyard", "normal", 9950 + si)
		for sample in range(50):
			var rng := RandomNumberGenerator.new()
			rng.seed = 100000 + si * 1000 + sample
			var offers := ShopService.roll_shop_offers(int(sc["wave"]), "day_frontyard", 5, 1.0, rng)
			for off in offers:
				if str(off.get("kind", "")) == "plant":
					var pid := str(off.get("id", ""))
					var pd := dr.call("get_plant", pid) as PlantData
					if pd != null:
						if BrainTraitService.is_plant_banned(rd, pd):
							banned_pick += 1
						if not LootRarityHelper.has_upgrade_base_in_run(rd, pd):
							illegal_upgrade += 1
			var ev_pid := MapEventService.pick_allowed_plant_id(rd, ["gloom_shroom", "winter_melon", "sunflower", "peashooter"], rng)
			var epd := dr.call("get_plant", ev_pid) as PlantData
			if epd != null:
				if BrainTraitService.is_plant_banned(rd, epd):
					banned_pick += 1
				if not LootRarityHelper.has_upgrade_base_in_run(rd, epd):
					illegal_upgrade += 1
	_ok(r, illegal_upgrade == 0 and banned_pick == 0, "W5 轻量非法候选抽样 400 次零非法无底卡/零禁用", "upgrade=%d banned=%d" % [illegal_upgrade, banned_pick])
