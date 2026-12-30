extends RefCounted

## Android 15 (API 35) 移动端适配自动化回归测试套件（AM-1 ~ AM-9）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- AM. Android 15 移动端适配回归 ----------")
	_test_am1_config_and_export(r)
	_test_am2_platform_profile(r)
	await _test_am3_mobile_hud_layout(r)
	await _test_am4_bipolar_touch_button(r)
	await _test_am5_touch_swipe_pickups(r)
	await _test_am6_drag_to_plant_and_tap(r)
	await _test_am7_android_back_button(r)
	await _test_am8_lite_bt_and_settings(r)
	await _test_am9_map_touch_scroll(r)
	await _test_am10_main_menu_and_lock_icons(r)
	await _test_am11_widescreen_overlays(r)
	PlatformProfile.reset_override()
	MobileTouchHelper.reset_drag()
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_am1_config_and_export(r: Node) -> void:
	var pj := FileAccess.get_file_as_string("res://project.godot")
	var ep := FileAccess.get_file_as_string("res://export_presets.cfg")
	var pj_ok := ("renderer/rendering_method.mobile=\"gl_compatibility\"" in pj) \
		and ("textures/vram_compression/import_etc2_astc=true" in pj) \
		and ("window/stretch/aspect=\"expand\"" in pj) \
		and ("pointing/emulate_mouse_from_touch=true" in pj)
	var ep_ok := ("platform=\"Android\"" in ep) \
		and ("gradle_build/target_sdk=\"35\"" in ep) \
		and ("architectures/arm64-v8a=true" in ep) \
		and ("screen/edge_to_edge=true" in ep) \
		and ("texture_format/etc2_astc=true" in ep)
	_ok(r, pj_ok and ep_ok, "AM-1: project.godot 与 export_presets.cfg 满足 Android 15 (API 35) 合规配置",
		"pj=%s ep=%s" % [str(pj_ok), str(ep_ok)])


