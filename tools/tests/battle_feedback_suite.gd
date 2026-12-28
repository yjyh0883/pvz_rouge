extends RefCounted
class_name BattleFeedbackSuite


static func run(runner: Node) -> void:
	print("\n---------- 战斗提示精简、手机端吐司与暴击跳字开关测试 ----------")
	var bak_existed := FileAccess.file_exists(SaveService.SAVE_PATH)
	var bak_bytes := FileAccess.get_file_as_bytes(SaveService.SAVE_PATH) if bak_existed else PackedByteArray()
	if bak_existed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))
	PvzOptionsStyleHelper.reset_display_cache_for_test()
	BattleToastHelper.reset_throttle_for_test()
	PlatformProfile.reset_override()

	var ok: Callable = Callable(runner, "_ok")
	var tree: SceneTree = runner.get_tree()

	# 1. 默认仅显示暴击/红暴伤害数字，桌面与手机两端一致；开启后持久化
	var host := Node2D.new()
	tree.root.add_child(host)
	var def_off := not PvzOptionsStyleHelper.is_normal_damage_number_visible()
	var desk_norm := BattleToastHelper.spawn_damage_popup(host, Vector2(300, 300), 25, false, false)
	var desk_crit := BattleToastHelper.spawn_damage_popup(host, Vector2(300, 300), 25, true, false)
	var desk_super := BattleToastHelper.spawn_damage_popup(host, Vector2(300, 300), 60, true, true)
	PlatformProfile.set_mobile_preview(true)
	var mob_norm := BattleToastHelper.spawn_damage_popup(host, Vector2(300, 300), 25, false, false)
	var mob_crit := BattleToastHelper.spawn_damage_popup(host, Vector2(300, 300), 25, true, false)
	ok.call(
		def_off and desk_norm == null and mob_norm == null
		and desk_crit != null and desk_crit.text == "25!"
		and desk_super != null and desk_super.text == "超级红暴 60!"
		and mob_crit != null and mob_crit.get_theme_font_size("font_size") >= 22,
		"两端默认隐藏普通小白字，仅显示暴击/红暴伤害数字（手机端字号放大）"
	)

	PlatformProfile.reset_override()
	PvzOptionsStyleHelper.set_normal_damage_number_visible(true)
	PvzOptionsStyleHelper.reset_display_cache_for_test()
	var persisted_on := PvzOptionsStyleHelper.is_normal_damage_number_visible()
	var show_norm := BattleToastHelper.spawn_damage_popup(host, Vector2(300, 300), 25, false, false)
	ok.call(
		persisted_on and show_norm != null and show_norm.text == "25",
		"手动开启普通伤害跳字后可正常显示并持久化"
	)

	# 2. SettingsMenu 开关反映存档且可切换回仅暴击
	var sm := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	tree.root.add_child(sm)
	await tree.process_frame
	var dbtn := sm.side_buttons.get_node_or_null("DamageNumButton") as Button
	var init_btn_ok := dbtn != null and dbtn.button_pressed and dbtn.text == "伤害跳字：全部"
	if dbtn != null:
		dbtn.button_pressed = false
	await tree.process_frame
	var toggled_ok := dbtn != null and not PvzOptionsStyleHelper.is_normal_damage_number_visible() and dbtn.text == "伤害跳字：仅暴击"
	ok.call(init_btn_ok and toggled_ok, "设置菜单提供「伤害跳字」开关并实时联动存档")
	sm.queue_free()
	await tree.process_frame

	# 3. 飘字防重叠 & 手机端保底字号 >= 18
	BattleToastHelper.reset_throttle_for_test()
	PlatformProfile.set_mobile_preview(true)
	var fl1 := BattleToastHelper.spawn_floating_text(host, Vector2(400, 400), "+25☀", Color(1.0, 0.92, 0.35), 14)
	var fl2 := BattleToastHelper.spawn_floating_text(host, Vector2(400, 400), "+15G", Color(1.0, 0.88, 0.25), 14)
	ok.call(
		fl1 != null and fl2 != null
		and fl1.get_theme_font_size("font_size") >= 18
		and fl2.position.y < fl1.position.y,
		"手机端飘字保底字号>=18且近距触发自动错开防重叠"
	)
	PlatformProfile.reset_override()
	host.queue_free()
	await tree.process_frame

	# 4. 盲盒分队种植无“盲盒开启”飘字，铲除改为清晰 HUD 吐司
	RunData.start_brain_run("chaos_seed", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 20261223)
	var gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	tree.root.add_child(gm)
	await tree.process_frame
	await tree.process_frame
	gm.current_sun = 500
	var pre_labels := {}
	for ch in gm.get_children():
		if ch is Label:
			pre_labels[ch.get_instance_id()] = true
	BattlePlacementHelper.try_place_selected_at(gm, Vector2i(2, 2), 0)
	await tree.process_frame
	var saw_blindbox_open := false
	for ch in gm.get_children():
		if ch is Label and not pre_labels.has(ch.get_instance_id()) and (ch as Label).text.contains("盲盒开启"):
			saw_blindbox_open = true
	var morphed_p: Node = gm.grid_manager.get_plant_at(2, 2)
	var morph_fx_node: Node = morphed_p.get_node_or_null(BlindboxMorphFX.NODE_NAME) if morphed_p != null else null
	var morph_started: bool = morphed_p != null and morph_fx_node != null and bool(morphed_p.get_meta("blindbox_morph_playing", false))
	if morph_fx_node != null:
		for _mi in range(45):
			if not is_instance_valid(morph_fx_node): break
			morph_fx_node._process(0.03)
	var morph_finished: bool = morphed_p != null and bool(morphed_p.get_meta("blindbox_morph_done", false)) and not bool(morphed_p.get_meta("blindbox_morph_playing", false)) and (morphed_p.get("anim_sprite") == null or bool((morphed_p.get("anim_sprite") as CanvasItem).visible))
	var hud_n: HUD = gm.hud as HUD
	hud_n._toast_label.text = ""
	gm.is_shovel_mode = true
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 2))
	await tree.process_frame
	var lv1_silent: bool = hud_n != null and hud_n._toast_label != null and not (hud_n._toast_label.text in ["盲盒植物不退阳", "赌定离手"]) and not hud_n._toast_label.text.begins_with("筹码+1")
	ToolUpgradeService.set_level(RunData, "shovel", 2)
	var p2 := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	p2.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	p2.set_meta("chaos_morphed", true)
	p2.set_meta("orig_sun_cost", 100)
	gm.grid_manager.place_plant(p2, 2, 2)
	gm.add_child(p2)
	p2.current_health = maxf(1.0, p2.max_effective_health * 0.4)
	var sun_before_lv2: int = gm.current_sun
	gm.is_shovel_mode = true
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 2))
	await tree.process_frame
	var shovel_toast_ok: bool = lv1_silent and hud_n != null and hud_n._toast_label != null and hud_n._toast_label.text == "赌定离手" and gm.current_sun == sun_before_lv2
	ToolUpgradeService.set_level(RunData, "shovel", 1)
	ok.call(not saw_blindbox_open and morph_started and morph_finished and shovel_toast_ok, "盲盒分队种植播放模仿者式变身动画且无“盲盒开启”飘字，Lv.1铲静默/Lv.2铲弹“赌定离手”")

	# 5. HUD 吐司胶囊防 Tween 互杀 + 手机端安全区与大字号
	PlatformProfile.set_mobile_preview(true)
	hud_n.show_toast("第一条提示", Color(1.0, 0.9, 0.35))
	hud_n.show_toast("第二条提示", Color(1.0, 0.5, 0.4))
	await tree.process_frame
	var cap: PanelContainer = hud_n.get_node_or_null("HudToastCapsule") as PanelContainer
	var cap_lbl: Label = hud_n._toast_label
	ok.call(
		cap != null and cap.visible and cap_lbl != null and cap_lbl.text == "第二条提示"
		and cap_lbl.get_theme_font_size("font_size") >= 21 and cap.position.y < 200.0,
		"HUD 吐司胶囊连续触发不互杀，手机端位于顶部安全区且字号>=21"
	)

	# 6. LeftHintToast 无多余图鉴副标题硬编码 + 高对比配色与严格串行队列
	var lht_src := FileAccess.get_file_as_string("res://scripts/ui/left_hint_toast.gd")
	var lht_node := hud_n.left_hint_toast as LeftHintToast
	var lht_seq_ok := false
	if lht_node != null:
		lht_node._pending_queue.clear()
		lht_node._pending_queue.append({"title": "测试一", "body": "内容一", "accent": Color(1.0, 0.8, 0.42), "icon_tex": null})
		lht_node._pending_queue.append({"title": "测试二", "body": "内容二", "accent": Color(0.55, 0.9, 1.0), "icon_tex": null})
		lht_node._show_next()
		var step1_ok := lht_node.get_child_count() == 1 and lht_node.get_queued_count() == 1
		var c1 := lht_node.get_child(0) as PanelContainer if lht_node.get_child_count() > 0 else null
		var bg_ok := c1 != null and (c1.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.get_luminance() < 0.20
		lht_node.advance_current_hint_for_test()
		var step2_ok := lht_node.get_child_count() == 1 and lht_node.get_queued_count() == 0
		lht_node.advance_current_hint_for_test()
		var step3_ok := lht_node.get_child_count() == 0 and not lht_node.is_showing_hint()
		lht_seq_ok = step1_ok and bg_ok and step2_ok and step3_ok
	ok.call(
		not lht_src.contains("已录入僵尸图鉴") and not lht_src.contains("已录入天气图鉴") and lht_seq_ok
		and LeftHintToast.TOAST_TITLE_COLOR.get_luminance() > 0.78
		and LeftHintToast.TOAST_BODY_COLOR.get_luminance() > 0.88,
		"LeftHintToast 高对比深底亮字、无冗余副标题，且多条提示严格逐条串行显示"
	)

	# 7. 普通小波不再弹出“第X/N波·新威胁：XX僵尸”冗余吐司；大波仅显示原版一大波横幅
	if gm.wave_director != null:
		var wd := gm.wave_director
		var test_entries: Array = [
			{"id": "basic"}, {"id": "basic"}, {"id": "cone"}, {"id": "bucket"}, {"id": "polevault"},
			{"id": "newspaper"}, {"id": "football"}, {"id": "cone"}, {"id": "bucket"}, {"id": "basic"},
		]
		wd.begin(gm, test_entries, 5, DataRegistry.get_theme("day_frontyard"), {})
		hud_n._toast_label.text = ""
		wd.on_cleared()
		var no_sub_toast: bool = hud_n._toast_label.text == ""
		var found_major := false
		while wd.has_next():
			wd._pending = false
			wd.on_cleared()
			if wd.is_major_wave(wd.sub_index):
				found_major = hud_n.get_node_or_null("PvzWaveBanner") != null
				break
		ok.call(no_sub_toast and found_major, "普通小波不弹冗余僵尸播报吐司，大波次显示原版「一大波僵尸即将来袭！」横幅")

	gm.queue_free()
	await tree.process_frame
	PlatformProfile.reset_override()
	BattleToastHelper.reset_throttle_for_test()
	if bak_existed:
		var rf := FileAccess.open(SaveService.SAVE_PATH, FileAccess.WRITE)
		if rf != null:
			rf.store_buffer(bak_bytes)
			rf.close()
	elif FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))
	PvzOptionsStyleHelper.reset_display_cache_for_test()
	RunData.reset_run()
