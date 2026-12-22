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
	gm.is_shovel_mode = true
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 2))
	await tree.process_frame
	var hud_n: HUD = gm.hud as HUD
	var shovel_toast_ok: bool = hud_n != null and hud_n._toast_label != null and hud_n._toast_label.text == "盲盒植物不退阳"
	ok.call(not saw_blindbox_open and shovel_toast_ok, "盲盒分队种植已移除“盲盒开启”飘字，铲除改走清晰HUD吐司")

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

	# 6. LeftHintToast 无多余图鉴副标题硬编码
	var lht_src := FileAccess.get_file_as_string("res://scripts/ui/left_hint_toast.gd")
	ok.call(
		not lht_src.contains("已录入僵尸图鉴") and not lht_src.contains("已录入天气图鉴"),
		"LeftHintToast 已移除 11px 冗余“已录入XX图鉴”副标题"
	)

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