static func _test_am2_platform_profile(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(48.0, 12.0, 32.0, 24.0)
	var sm := PlatformProfile.get_safe_margins_viewport(r.get_viewport())
	var mob_ok := PlatformProfile.is_mobile() and not PlatformProfile.should_show_hotkeys() \
		and PlatformProfile.should_use_lite_bt_overlay() \
		and PlatformProfile.get_drag_finger_offset() == Vector2(0.0, -44.0) \
		and PlatformProfile.get_pickup_radius(72.0) >= 94.0 \
		and is_equal_approx(float(sm["left"]), 48.0) and is_equal_approx(float(sm["bottom"]), 24.0)
	PlatformProfile.set_mobile_preview(false)
	var desk_ok := (not PlatformProfile.is_mobile()) and PlatformProfile.should_show_hotkeys() \
		and not PlatformProfile.should_use_lite_bt_overlay() \
		and PlatformProfile.get_drag_finger_offset() == Vector2.ZERO \
		and is_equal_approx(PlatformProfile.get_pickup_radius(72.0), 72.0)
	PlatformProfile.reset_override()
	_ok(r, mob_ok and desk_ok, "AM-2: PlatformProfile 双端切换、安全区覆盖、手指偏移与拾取半径准确",
		"mob=%s desk=%s" % [str(mob_ok), str(desk_ok)])


static func _test_am3_mobile_hud_layout(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(48.0, 12.0, 32.0, 24.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4103)
	for extra_id in ["snow_pea", "repeater", "potato_mine", "squash", "cherry_bomb", "spikeweed", "tall_nut"]:
		rd.call("add_plant_card", extra_id, 1, true)
	var gm: Node = await r.call("_spawn_game")
	var ok_all := false
	var extra := ""
	if gm != null:
		var hud: HUD = gm.get("hud") as HUD
		gm.current_sun = 500
		hud._on_sun_changed(500, 0)
		await r.get_tree().process_frame
		var dock := hud.get_node_or_null("MobileSeedDock") as Control
		var cancel_btn := hud.get_node_or_null("MobileCancelBtn") as Button
		var card0: PlantCard = hud.plant_cards[0] if not hud.plant_cards.is_empty() else null
		var hk_hidden := card0 != null and card0._hotkey_label != null and not card0._hotkey_label.visible
		var dock_ok := dock != null and dock.visible and dock.position.x >= 48.0
		var card_ok := card0 != null and card0.size.x >= 72.0 and card0.size.y >= 58.0
		var vp_sz := hud.get_viewport().get_visible_rect().size if hud.get_viewport() else Vector2(1280.0, 720.0)
		var menu_ok := hud.menu_button.offset_right <= maxf(1280.0, vp_sz.x) - 32.0 + 0.5
		var meter_ok := hud.wave_meter != null and hud.wave_meter.position.y <= maxf(720.0, vp_sz.y) - 24.0 - 50.0 + 1.0
		hud.selected_slot = 0
		hud._update_card_highlights()
		var c_hidden := cancel_btn == null or (not cancel_btn.visible)
		var c_badge: Control = card0.get_node_or_null("ActiveCancelBadge") as Control if card0 != null else null
		var b_vis := c_badge != null and c_badge.visible
		if card0 != null:
			card0.pressed.emit()
		var c_cleared := hud.selected_slot == -1 and c_badge != null and (not c_badge.visible)
		ok_all = dock_ok and card_ok and hk_hidden and menu_ok and meter_ok and c_hidden and b_vis and c_cleared
		extra = "dock=%s card=%s hk=%s menu=%s meter=%s chid=%s bvis=%s cclr=%s" % [str(dock_ok), str(card_ok), str(hk_hidden), str(menu_ok), str(meter_ok), str(c_hidden), str(b_vis), str(c_cleared)]
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, ok_all, "AM-3: 移动端 PvZ2 战斗 HUD（10卡竖槽>=58px、避让安全区、隐藏热键与原位取消角标）", extra)


static func _test_am4_bipolar_touch_button(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	rd.call("start_brain_run", "bipolar", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 4104)
	var gm: Node = await r.call("_spawn_game")
	var ok_all := false
	if gm != null:
		var hud: HUD = gm.get("hud") as HUD
		var rt: BrainTraitRuntime = gm.get("brain_runtime") as BrainTraitRuntime
		await r.get_tree().process_frame
		await r.get_tree().process_frame
		var has_btn: bool = hud.tactical_bar != null and hud.tactical_bar.visible and hud.tactical_bar._slots.has("stance")
		var btn: Button = hud.tactical_bar._slots["stance"]["btn"] as Button if has_btn else null
		var vis_before := btn != null and btn.visible and rt.bipolar_stance == "blue"
		if btn != null:
			btn.pressed.emit()
		ok_all = vis_before and rt.bipolar_stance == "red"
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, ok_all, "AM-4: 双相躁郁大脑移动端显示触控切态按钮并可免键盘切换蓝/红态")


static func _test_am5_touch_swipe_pickups(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4105)
	var gm: Node = await r.call("_spawn_game")
	var ok_all := false
	var dbg := ""
	if gm != null:
		var sun := (load("res://scenes/effects/sun.tscn") as PackedScene).instantiate() as Sun
		sun.position = Vector2(500.0, 320.0); sun.sun_amount = 25; sun._hover_delay = 0.0
		var coin := GoldCoin.new()
		coin.position = Vector2(620.0, 320.0); coin.gold_amount = 8; coin._hover_delay = 0.0
		gm.add_child(sun); gm.add_child(coin)
		await r.get_tree().process_frame
		var s0: int = int(gm.current_sun)
		var g0: int = int(rd.get("gold"))
		var d1 := InputEventScreenDrag.new(); d1.position = sun.get_canvas_transform() * (sun.global_position + Vector2(40.0, 0.0))
		var d2 := InputEventScreenDrag.new(); d2.position = coin.get_canvas_transform() * (coin.global_position + Vector2(40.0, 0.0))
		sun._input(d1); coin._input(d2)
		await r.get_tree().process_frame
		ok_all = sun.collected and coin.collected and int(gm.current_sun) == s0 + 25 and int(rd.get("gold")) == g0 + 8
		dbg = "sc=%s cc=%s s=%d->%d g=%d->%d" % [str(sun.collected), str(coin.collected), s0, int(gm.current_sun), g0, int(rd.get("gold"))]
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, ok_all, "AM-5: 触控滑动（InputEventScreenDrag）可直接收取阳光与金币", dbg)


static func _test_am6_drag_to_plant_and_tap(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4106)
	var gm: Node = await r.call("_spawn_game")
	var ok_all := false
	if gm != null:
		gm.current_sun = 500
		var grid: GridManager = gm.get("grid_manager") as GridManager
		var hud: HUD = gm.get("hud") as HUD
		var pp: PlacementPreview = gm.get("placement_preview") as PlacementPreview
		await r.get_tree().process_frame
		var target_w := grid.grid_to_world(2, 2)
		var release_px := target_w - PlatformProfile.get_drag_finger_offset()
		MobileTouchHelper.begin_card_drag(0, Vector2(50.0, 200.0))
		var drag_ok := MobileTouchHelper.handle_release(gm as GameManager, release_px, Callable(pp, "_is_in_lawn"))
		var planted := grid.get_plant_at(2, 2) != null
		hud.selected_slot = 0
		MobileTouchHelper.begin_card_drag(0, Vector2(50.0, 200.0))
		var short_ignored := not MobileTouchHelper.handle_release(gm as GameManager, Vector2(55.0, 205.0), Callable(pp, "_is_in_lawn"))
		ok_all = drag_ok and planted and short_ignored and hud.selected_slot == 0
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	MobileTouchHelper.reset_drag()
	_ok(r, ok_all, "AM-6: 拖拽种植按手指上偏落子成功，短点(<28px)保留选中态")


static func _test_am7_android_back_button(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4107)
	var gm: Node = await r.call("_spawn_game")
	var ok_all := false
	if gm != null:
		var hud: HUD = gm.get("hud") as HUD
		gm.current_sun = 500
		hud._on_sun_changed(500, 0)
		await r.get_tree().process_frame
		hud.selected_slot = 0
		hud._update_card_highlights()
		hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var card_cancelled: bool = hud.selected_slot == -1
		await r.get_tree().process_frame
		hud.set_shovel_active(true)
		gm.set_shovel_mode(true)
		hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var shovel_cancelled: bool = (not bool(gm.get("is_shovel_mode"))) and (not hud.shovel_border.visible)
		ok_all = card_cancelled and shovel_cancelled
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, ok_all, "AM-7: Android 15 预测性返回键优先取消选中卡槽/铲子")


static func _test_am8_lite_bt_and_settings(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	var host := Node2D.new()
	r.get_tree().root.add_child(host)
	var ov: Dictionary = TacticalSkillHelper.build_bt_overlay(host, TacticalController.BT_SHADER_PATH)
	var lite_ok := ov.get("copy", null) == null and ov.get("mat", null) == null and (ov.get("overlay", null) is ColorRect)
	host.queue_free()
	var sm := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	r.get_tree().root.add_child(sm)
	await r.get_tree().process_frame
	sm.show_menu(true)
	var fs_row := sm.fullscreen_label.get_parent() as Control
	var settings_ok := (not sm.keybind_button.visible) and (fs_row != null and not fs_row.visible)
	sm.hide_menu()
	sm.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, lite_ok and settings_ok, "AM-8: 移动端轻量缓时覆层无 BackBufferCopy 且设置弹窗隐藏快捷键/全屏项",
		"lite=%s set=%s" % [str(lite_ok), str(settings_ok)])


static func _test_am9_map_touch_scroll(r: Node) -> void:
	var root_c := Control.new()
	root_c.size = Vector2(400.0, 200.0)
	var path_l := Control.new()
	var nodes_l := Control.new()
	root_c.add_child(path_l); root_c.add_child(nodes_l)
	r.get_tree().root.add_child(root_c)
	var scroll := MapScrollHelper.setup(root_c, path_l, nodes_l)
	MapScrollHelper.resize_canvas(root_c, Vector2(1200.0, 200.0))
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(-120.0, 0.0)
	MapScrollHelper._on_canvas_gui_input(drag, scroll)
	var scrolled_ok := scroll != null and scroll.scroll_horizontal >= 100
	root_c.queue_free()
	await r.get_tree().process_frame
	_ok(r, scrolled_ok, "AM-9: 路线图 MapScrollHelper 支持单指 InputEventScreenDrag 横向滑动")


static func _test_am10_main_menu_and_lock_icons(r: Node) -> void:
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	var stage_bg := mm.get_node_or_null("StageBackground") as TextureRect
	var cover_bg := mm.get_node_or_null("Background") as TextureRect
	var mm_vp_s := mm.get_viewport_rect().size
	var mm_off := MobileViewportHelper.compute_centered_stage_offset(mm.get_viewport(), 1280.0, 720.0)
	var mm_kb_b := mm.keybind_button.position.y + mm.keybind_button.size.y
	var mm_hp_b := mm.help_button.position.y + mm.help_button.size.y
	var mm_qt_b := mm.quit_button.position.y + mm.quit_button.size.y
	var vases_fit := (mm_kb_b - mm_off.y) <= 720.0 and (mm_hp_b - mm_off.y) <= 720.0 and (mm_qt_b - mm_off.y) <= 720.0 \
		and mm_kb_b <= maxf(720.0, mm_vp_s.y) and mm_hp_b <= maxf(720.0, mm_vp_s.y) and mm_qt_b <= maxf(720.0, mm_vp_s.y)
	var bg_ok := stage_bg != null and stage_bg.size == Vector2(1280.0, 720.0) \
		and stage_bg.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED \
		and stage_bg.anchor_right < 0.99 and cover_bg != null and cover_bg.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var off_20_9 := MobileViewportHelper.compute_centered_stage_offset(r.get_viewport(), 1280.0, 720.0, Vector2(1600.0, 720.0))
	var menu_ok := bg_ok and vases_fit and is_equal_approx(off_20_9.x, 160.0) and is_equal_approx(off_20_9.y, 0.0)
	mm.queue_free()

	var grid := GridContainer.new()
	r.get_tree().root.add_child(grid)
	var empty_sel: Array[String] = []
	SeedChooserRenderer.render_board_plants(grid, empty_sel, {"peashooter": {"plant_id": "peashooter", "star": 1}}, func(_pid: String) -> void: pass)
	await r.get_tree().process_frame
	var lock_ok := false
	var bad_sz := Vector2.ZERO
	var checked := 0
	for card in grid.get_children():
		var lic := card.get_node_or_null("LockIcon") as TextureRect
		if lic != null:
			checked += 1
			if lic.size.x > 20.0 or lic.size.y > 20.0:
				bad_sz = lic.size
	lock_ok = checked > 0 and bad_sz == Vector2.ZERO
	grid.queue_free()

	var bar_host := Control.new()
	r.get_tree().root.add_child(bar_host)
	var bar := TowerProgressBar.build_spire_progress(bar_host, {"current_act": 1, "current_layer": 1, "size": Vector2(780.0, 68.0)})
	await r.get_tree().process_frame
	var bar_locks := bar.find_children("LockIcon", "TextureRect", true, false)
	var bar_lock_ok := not bar_locks.is_empty()
	for blic_v in bar_locks:
		var blic := blic_v as TextureRect
		if blic != null and (blic.size.x > 16.0 or blic.size.y > 16.0):
			bar_lock_ok = false
	bar_host.queue_free()
	await r.get_tree().process_frame
	_ok(r, menu_ok and lock_ok and bar_lock_ok, "AM-10: 主界面宽屏不裁切底部花瓶且未解锁 LockIcon 尺寸正确",
		"menu=%s(bg=%s vf=%s off=%s kb=%.1f hp=%.1f qt=%.1f vp=%s) lock=%s(cnt=%d bad=%s) bar=%s" % [str(menu_ok), str(bg_ok), str(vases_fit), str(off_20_9), mm_kb_b, mm_hp_b, mm_qt_b, str(mm_vp_s), str(lock_ok), checked, str(bad_sz), str(bar_lock_ok)])


static func _test_am11_widescreen_overlays(r: Node) -> void:
	var host := Control.new()
	r.get_tree().root.add_child(host)
	var slip := UnlockSlipHelper.show_custom_slips(host, [{"name": "测试", "desc": "居中", "unlock_label": "ok"}])
	await r.get_tree().process_frame
	var card := slip.get("_card") as Panel if slip != null else null
	var slip_ok := card != null and is_equal_approx(card.anchor_left, 0.5) and is_equal_approx(card.anchor_right, 0.5) and is_equal_approx(card.offset_left, -280.0)
	if slip != null: slip.queue_free()

	var env := EnvironmentController.new()
	r.get_tree().root.add_child(env)
	await r.get_tree().process_frame
	var tr := env.get("_tint_rect") as ColorRect
	var br := env.get("_blackout_rect") as ColorRect
	var bm := env.get("_blackout_mat") as ShaderMaterial
	var fr := env.get("_fog_renderer") as FogRenderer
	var wr := fr.get("_wall_rect") as ColorRect if fr != null else null
	var wm := fr.get("_wall_mat") as ShaderMaterial if fr != null else null
	var env_ok := tr != null and tr.position.x <= -240.0 and (tr.position.x + tr.size.x) >= 1520.0 \
		and br != null and br.position.x <= -240.0 and (br.position.x + br.size.x) >= 1520.0 \
		and bm != null and (bm.get_shader_parameter("rect_origin") as Vector2) == br.position \
		and (bm.get_shader_parameter("canvas_size") as Vector2) == br.size
	var fog_ok := wr != null and wr.position.x <= -240.0 and (wr.position.x + wr.size.x) >= 1520.0 \
		and wm != null and (wm.get_shader_parameter("rect_origin") as Vector2) == wr.position \
		and (wm.get_shader_parameter("rect_size") as Vector2) == wr.size
	env.queue_free()

	var bt := TacticalSkillHelper.build_bt_overlay(Node2D.new(), "res://assets/shaders/bullet_time.gdshader")
	var bt_ov := bt.get("overlay") as ColorRect
	var bt_ok := bt_ov != null and bt_ov.position.x <= -240.0 and (bt_ov.position.x + bt_ov.size.x) >= 1520.0
	if bt_ov != null and bt_ov.get_parent() != null: bt_ov.get_parent().free()

	host.queue_free()
	await r.get_tree().process_frame
	_ok(r, slip_ok and env_ok and fog_ok and bt_ok, "AM-11: 宽屏解锁弹窗居中且迷雾/暗场/染色/时停遮罩无竖边裁切",
		"slip=%s env=%s fog=%s bt=%s" % [str(slip_ok), str(env_ok), str(fog_ok), str(bt_ok)])
