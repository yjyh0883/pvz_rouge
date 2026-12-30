extends RefCounted

## Android 15 (API 35) 植物模式全链路适配回归测试套件（AM-10 ~ AM-16）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- AM2. Android 15 植物模式全链路适配 ----------")
	await _test_am10_main_menu_izombie_closed(r)
	await _test_am11_wide_coords_conveyor_pause(r)
	_test_am12_wide_centering_and_anchors(r)
	await _test_am13_global_back_routing(r)
	await _test_am14_hero_tap_inspect_confirm(r)
	await _test_am15_shop_detail_and_map_settings(r)
	_test_am16_export_and_build_script(r)
	_test_am17_display_adapt_service(r)
	await _test_am18_margins_and_hud_scale(r)
	await _test_am19_display_adapt_overlay(r)
	await _test_am20_pvz2_mobile_layout(r)
	await _test_am21_touch_release_back_and_hover(r)
	await _test_am22_mobile_font_and_split_layout(r)
	await _test_am24_mobile_difficulty_overlay(r)
	await _test_am25_battle_extension(r)
	await _test_am26_touch_scroll_separation(r)
	await preload("res://tools/tests/mobile_rail_gesture_suite.gd").run(r)
	await preload("res://tools/tests/mobile_reading_suite.gd").run(r)
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	PlatformProfile.reset_override()
	MobileTouchHelper.reset_drag()
	MobileViewportHelper.reset_back_state()
	FactorComposer.clear_all_pause_factors(r.get_tree())
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_am10_main_menu_izombie_closed(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	var iz_btn := mm._izombie_slab_btn
	var log_btn := mm.get_node_or_null("OpenTelemetryButton") as Control
	# Each baked-in flower vase is the real tap target, with no second button row.
	var vases_ok := mm.get_node_or_null("MobileMenuActions") == null
	var background := mm.get_node("StageBackground") as Control
	for vase: Button in [mm.keybind_button, mm.help_button, mm.quit_button]:
		var hover := vase.get_node_or_null("VaseHoverOverlay") as TextureRect
		vases_ok = vases_ok and vase.get_parent() == mm and vase.text.is_empty() and vase.pressed.get_connections().size() == 1 and hover != null
		vases_ok = vases_ok and background.get_global_rect().encloses(vase.get_global_rect()) and vase.size.x >= 88.0 and vase.size.y >= 88.0
		if hover != null:
			vase.button_down.emit()
			vases_ok = vases_ok and hover.visible
			vase.button_up.emit()
			vases_ok = vases_ok and not hover.visible
	mm.keybind_button.pressed.emit()
	await r.get_tree().process_frame
	vases_ok = vases_ok and mm._settings_menu != null and mm._settings_menu.visible
	if mm._settings_menu != null:
		mm._settings_menu.hide_menu()
	mm.help_button.pressed.emit()
	await r.get_tree().process_frame
	var guide_count := 0
	for child in mm.get_children():
		if child is CoreGuideOverlay:
			guide_count += 1
			child.queue_free()
	vases_ok = vases_ok and guide_count == 1
	mm._refresh_save_state()
	mm._refresh_save_state()
	await r.get_tree().process_frame
	var lock := iz_btn.get_node_or_null("LockIcon") as TextureRect
	var carved := iz_btn.get_node_or_null("CarvedLabel") as Label
	var locks_ok := iz_btn.disabled and iz_btn.tooltip_text.is_empty() and lock != null and carved != null
	if locks_ok:
		var delta := lock.position + lock.size * 0.5 - carved.position - carved.size * 0.5
		var cross := absf(delta.rotated(-carved.rotation).y)
		locks_ok = lock.size.x >= 44.0 and cross < 3.0 and iz_btn.find_children("LockIcon", "TextureRect", false, false).size() == 1 and iz_btn.find_children("CarvedLabel", "Label", false, false).size() == 1
	_ok(r, vases_ok, "Mobile menu uses the three original flower vase tap targets and opens single overlays")
	_ok(r, locks_ok, "Mobile locked mode shows one large aligned lock and no unavailable tooltip")
	var ov_mob := RunHistoryOverlay.open(mm)
	await r.get_tree().process_frame
	var dir_mob := ov_mob.find_child("OpenDirButton", true, false) as Control
	var mob_ok := iz_btn != null and iz_btn.disabled and (log_btn != null and log_btn.visible) and (dir_mob == null or not dir_mob.visible)
	ov_mob.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.set_mobile_preview(false)
	mm._refresh_save_state()
	var ov_desk := RunHistoryOverlay.open(mm)
	await r.get_tree().process_frame
	var dir_desk := ov_desk.find_child("OpenDirButton", true, false) as Control
	var desk_ok := iz_btn != null and (not iz_btn.disabled) and (log_btn != null and log_btn.visible) and (dir_desk != null and dir_desk.visible)
	ov_desk.queue_free()
	mm.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, mob_ok and desk_ok, "AM-10: 主菜单移动端暂闭「我是僵尸」；对局记录双端开放且移动端隐藏日志目录按钮",
		"mob=%s desk=%s" % [str(mob_ok), str(desk_ok)])


static func _test_am11_wide_coords_conveyor_pause(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(48.0, 10.0, 24.0, 20.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4111)
	var gm := await r.call("_spawn_game") as GameManager
	var ok_all := false
	var dbg := ""
	if gm != null:
		gm.current_sun = 500
		await r.get_tree().process_frame
		var pp := gm.placement_preview
		# Simulate 20:9 wide camera mismatch: viewport pos barely moved (<28px), world pos shifted by 160px
		MobileTouchHelper.begin_card_drag(0, Vector2(60.0, 200.0))
		var short_blocked := not MobileTouchHelper.handle_release(gm, Vector2(460.0, 360.0), Callable(pp, "_is_in_lawn"), Vector2(68.0, 206.0))
		# Long viewport drag plants cleanly
		var target_w := gm.grid_manager.grid_to_world(2, 3)
		var release_w := target_w - PlatformProfile.get_drag_finger_offset()
		MobileTouchHelper.begin_card_drag(0, Vector2(60.0, 200.0))
		var long_ok := MobileTouchHelper.handle_release(gm, release_w, Callable(pp, "_is_in_lawn"), Vector2(460.0, 360.0))
		var planted := gm.grid_manager.get_plant_at(2, 3) != null
		var hud := gm.hud as HUD
		HudLayoutHelper.apply_top_bar_layout(hud)
		var conv_ok := hud.conveyor_bar == null or hud.conveyor_bar.position.x >= 56.0
		gm.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await r.get_tree().process_frame
		var paused_ok := hud.pause_menu != null and hud.pause_menu.visible
		if hud.pause_menu != null and hud.pause_menu.visible:
			hud.pause_menu.hide_menu()
		ok_all = short_blocked and long_ok and planted and conv_ok and paused_ok
		dbg = "short=%s long=%s planted=%s conv=%s pause=%s" % [str(short_blocked), str(long_ok), str(planted), str(conv_ok), str(paused_ok)]
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()

	MobileTouchHelper.reset_drag()
	FactorComposer.clear_all_pause_factors(r.get_tree())
	_ok(r, ok_all, "AM-11: 20:9 宽屏视口拖拽防误触、传送带避让安全区与切后台自动暂停正常", dbg)


static func _test_am12_wide_centering_and_anchors(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	var off_std := MobileViewportHelper.compute_centered_stage_offset(r.get_viewport(), 1280.0, 720.0, Vector2(1280.0, 720.0))
	PlatformProfile.set_safe_margins_override(48.0, 0.0, 24.0, 0.0)
	var off_wide := MobileViewportHelper.compute_centered_stage_offset(r.get_viewport(), 1280.0, 720.0, Vector2(1600.0, 720.0))
	var off_ok := (off_std == Vector2.ZERO) and is_equal_approx(off_wide.x, 172.0) and is_equal_approx(off_wide.y, 0.0)
	var scenes := [
		"res://scenes/hero_select.tscn",
		"res://scenes/level_select.tscn",
		"res://scenes/ui/shop_ui.tscn",
		"res://scenes/ui/game_over.tscn",
		"res://scenes/ui/reward_select.tscn",
		"res://scenes/ui/pause_menu.tscn",
		"res://scenes/ui/settings_menu.tscn",
	]
	var bad: Array[String] = []
	for sp in scenes:
		var txt := FileAccess.get_file_as_string(sp)
		if not ("anchor_right = 1.0" in txt and "anchor_bottom = 1.0" in txt):
			bad.append(sp)
		elif "offset_right = 1280.0" in txt and ("[node name=\"Background\"" in txt):
			bad.append(sp + ":1280")
	PlatformProfile.reset_override()
	_ok(r, off_ok and bad.is_empty(), "AM-12: 宽屏安全区居中偏移计算准确且 7 个 UI 场景背景全屏锚定",
		"std=%s wide=%s bad=%s" % [str(off_std), str(off_wide), str(bad)])


static func _test_am13_global_back_routing(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	MobileViewportHelper.reset_back_state()
	MobileViewportHelper.ensure_android_back_policy(r.get_tree())
	var policy_ok := not r.get_tree().quit_on_go_back

	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	hs.set_step(2)
	hs.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var hs_ok := hs.current_step == 1
	hs.queue_free()

	var pa := PlantAlmanacOverlay.new()
	r.get_tree().root.add_child(pa)
	await r.get_tree().process_frame
	pa.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var pa_ok := pa.is_queued_for_deletion()

	var sm := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	r.get_tree().root.add_child(sm)
	await r.get_tree().process_frame
	sm.show_menu(false)
	sm.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var sm_ok := not sm.visible
	sm.queue_free()

	var sc := SeedChooserOverlay.new()
	r.get_tree().root.add_child(sc)
	await r.get_tree().process_frame
	sc.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var sc_ok := sc.is_queued_for_deletion()

	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	mm.set_meta("_test_block_quit", true)
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	MobileViewportHelper.handle_main_menu_back(mm, 1000)
	var first_no_quit := not bool(mm.get_meta("_test_quit_requested", false))
	await r.get_tree().process_frame
	MobileViewportHelper.handle_main_menu_back(mm, 2500)
	var second_quit := bool(mm.get_meta("_test_quit_requested", false))
	mm.queue_free()
	await r.get_tree().process_frame

	PlatformProfile.reset_override()
	MobileViewportHelper.reset_back_state()
	_ok(r, policy_ok and hs_ok and pa_ok and sm_ok and sc_ok and first_no_quit and second_quit,
		"AM-13: 全局返回手势路由（quit_on_go_back=false、选卡回退、弹窗关闭、主菜单双击退出）",
		"pol=%s hs=%s pa=%s sm=%s sc=%s mm1=%s mm2=%s" % [str(policy_ok), str(hs_ok), str(pa_ok), str(sm_ok), str(sc_ok), str(first_no_quit), str(second_quit)])


static func _test_am14_hero_tap_inspect_confirm(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	hs.set_step(2)
	await r.get_tree().process_frame
	var sc_initial := hs._pool_grid.get_parent() as ScrollContainer
	var filter_count := 0
	for child in hs._rarity_bar.get_children():
		if child is Button: filter_count += 1
	var summary_buttons := 0
	var budget_inside := true
	for child in hs._step2_bar.get_children():
		if child is Button: summary_buttons += 1
		if child is Control: budget_inside = budget_inside and hs._step2_bar.get_global_rect().encloses(child.get_global_rect())
	var seed_btn := hs.get_node_or_null("SeedToggleButton") as Control
	var seed_hidden := seed_btn == null or not seed_btn.visible
	var flush_bottom := is_equal_approx(hs._pool_panel.position.y + hs._pool_panel.size.y, hs.start_run_button.position.y + hs.start_run_button.size.y)
	var pool_ok := not hs.draft_mode and hs._pool_grid.get_child_count() >= 35 and filter_count == 5 and summary_buttons == 0
	var aligned := is_equal_approx(hs.start_run_button.position.x, hs._almanac_panel.position.x) and is_equal_approx(hs.start_run_button.size.x, hs._almanac_panel.size.x)
	var separated := sc_initial.position.y >= hs._rarity_bar.position.y + hs._rarity_bar.size.y + 4
	_ok(r, pool_ok and aligned and separated and budget_inside and seed_hidden and flush_bottom,
		"AM-14c: simplified mobile full pool, five filters, no shortcut rows, hidden seed btn, aligned & flush bottom",
		"pool=%s al=%s sep=%s bud=%s seed=%s fl=%s" % [str(pool_ok), str(aligned), str(separated), str(budget_inside), str(seed_hidden), str(flush_bottom)])
	hs.set_draft_mode(false)
	hs.selected_plants = []
	hs._preview_plant_id = ""
	hs.set_step(2)
	hs._on_add_plant("peashooter")
	var first_preview_only := hs.selected_plants.is_empty() and hs._preview_plant_id == "peashooter"
	hs._on_add_plant("peashooter")
	var repeat_preview := hs.selected_plants.is_empty()
	var confirm_btn := hs._almanac_panel.get_node_or_null("MobileAddConfirmBtn") as Button
	var has_confirm := confirm_btn != null
	if confirm_btn != null:
		confirm_btn.pressed.emit()
	var added_by_confirm := ("peashooter" in hs.selected_plants)
	# Exercise the real controller over card geometry. Returning to the starting position must not select.
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var controller := hs.get_node("StarterPoolGesture") as StarterPoolGestureController
	var sc := hs._pool_grid.get_parent() as ScrollContainer
	var pos := sc.get_global_rect().position + Vector2(25, 25)
	var before_pick := hs.selected_plants.duplicate()
	var before_preview := hs._preview_plant_id
	controller._begin(0, pos)
	controller._move(0, pos - Vector2(0, 160))
	var moved := sc.scroll_vertical > 0
	controller._move(0, pos)
	controller._end(0, pos)
	controller.cancel()
	var no_false_tap := hs.selected_plants == before_pick and hs._preview_plant_id == before_preview
	controller._begin(0, pos)
	controller._move(0, pos - Vector2(0, 150))
	controller._end(0, pos - Vector2(0, 150))
	controller.cancel()
	var saved_scroll := sc.scroll_vertical
	hs._on_add_plant("sunflower")
	var sun_confirm := hs._almanac_panel.get_node_or_null("MobileAddConfirmBtn") as Button
	var boundary_ok := false
	if sun_confirm != null:
		await r.get_tree().process_frame
		var add_pos := sun_confirm.get_global_rect().get_center()
		var count := [0]
		sun_confirm.pressed.connect(func(): count[0] += 1)
		var vp := hs.get_viewport()
		_push_starter_touch(vp, 0, pos, true)
		_push_starter_drag(vp, 0, pos - Vector2(0, 70))
		_push_starter_touch(vp, 1, add_pos, true)
		var owns_second := controller._ignored_contacts.has(1)
		_push_starter_mouse(vp, add_pos, true)
		_push_starter_drag(vp, 1, add_pos + Vector2(0, 2))
		_push_starter_drag(vp, 0, add_pos)
		_push_starter_touch(vp, 0, add_pos, false)
		var no_inertia := controller._inertia_left == 0.0 and controller._ignored_contacts.has(1)
		_push_starter_touch(vp, 1, add_pos, false)
		_push_starter_mouse(vp, add_pos, false)
		_push_starter_touch(vp, 0, pos, true)
		_push_starter_drag(vp, 0, add_pos)
		_push_starter_touch(vp, 1, add_pos, true)
		_push_starter_touch(vp, 0, add_pos, false, true)
		_push_starter_touch(vp, 1, add_pos, false)
		var no_buy: bool = not ("sunflower" in hs.selected_plants) and count[0] == 0
		# Restore a non-zero offset before testing the intentional purchase.
		sc.scroll_vertical = saved_scroll
		# Godot's Android GUI receives an emulated mouse click for the next clean touch.
		_push_starter_touch(vp, 0, add_pos, true)
		_push_starter_mouse(vp, add_pos, true)
		_push_starter_touch(vp, 0, add_pos, false)
		_push_starter_mouse(vp, add_pos, false)
		boundary_ok = owns_second and no_inertia and no_buy and controller._ignored_contacts.is_empty() and count[0] == 1 and "sunflower" in hs.selected_plants
	_ok(r, boundary_ok, "AM-14b: multitouch/cancel/over-button release cannot buy; next clean confirm buys once")
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var scroll_preserved := sc.scroll_vertical == saved_scroll and saved_scroll > 0
	hs._on_pick_rarity_filter("common")
	await r.get_tree().process_frame
	var filter_top := sc.scroll_vertical == 0

	PlatformProfile.set_mobile_preview(false)
	hs.selected_plants = []
	hs._preview_plant_id = ""
	hs._on_add_plant("sunflower")
	var desk_instant := ("sunflower" in hs.selected_plants)
	hs.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, first_preview_only and repeat_preview and has_confirm and added_by_confirm and desk_instant and moved and no_false_tap and scroll_preserved and filter_top,
		"AM-14: 选卡 Step 2 移动端单击看图鉴+确认加入，桌面端保持单击直入槽",
		"prev=%s btn=%s add=%s desk=%s" % [str(first_preview_only), str(has_confirm), str(added_by_confirm), str(desk_instant)])


static func _push_starter_touch(vp: Viewport, index: int, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	ev.canceled = canceled
	vp.push_input(ev, true)


static func _push_starter_drag(vp: Viewport, index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	vp.push_input(ev, true)


static func _push_starter_mouse(vp: Viewport, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = -1
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.global_position = pos
	ev.pressed = pressed
	vp.push_input(ev, true)


static func _test_am15_shop_detail_and_map_settings(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4115)
	rd.call("ensure_map_initialized")
	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	r.get_tree().root.add_child(shop)
	await r.get_tree().process_frame
	var card0 := shop.offers_container.get_child(0) as Panel if shop.offers_container.get_child_count() > 0 else null
	var spot := card0.get_node_or_null("MobileInspectHotspot") as Button if card0 != null else null
	var spot_ok := spot != null
	if spot != null:
		spot.pressed.emit()
	await r.get_tree().process_frame
	var det := shop.get_node_or_null("ShopOfferDetailOverlay") as Control
	var det_open := det != null and det.visible
	shop.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await r.get_tree().process_frame
	var det_closed := shop.get_node_or_null("ShopOfferDetailOverlay") == null
	shop.queue_free()

	var ls := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	r.get_tree().root.add_child(ls)
	await r.get_tree().process_frame
	MobileUiInspectHelper.open_map_settings(ls)
	await r.get_tree().process_frame
	var map_sm := ls.get_node_or_null("MapSettingsMenu") as SettingsMenu
	var map_ok := map_sm != null and map_sm.visible
	ls.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, spot_ok and det_open and det_closed and map_ok,
		"AM-15: 商店移动端支持点击详情弹层及返回关闭，路线图设置打开移动端设置弹窗",
		"spot=%s open=%s closed=%s map=%s" % [str(spot_ok), str(det_open), str(det_closed), str(map_ok)])


static func _test_am16_export_and_build_script(r: Node) -> void:
	var ep := FileAccess.get_file_as_string("res://export_presets.cfg")
	var bs := FileAccess.get_file_as_string("res://tools/build_release.ps1")
	var ep_ok := ("[preset.1]" in ep) and ("gradle_build/target_sdk=\"35\"" in ep) and ("architectures/arm64-v8a=true" in ep) and ("screen/edge_to_edge=true" in ep) and ("texture_format/etc2_astc=true" in ep)
	var bs_ok := ("[preset.1]" in bs) and ("gradle_build/target_sdk=\"35\"" in bs) and ("architectures/arm64-v8a=true" in bs) and ("screen/edge_to_edge=true" in bs) and ("texture_format/etc2_astc=true" in bs)
	_ok(r, ep_ok and bs_ok, "AM-16: export_presets.cfg 与 build_release.ps1 均保留 Android 15 完整预设",
		"ep=%s bs=%s" % [str(ep_ok), str(bs_ok)])


static func _test_am17_display_adapt_service(r: Node) -> void:
	var c_exp := DisplayAdaptService.compute_content_scale("expand", 1.0, 1.0)
	var c_str := DisplayAdaptService.compute_content_scale("stretch", 1.0, 1.0)
	var c_keep := DisplayAdaptService.compute_content_scale("keep", 1.0, 1.0)
	var c_ext1 := DisplayAdaptService.compute_content_scale("custom", 1.25, 0.75)
	var c_ext2 := DisplayAdaptService.compute_content_scale("custom", 0.75, 1.25)
	var s1 := c_ext1["size"] as Vector2i
	var s2 := c_ext2["size"] as Vector2i
	var math_ok := (int(c_exp["aspect"]) == Window.CONTENT_SCALE_ASPECT_EXPAND) \
		and (int(c_str["aspect"]) == Window.CONTENT_SCALE_ASPECT_IGNORE and (c_str["size"] as Vector2i) == Vector2i(1280, 720)) \
		and (int(c_keep["aspect"]) == Window.CONTENT_SCALE_ASPECT_KEEP) \
		and (int(c_ext1["aspect"]) == Window.CONTENT_SCALE_ASPECT_IGNORE and s1.x >= 1280 and s1.y >= 720 and s1.y > 720) \
		and (s2.x >= 1280 and s2.y >= 720 and s2.x > 1280)
	DisplayAdaptService.save_and_apply({"fit_mode": "custom", "stretch_x": 1.15, "stretch_y": 0.90, "safe_margin_x": 32.0, "safe_margin_y": 16.0, "hud_scale": 1.10}, r.get_tree(), true)
	DisplayAdaptService.reload_cache()
	var persist_ok := DisplayAdaptService.get_fit_mode() == "custom" \
		and is_equal_approx(DisplayAdaptService.get_stretch_x(), 1.15) \
		and is_equal_approx(DisplayAdaptService.get_stretch_y(), 0.90) \
		and is_equal_approx(DisplayAdaptService.get_safe_margin_x(), 32.0) \
		and is_equal_approx(DisplayAdaptService.get_safe_margin_y(), 16.0) \
		and is_equal_approx(DisplayAdaptService.get_hud_scale(), 1.10)
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	var reset_ok := DisplayAdaptService.get_fit_mode() == "expand" and is_equal_approx(DisplayAdaptService.get_hud_scale(), 1.0)
	_ok(r, math_ok and persist_ok and reset_ok, "AM-17: DisplayAdaptService 四模式换算、无裁切边界、持久化与重置正常",
		"math=%s persist=%s reset=%s s1=%s s2=%s" % [str(math_ok), str(persist_ok), str(reset_ok), str(s1), str(s2)])


static func _test_am18_margins_and_hud_scale(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	DisplayAdaptService.save_and_apply({"fit_mode": "expand", "safe_margin_x": 40.0, "safe_margin_y": 16.0, "hud_scale": 1.15}, r.get_tree(), true)
	PlatformProfile.set_mobile_preview(true)
	var sm := PlatformProfile.get_safe_margins_viewport(r.get_viewport())
	var sm_ok := is_equal_approx(float(sm["left"]), 40.0) and is_equal_approx(float(sm["right"]), 40.0) \
		and is_equal_approx(float(sm["top"]), 16.0) and is_equal_approx(float(sm["bottom"]), 16.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4118)
	var gm := await r.call("_spawn_game") as GameManager
	var mob_hud_ok := false
	var desk_hud_ok := false
	if gm != null:
		var hud := gm.hud as HUD
		await r.get_tree().process_frame
		var dock := hud.get_node_or_null("MobileSeedDock") as Control
		var card0: PlantCard = hud.plant_cards[0] if not hud.plant_cards.is_empty() else null
		mob_hud_ok = dock != null and dock.position.x >= 48.0 and card0 != null and card0.size.x >= 92.0
		PlatformProfile.set_mobile_preview(false)
		HudLayoutHelper.apply_top_bar_layout(hud)
		var vp_d := hud.get_viewport().get_visible_rect().size if hud.get_viewport() else Vector2(1280.0, 720.0)
		var vw_d := maxf(1280.0, vp_d.x)
		var vh_d := maxf(720.0, vp_d.y)
		desk_hud_ok = hud.menu_button.offset_right <= vw_d - 40.0 + 0.5 and hud.seed_bank_panel.offset_left >= 40.0 \
			and hud.wave_meter != null and hud.wave_meter.position.y <= vh_d - 16.0 - 50.0 + 1.0
		await r.call("_free_game", gm)
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	PlatformProfile.reset_override()
	_ok(r, sm_ok and mob_hud_ok and desk_hud_ok, "AM-18: 手动安全边距与战斗UI缩放实时联动移动端与桌面端 HUD",
		"sm=%s mob=%s desk=%s" % [str(sm_ok), str(mob_hud_ok), str(desk_hud_ok)])


static func _test_am19_display_adapt_overlay(r: Node) -> void:
	var sm := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	r.get_tree().root.add_child(sm)
	await r.get_tree().process_frame
	sm.show_menu(false)
	var adapt_btn := sm.side_buttons.get_node_or_null("DisplayAdaptButton") as Button
	var btn_ok := adapt_btn != null
	if adapt_btn != null:
		adapt_btn.pressed.emit()
	await r.get_tree().process_frame
	var ov := r.get_tree().root.get_node_or_null("DisplayAdaptOverlay") as DisplayAdaptOverlay
	var ov_ok := ov != null
	var live_ok := false
	var reset_ok := false
	var back_ok := false
	if ov != null:
		var sx := ov.find_child("StretchXSlider", true, false) as HSlider
		if sx != null:
			sx.value = 1.20
		live_ok = DisplayAdaptService.get_fit_mode() == "custom" \
			and r.get_tree().root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_IGNORE \
			and r.get_tree().root.content_scale_size.y > 720
		var rbtn := ov.find_child("ResetButton", true, false) as Button
		if rbtn != null:
			rbtn.pressed.emit()
		reset_ok = DisplayAdaptService.get_fit_mode() == "expand" and r.get_tree().root.content_scale_size == Vector2i(1280, 720)
		sm.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var sm_kept := sm.visible
		ov.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		back_ok = sm_kept and ov.is_queued_for_deletion()
	sm.hide_menu()
	sm.queue_free()
	await r.get_tree().process_frame
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	_ok(r, btn_ok and ov_ok and live_ok and reset_ok and back_ok,
		"AM-19: 设置菜单「画面适配」弹窗实时拉伸、恢复默认与返回键层级隔离正常",
		"btn=%s ov=%s live=%s rst=%s back=%s" % [str(btn_ok), str(ov_ok), str(live_ok), str(reset_ok), str(back_ok)])


static func _test_am20_pvz2_mobile_layout(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut", "snow_pea"], "day_frontyard", "normal", 4120)
	var gm := await r.call("_spawn_game") as GameManager
	var ok_all := false
	var dbg := ""
	if gm != null:
		var hud := gm.hud as HUD
		await r.get_tree().process_frame
		var vbox := hud.get_node_or_null("MobileSeedDock/Scroll/CardsVBox") as VBoxContainer
		var dock_n := hud.get_node_or_null("MobileSeedDock") as Control
		var no_dup := vbox != null and vbox.get_child_count() == hud.plant_cards.size() and hud.plant_cards.size() == 4
		var snug_dock := dock_n != null and dock_n.size.y < 300.0
		var wood_shovel: bool = hud.shovel_button != null and hud.shovel_button.flat and (hud.shovel_button.get_node("ShovelBg") as Control).visible and not (hud.shovel_button.get_node("ShovelHotkeyLabel") as Control).visible
		var wood_slots := true
		for slot in hud.tactical_bar._slots.values():
			var b := slot["btn"] as Button
			var bg := b.get_node_or_null("SlotBg") as TextureRect
			wood_slots = wood_slots and bg != null and bg.visible and bg.texture != null and bg.texture.resource_path == ToolTrayStyleHelper.SLOT_TEX_PATH and bg.mouse_filter == Control.MOUSE_FILTER_IGNORE and not (slot["title"] as Label).visible and b.custom_minimum_size.x >= 64.0
		for slot in hud.zen_bar._slots.values():
			var bg := (slot["btn"] as Button).get_node_or_null("SlotBg") as TextureRect
			wood_slots = wood_slots and bg != null and bg.visible and not (slot["title"] as Label).visible
		var glove := hud.tactical_bar._slots["glove"]["btn"] as Button
		ToolTrayStyleHelper.apply_slot_style(glove, true, true, Color.WHITE)
		var active := glove.get_node_or_null("ActiveBorder") as Panel
		wood_slots = wood_slots and active != null and active.visible and active.mouse_filter == Control.MOUSE_FILTER_IGNORE
		ToolTrayStyleHelper.apply_slot_style(glove, false, true, Color.WHITE)
		var mob_dock := hud.get_node_or_null("MobileToolDockRight") as Panel
		var wood_dock := mob_dock != null and mob_dock.visible and mob_dock.mouse_filter == Control.MOUSE_FILTER_IGNORE and mob_dock.size.y >= 200.0
		_ok(r, wood_shovel and wood_slots and wood_dock, "AM-20W: 移动端木质工具格（纯图标无文字）、选中反馈及触控穿透与桌面样式一致")
		var sun_pill := hud.get_node_or_null("MobileSunPill") as Panel
		var sun_ok := sun_pill != null and sun_pill.visible and (not hud.seed_bank_panel.visible)
		var wave_top := hud.wave_meter != null and hud.wave_meter.position.y < 40.0
		var vp_h := maxf(720.0, hud.get_viewport().get_visible_rect().size.y)
		var shovel_low := hud.shovel_button != null and hud.shovel_button.offset_top >= vp_h - 80.0
		var vp_w := maxf(1280.0, hud.get_viewport().get_visible_rect().size.x)
		var toasts_right := hud.terrain_hint_panel != null and hud.terrain_hint_panel.position.x > vp_w - 260.0 and hud.left_hint_toast != null and hud.left_hint_toast.position.x > vp_w - 260.0 and hud.terrain_hint_panel.position.is_equal_approx(hud.left_hint_toast.position)
		var cam_ok := gm.battle_camera != null and gm.battle_camera.zoom.x >= 0.85
		var pouch_m := hud.get_node_or_null("MobileZenPouchBtn") as Control
		var tools_ok := ((hud.zen_bar != null and hud.zen_bar.vertical and (not hud.zen_bar.visible or hud.zen_bar.position.x > vp_w * 0.5)) or (pouch_m != null and pouch_m.visible and pouch_m.position.x > vp_w * 0.5)) \
			and (hud.tactical_bar != null and hud.tactical_bar.vertical and (not hud.tactical_bar.visible or hud.tactical_bar.position.x > vp_w * 0.5)) \
			and (hud.top_tools_bar != null and hud.top_tools_bar.vertical) \
			and (hud.conveyor_bar != null and hud.conveyor_bar.size.x < 120.0 and hud.conveyor_bar.size.y > 300.0) \
			and (hud.get_node_or_null("DesktopToolDockBg") == null or not (hud.get_node_or_null("DesktopToolDockBg") as Control).visible)
		var card0 := hud.plant_cards[0] as PlantCard if not hud.plant_cards.is_empty() else null
		var heart := hud.lives_panel.get_node_or_null("HeartIcon") as Control
		var read_ok := hud.sun_label.get_theme_font_size("font_size") >= 24 and hud._gold_label != null and hud._gold_label.get_theme_font_size("font_size") >= 25
		read_ok = read_ok and hud.lives_label.get_theme_font_size("font_size") >= 25 and hud.menu_button.get_theme_font_size("font_size") >= 23
		read_ok = read_ok and card0 != null and card0.size.x >= 106.0 and card0.cost_label.get_theme_font_size("font_size") >= 22 and heart != null and heart.size.x >= 36.0
		var mob_wp_ok := hud.weather_pill != null and (not hud.weather_pill._title_lbl.visible) and (not hud.weather_pill._next_lbl.visible) and hud.weather_pill._icon.size.x >= 32.0 \
			and hud.weather_pill.position.y < 40.0 and hud.weather_pill.position.x + hud.weather_pill.size.x <= hud.lives_panel.offset_left + 1.0 \
			and hud.weather_pill.position.x >= hud.lives_panel.offset_left - hud.weather_pill.size.x - 16.0 \
			and hud.wave_meter != null and hud.wave_meter.position.x + 368.0 <= hud.weather_pill.position.x + 2.0
		read_ok = read_ok and mob_wp_ok
		_ok(r, read_ok, "Mobile battle card, resources, tool and weather text/icon readability floors")
		PlatformProfile.set_mobile_preview(false)
		HudLayoutHelper.apply_top_bar_layout(hud)
		var desk_dock := hud.get_node_or_null("DesktopToolDockBg") as Control
		var desk_wp_ok := hud.weather_pill != null and hud.weather_pill.position.y < 40.0 and hud.weather_pill.position.x + hud.weather_pill.size.x <= hud.lives_panel.offset_left + 1.0
		var desk_restored := desk_wp_ok and hud.seed_bank_panel.visible and (sun_pill == null or not sun_pill.visible) and hud.wave_meter.position.y >= 640.0 and hud.shovel_button.flat \
			and hud.shovel_button.offset_left < 80.0 and hud.shovel_button.offset_top >= hud.seed_bank_panel.offset_bottom \
			and hud.top_tools_bar.vertical and hud.zen_bar.vertical and hud.tactical_bar.vertical \
			and hud.zen_bar.position.x < 80.0 and hud.tactical_bar.position.x < 80.0 \
			and desk_dock != null and desk_dock.visible and hud.conveyor_bar.size.x > 400.0 and (mob_dock == null or not mob_dock.visible)
		ok_all = no_dup and snug_dock and wood_shovel and wood_slots and wood_dock and sun_ok and wave_top and shovel_low and toasts_right and cam_ok and tools_ok and desk_restored
		dbg = "dup=%s snug=%s shf=%s sun=%s wave=%s sh=%s toast=%s cam=%s tools=%s desk=%s" % [str(no_dup), str(snug_dock), str(wood_shovel), str(sun_ok), str(wave_top), str(shovel_low), str(toasts_right), str(cam_ok), str(tools_ok), str(desk_restored)]
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()

	_ok(r, ok_all, "AM-20: PvZ2 移动端布局（无重复卡/阳光胶囊/顶置波次/贴底木框工具/右侧提示/16:9左移镜头）", dbg)


static func _test_am21_touch_release_back_and_hover(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	MobileViewportHelper.reset_back_state()
	# 1. Single-frame back broadcast closes ONLY DisplayAdaptOverlay, keeping SettingsMenu visible
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	mm._on_keybind_pressed()
	await r.get_tree().process_frame
	var sm := mm._settings_menu
	var ov := DisplayAdaptOverlay.open(r.get_tree().root)
	await r.get_tree().process_frame
	ov.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	sm.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	mm.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var back_iso_ok := ov.is_queued_for_deletion() and sm.visible
	sm.hide_menu()
	mm.queue_free()
	await r.get_tree().process_frame

	# 2. HeroSelect touch hover guard
	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	hs.set_step(2)
	hs._preview_plant_id = ""
	hs._on_hover_plant("wallnut")
	var hover_ok := hs._preview_plant_id == ""
	hs.queue_free()
	await r.get_tree().process_frame

	# 3. Drag release via PlacementPreview._input plants cleanly even under gui mouse_focus
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4121)
	var gm := await r.call("_spawn_game") as GameManager
	var drag_ok := false
	if gm != null:
		gm.current_sun = 500
		await r.get_tree().process_frame
		var tw := gm.grid_manager.grid_to_world(1, 2)
		var release_w := tw - PlatformProfile.get_drag_finger_offset()
		var release_scr: Vector2 = gm.placement_preview.get_canvas_transform() * release_w
		MobileTouchHelper.begin_card_drag(0, Vector2(40.0, 120.0))
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = false
		ev.position = release_scr
		drag_ok = MobileTouchHelper.handle_input_release(gm.placement_preview, ev) and gm.grid_manager.get_plant_at(1, 2) != null
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()

	MobileTouchHelper.reset_drag()
	MobileViewportHelper.reset_back_state()
	_ok(r, back_iso_ok and hover_ok and drag_ok,
		"AM-21: 同帧返回键隔离、选卡触控防预选与 ScreenTouch 拖拽松手落子正常",
		"back=%s hover=%s drag=%s" % [str(back_iso_ok), str(hover_ok), str(drag_ok)])


static func _test_am22_mobile_font_and_split_layout(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	DisplayAdaptService.save_and_apply({"font_preset": "auto"}, r.get_tree(), true)
	var auto_sc := DisplayAdaptService.get_font_scale()
	var auto_sz := FontStyles.sz(13, 16)
	DisplayAdaptService.save_and_apply({"font_preset": "standard"}, r.get_tree(), true)
	var std_sz := FontStyles.sz(16, 16)
	DisplayAdaptService.save_and_apply({"font_preset": "xlarge"}, r.get_tree(), true)
	DisplayAdaptService.reload_cache()
	var xl_persist := DisplayAdaptService.get_font_preset() == "xlarge"
	var xl_sz := FontStyles.sz(16, 16)
	var scale_ok := auto_sc >= 1.15 and auto_sz >= 16 and xl_persist and xl_sz > std_sz

	DisplayAdaptService.save_and_apply({"font_preset": "auto"}, r.get_tree(), true)
	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	var s1_hdr := hs.get_node_or_null("Step1GridHeader")
	var det := hs._detail_panel
	var heroes := hs.heroes_container
	var mech_scroll := det.find_child("MechanicsScroll", true, false) as ScrollContainer if det != null else null
	var mech_fsz := 0
	if mech_scroll != null:
		for ch in mech_scroll.find_children("*", "RichTextLabel", true, false):
			mech_fsz = maxi(mech_fsz, (ch as RichTextLabel).get_theme_font_size("normal_font_size"))
	var split_ok := heroes.columns == 2 and s1_hdr != null and s1_hdr.get_node_or_null("BrainProgressBar") != null \
		and det != null and det.position.x > heroes.position.x + heroes.size.x - 1.0 \
		and det.size.y >= 440.0 and mech_scroll != null and mech_fsz >= 18
	hs.queue_free()

	var ov := DisplayAdaptOverlay.open(r.get_tree().root)
	await r.get_tree().process_frame
	var b_xl := ov.find_child("FontPresetBtn_xlarge", true, false) as Button if ov != null else null
	var b_lg := ov.find_child("FontPresetBtn_large", true, false) as Button if ov != null else null
	var ov_ok := b_lg != null and b_xl != null
	if b_xl != null:
		b_xl.pressed.emit()
	ov_ok = ov_ok and DisplayAdaptService.get_font_preset() == "xlarge"
	var rbtn := ov.find_child("ResetButton", true, false) as Button if ov != null else null
	if rbtn != null:
		rbtn.pressed.emit()
	ov_ok = ov_ok and DisplayAdaptService.get_font_preset() == "auto"
	if ov != null:
		ov.queue_free()

	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4122)
	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	r.get_tree().root.add_child(shop)
	await r.get_tree().process_frame
	var det_ov := MobileUiInspectHelper.show_shop_offer_detail(shop, {"kind": "plant", "plant_id": "peashooter", "name": "豌豆射手", "rarity": "common", "price": 25})
	await r.get_tree().process_frame
	var shop_det_ok := false
	if det_ov != null:
		for ch in det_ov.find_children("*", "Panel", true, false):
			var p := ch as Panel
			if p.size.x >= 640.0 and p.size.y >= 340.0:
				shop_det_ok = true
		var desc_fsz := 0
		for lv in det_ov.find_children("*", "Label", true, false):
			desc_fsz = maxi(desc_fsz, (lv as Label).get_theme_font_size("font_size"))
		shop_det_ok = shop_det_ok and desc_fsz >= 19
	shop.queue_free()
	await r.get_tree().process_frame
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	PlatformProfile.reset_override()
	_ok(r, scale_ok and split_ok and ov_ok and shop_det_ok,
		"AM-22: 移动端字体倍率档位、战前左选右看双栏、适配面板字号按钮与商店大字详情弹窗正常",
		"sc=%s(%.2f/%d/%d) sp=%s(fsz=%d) ov=%s sd=%s" % [str(scale_ok), auto_sc, auto_sz, xl_sz, str(split_ok), mech_fsz, str(ov_ok), str(shop_det_ok)])


static func _test_am24_mobile_difficulty_overlay(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	MobileViewportHelper.reset_back_state()
	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	var entry_btn := hs.difficulty_panel.get_node_or_null("DifficultyEntryButton") as Button
	var entry_ok := entry_btn != null and entry_btn.visible
	var no_coach := true
	for lv_d in hs._detail_panel.find_children("*", "Label", true, false):
		if "点「快速出战」" in (lv_d as Label).text:
			no_coach = false
	var ov := hs.open_difficulty_select()
	await r.get_tree().process_frame
	var rows_ok := ov != null
	var min_fsz := 999
	var no_preview_spam := true
	var outline_clean := true
	if ov != null:
		for did_k in BrainMedalHelper.DIFF_ORDER:
			var rb := ov.find_child("TierRow_" + did_k, true, false) as Control
			if rb == null or not rb.visible or rb.custom_minimum_size.y < 120.0:
				rows_ok = false
		for lv in ov._ladder_box.find_children("*", "Label", true, false):
			var lbl := lv as Label
			if "点击预览" in lbl.text:
				no_preview_spam = false
			if lbl.name == "TierSummaryLabel":
				min_fsz = mini(min_fsz, lbl.get_theme_font_size("font_size"))
		var focused_row := ov.find_child("TierRow_" + ov.preview_diff_id, true, false) as Control
		if focused_row != null:
			for lv_f in focused_row.find_children("*", "Label", true, false):
				var lf := lv_f as Label
				if lf.get_theme_constant("outline_size") != 0:
					outline_clean = false
		for lv_l in ov._left_panel.find_children("*", "Label", true, false):
			if (lv_l as Label).get_theme_constant("outline_size") != 0:
				outline_clean = false
		ov.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		hs.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var back_ok := ov != null and ov.is_queued_for_deletion() and hs.current_step == 1
	hs.queue_free()
	await r.get_tree().process_frame
	MobileViewportHelper.reset_back_state()
	PlatformProfile.reset_override()
	_ok(r, entry_ok and no_coach and rows_ok and min_fsz >= 17 and no_preview_spam and outline_clean and back_ok,
		"AM-24: 移动端 PvZ 羊皮纸难度页大字(>=17px)/无描边糊字/去冗余文案/同帧返回键防穿透",
		"entry=%s nocoach=%s rows=%s fsz=%d nospam=%s clean=%s back=%s" % [str(entry_ok), str(no_coach), str(rows_ok), min_fsz, str(no_preview_spam), str(outline_clean), str(back_ok)])


static func _test_am25_battle_extension(r: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "bipolar", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4115)
	for item: String in ["gold_watering_can", "zen_fertilizer", "zen_bug_spray", "folding_planter"]:
		if item not in rd.owned_items: rd.owned_items.append(item)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "AM-25: mobile fifth-row and four-digit sun")
		return
	var hud := gm.hud as HUD
	gm.current_sun = 9990
	hud._on_sun_changed(9990, 0)
	var frames_ok := true
	var frame_fail := ""
	var texture_ok := true
	var bg := gm.background
	var orig: Rect2 = bg.get_meta("_mobile_original_rect")
	var original_texture := bg.texture
	var original_tint := bg.modulate
	var paths := ResourceLoader.list_directory("res://assets/backgrounds")
	var found := 0
	for path in paths:
		if not path.begins_with("lawn_") or not path.ends_with(".jpg"): continue
		var tex := VisualAssets.get_texture("res://assets/backgrounds/" + path)
		bg.texture = tex
		found += 1
		MobileBattleFraming.sync_background(bg, true)
		texture_ok = texture_ok and tex != null and bg.texture == tex and bg.material is ShaderMaterial and bg.get_rect().encloses(orig)
	bg.texture = original_texture
	bg.modulate = original_tint
	for dims: Vector2 in [Vector2(1280, 720), Vector2(1584, 720), Vector2(1280, 800)]:
		for safe: Dictionary in [{"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}, {"left": 96.0, "right": 96.0, "top": 24.0, "bottom": 40.0}]:
			for roof: bool in [false, true]:
				var px := MobileBattleFraming.tool_size(dims.x, safe["left"], safe["right"], 129.0, 76.0, dims.y, safe["top"], safe["bottom"])
				var f := MobileBattleFraming.frame(dims, safe, roof, px, 129.0)
				var z: float = f["zoom"]
				var center: Vector2 = f["center"]
				var bottom := 746.0 if roof else 674.0
				var bottom_px: float = (bottom - center.y) * z + dims.y * 0.5
				var garg_head_wy := 40.0 if roof else 48.0
				var tall_wy := 62.0 if roof else 76.0
				var garg_head_px: float = (garg_head_wy - center.y) * z + dims.y * 0.5
				var tall_px: float = (tall_wy - center.y) * z + dims.y * 0.5
				var breach_px: float = (40.0 - center.x) * z + dims.x * 0.5
				var grid_r_px: float = ((1040.0 if roof else 1060.0) - center.x) * z + dims.x * 0.5
				var dock_r := float(safe["left"]) + 8.0 + 129.0 + 8.0
				var ok_b := bottom_px <= dims.y - float(safe["bottom"]) - 15.0 + 0.01 and z >= 0.78
				var ok_t := garg_head_px >= float(safe["top"]) + 56.0 - 0.01 and tall_px >= float(safe["top"]) + 76.0 - 0.01
				var ok_lr := breach_px >= dock_r + 4.0 and grid_r_px <= float(f["right_dock_left"]) - 6.0 + 0.01
				if dims.x >= 1580.0 and float(safe["left"]) == 0.0 and float(safe["right"]) == 0.0:
					var entry_px: float = (1180.0 - center.x) * z + dims.x * 0.5
					ok_lr = ok_lr and entry_px <= float(f["right_dock_left"]) - 20.0
				if not (ok_b and ok_t and ok_lr) and frame_fail == "":
					frame_fail = "b=%s(%.2f/%.2f,z=%.3f) t=%s(gh=%.1f,tl=%.1f,st=%.0f) lr=%s(bx=%.0f..gr=%.0f vs %.0f..%.0f) %s %s roof=%s" % [ok_b, bottom_px, dims.y - float(safe["bottom"]) - 15.0, z, ok_t, garg_head_px, tall_px, float(safe["top"]), ok_lr, breach_px, grid_r_px, dock_r, float(f["right_dock_left"]) - 6.0, str(dims), str(safe), str(roof)]
				frames_ok = frames_ok and ok_b and ok_t and ok_lr
	for roof: bool in [false, true]:
		gm.grid_manager.is_roof_layout = roof
		RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
		HudLayoutHelper.apply_top_bar_layout(hud)
		await r.get_tree().process_frame
		gm.battle_camera.force_update_scroll()
		var xform := gm.get_canvas_transform()
		var vp_r := hud.get_viewport().get_visible_rect().size
		var sm_live := PlatformProfile.get_safe_margins_viewport(hud.get_viewport())
		var sdock := hud.get_node_or_null("MobileSeedDock") as Control
		var rdock := hud.get_node_or_null("MobileToolDockRight") as Control
		var l_lim := sdock.get_global_rect().end.x if sdock != null else 0.0
		var r_lim := rdock.global_position.x if rdock != null else vp_r.x
		var breach_s := (xform * Vector2(40.0, 360.0)).x
		if breach_s < l_lim:
			frames_ok = false
			if frame_fail == "": frame_fail = "breach_s=%.1f < dock_r=%.1f roof=%s" % [breach_s, l_lim, str(roof)]
		for c in range(9):
			var world := gm.grid_manager.grid_to_world(4, c) + Vector2(0, 50.0 if roof else 57.0)
			var screen := xform * world
			var ok_s := screen.y <= vp_r.y - float(sm_live["bottom"]) - 12.0 + 0.01 and screen.x >= l_lim and screen.x <= r_lim
			var cell_center := gm.grid_manager.grid_to_world(4, c)
			var ok_rt := gm.grid_manager.world_to_grid(xform.affine_inverse() * (xform * cell_center)) == Vector2i(c, 4)
			if not (ok_s and ok_rt) and frame_fail == "":
				frame_fail = "live roof=%s c=%d scr=%s limX=[%.0f..%.0f] limY=%.1f rt=%s" % [str(roof), c, str(screen), l_lim, r_lim, vp_r.y - float(sm_live["bottom"]) - 12.0, str(ok_rt)]
			frames_ok = frames_ok and ok_s and ok_rt
		# Verify max mobile shake (12px) keeps row 0 / row 4 cell centers visible
		var r0y := (xform * gm.grid_manager.grid_to_world(0, 4)).y - 12.0
		var r4y := (xform * gm.grid_manager.grid_to_world(4, 4)).y + 12.0
		if r0y < float(sm_live["top"]) + 48.0 or r4y > vp_r.y - float(sm_live["bottom"]):
			frames_ok = false
			if frame_fail == "": frame_fail = "shake r0y=%.1f r4y=%.1f roof=%s" % [r0y, r4y, str(roof)]
	PlatformProfile.set_safe_margins_override(96.0, 24.0, 96.0, 40.0)
	DisplayAdaptService.save_and_apply({"hud_scale": 1.15, "font_preset": "xlarge"}, r.get_tree(), true)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var right_dock := hud.get_node("MobileToolDockRight") as Control
	var left_dock := hud.get_node_or_null("MobileToolDockLeft") as Control
	var pouch_btn := hud.get_node_or_null("MobileZenPouchBtn") as Button
	var popup_bg := hud.get_node_or_null("MobileZenPopupBg") as Control
	var cancel := hud.get_node("MobileCancelBtn") as Control
	var vh_e := maxf(720.0, hud.get_viewport().get_visible_rect().size.y)
	var vw_e := maxf(1280.0, hud.get_viewport().get_visible_rect().size.x)
	var stance_btn := (hud.tactical_bar._slots["stance"] as Dictionary)["btn"] as Button if hud.tactical_bar._slots.has("stance") else null
	var stance_badge := stance_btn.get_node_or_null("StanceBadge") as Control if stance_btn != null else null
	var planter_btn := (hud.zen_bar._slots["planter"] as Dictionary)["btn"] as Button if hud.zen_bar._slots.has("planter") else null
	var planter_badge := planter_btn.get_node_or_null("PlanterCountBadge") as Control if planter_btn != null else null
	var tools_closed_ok := right_dock.visible and (left_dock == null or not left_dock.visible) \
		and (not cancel.visible) and pouch_btn != null and pouch_btn.visible and pouch_btn.size.x >= 58.0 \
		and right_dock.global_position.y >= 80.0 and right_dock.get_global_rect().end.y <= vh_e - 40.0 + 1.0 \
		and right_dock.get_global_rect().end.x <= vw_e - 96.0 + 1.0 \
		and stance_badge != null and stance_badge.visible and planter_badge != null and planter_badge.visible
	# Open 2x2 pouch, verify fit & Android back closes pouch before canceling active tool
	if pouch_btn != null: pouch_btn.pressed.emit()
	await r.get_tree().process_frame
	var pop_open_ok := popup_bg != null and popup_bg.visible and popup_bg.global_position.y >= 80.0 and popup_bg.get_global_rect().end.x <= vw_e - 96.0 + 1.0
	var back_close_ok := MobileTouchHelper.handle_hud_back(hud) and (popup_bg == null or not popup_bg.visible)
	await r.get_tree().process_frame
	# Reopen, select planter -> auto-closes pouch & shows cancel badge on pouch
	if pouch_btn != null: pouch_btn.pressed.emit()
	await r.get_tree().process_frame
	if planter_btn != null: planter_btn.pressed.emit()
	await r.get_tree().process_frame
	var p_cancel := pouch_btn.get_node_or_null("ActiveCancelBadge") as Control if pouch_btn != null else null
	var auto_close_ok := gm.zen_tool_controller.active_tool == "planter" and (popup_bg == null or not popup_bg.visible) and p_cancel != null and p_cancel.visible
	if pouch_btn != null: pouch_btn.pressed.emit()
	await r.get_tree().process_frame
	var tap_cancel_ok := gm.zen_tool_controller.active_tool == ""
	_ok(r, tools_closed_ok and pop_open_ok and back_close_ok and auto_close_ok and tap_cancel_ok,
		"AM-25E: 单列满8工具/2x2园艺袋/栽培篮与双相角标/返回键先收袋/选后自动收起",
		"cls=%s pop=%s back=%s auto=%s tclr=%s" % [str(tools_closed_ok), str(pop_open_ok), str(back_close_ok), str(auto_close_ok), str(tap_cancel_ok)])
	var label := hud.sun_label
	var font := label.get_theme_font("font")
	var text_width := font.get_string_size("9999", HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var plate := hud.get_node("MobileSunPill/SunPlate") as Control
	var sun_ok := text_width + 1.0 <= label.size.x and plate.get_global_rect().encloses(Rect2(label.global_position + Vector2(0, 4), Vector2(label.size.x, label.size.y - 8)))
	_ok(r, frames_ok, "AM-25A: fifth row is outside tool dock for lawn/roof, wide screens, safe margins; hit coordinates roundtrip", frame_fail)
	_ok(r, texture_ok and found >= 20, "AM-25B: every lawn texture shares non-destructive mobile scenery extension", str(found))
	_ok(r, sun_ok, "AM-25C: four digit sun fits within sun plate", "text=%s label=%s" % [text_width, label.size.x])
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	PlatformProfile.set_safe_margins_override(0, 0, 0, 0)
	PlatformProfile.set_mobile_preview(false)
	HudLayoutHelper.apply_top_bar_layout(hud)
	_ok(r, bg.get_rect().is_equal_approx(orig) and bg.material == null and gm.battle_camera.zoom == Vector2.ONE, "AM-25D: desktop camera and background restored")
	await r.call("_free_game", gm)
	PlatformProfile.reset_override()


static func _send_touch(vp: Viewport, idx: int, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	ev.canceled = canceled
	vp.push_input(ev, true)


static func _send_drag(vp: Viewport, idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	vp.push_input(ev, true)


static func _test_am26_touch_scroll_separation(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var vp: Viewport = tree.root
	PlatformProfile.set_mobile_preview(true)
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 2601)
	rd.set("gold", 95)

	var ev_ov := MapEventOverlay.new()
	vp.add_child(ev_ov)
	ev_ov.open_event(MapEventService.get_rest_event(rd))
	await tree.process_frame
	await tree.process_frame

	var cs := ev_ov._choices_box.get_parent() as ScrollContainer
	var gest := cs.get_node_or_null("TouchScrollGesture") as TouchScrollGestureController if cs != null else null
	var card0 := ev_ov._choices_box.get_child(0) as Control if ev_ov._choices_box.get_child_count() > 0 else null
	var tap_pt: Vector2 = card0.get_global_rect().get_center() if card0 != null else Vector2.ZERO
	var attached_ok := gest != null and gest._active() and cs.get_v_scroll_bar().max_value > cs.get_v_scroll_bar().page

	# 1. Drag scrolls list without selecting card 0
	_send_touch(vp, 0, tap_pt, true)
	_send_drag(vp, 0, tap_pt + Vector2(0, -30), Vector2(0, -30))
	_send_drag(vp, 0, tap_pt + Vector2(0, -90), Vector2(0, -60))
	_send_touch(vp, 0, tap_pt + Vector2(0, -90), false)
	await tree.process_frame
	var drag_ok := cs.scroll_vertical > 30 and ev_ov._choices_box.visible

	# 2. Tapping while inertia is active stops scroll and does NOT click
	gest._velocity = 300.0
	gest._inertia_left = 0.25
	_send_touch(vp, 0, tap_pt, true)
	_send_touch(vp, 0, tap_pt, false)
	await tree.process_frame
	var inertia_block_ok := ev_ov._choices_box.visible

	# 3. Multi-touch cancels tap
	_send_touch(vp, 0, tap_pt, true)
	_send_touch(vp, 1, tap_pt + Vector2(20, 0), true)
	_send_touch(vp, 1, tap_pt + Vector2(20, 0), false)
	_send_touch(vp, 0, tap_pt, false)
	await tree.process_frame
	var multitouch_ok := ev_ov._choices_box.visible

	# 4. Modal occlusion prevents clicking through to underlying card
	MapEventStyleHelper.open_readonly_deck_popup(ev_ov)
	await tree.process_frame
	_send_touch(vp, 0, tap_pt, true)
	_send_touch(vp, 0, tap_pt, false)
	await tree.process_frame
	var occlusion_ok := ev_ov._choices_box.visible
	var preview_m := ev_ov.get_node_or_null("EventDeckPreview")
	if preview_m != null:
		preview_m.queue_free()
	await tree.process_frame

	# 5. Clean stationary tap executes card 0
	cs.scroll_vertical = 0
	await tree.process_frame
	tap_pt = card0.get_global_rect().get_center()
	_send_touch(vp, 0, tap_pt, true)
	_send_touch(vp, 0, tap_pt + Vector2(3, 2), false)
	await tree.process_frame
	var tap_ok := (not ev_ov._choices_box.visible) or ev_ov._result_lbl.visible
	ev_ov.queue_free()
	await tree.process_frame

	# 6. Nested ReadingScroll inside clickable loot card: drag scrolls without pick; clean tap picks
	var settle := BattleSettlementOverlay.new()
	vp.add_child(settle)
	settle.open_settlement({})
	var loot := SettlementLootHelper.build_plant_loot_card(settle, {
		"plant_id": "peashooter", "name": "Test",
		"desc": ("Long loot description text for mobile touch scrolling. ").repeat(12),
		"star": 1, "rarity": "common", "sun_cost": 100
	})
	loot.position = Vector2(200, 120)
	settle.add_child(loot)
	await tree.process_frame
	await tree.process_frame
	var rsc := loot.get_node_or_null("ReadingScroll") as ScrollContainer
	var rgest := rsc.get_node_or_null("TouchScrollGesture") as TouchScrollGestureController if rsc != null else null
	var rpt: Vector2 = rsc.get_global_rect().get_center() if rsc != null else Vector2.ZERO
	var picked_cnt := [0]
	loot.pressed.connect(func() -> void: picked_cnt[0] = int(picked_cnt[0]) + 1)
	_send_touch(vp, 0, rpt, true)
	_send_drag(vp, 0, rpt + Vector2(0, -28), Vector2(0, -28))
	_send_drag(vp, 0, rpt + Vector2(0, -70), Vector2(0, -42))
	_send_touch(vp, 0, rpt + Vector2(0, -70), false)
	await tree.process_frame
	var nested_drag_ok := rgest != null and rsc.scroll_vertical > 15 and int(picked_cnt[0]) == 0
	if rgest != null:
		rgest.cancel()
	_send_touch(vp, 0, rpt, true)
	_send_touch(vp, 0, rpt + Vector2(2, 1), false)
	await tree.process_frame
	var nested_tap_ok := int(picked_cnt[0]) == 1

	# 7. Desktop mode disables TouchScrollGestureController interception
	PlatformProfile.reset_override()
	var desk_off_ok := rgest != null and (not rgest._active())
	settle.queue_free()
	await tree.process_frame

	_ok(r, attached_ok and drag_ok and inertia_block_ok and multitouch_ok and occlusion_ok and tap_ok and nested_drag_ok and nested_tap_ok and desk_off_ok,
		"AM-26: 移动端通用滑动/点击手势分离（防误触/停惯性/多指/遮挡/嵌套ReadingScroll/桌面端旁路）",
		"att=%s drag=%s inert=%s multi=%s occ=%s tap=%s ndrag=%s ntap=%s desk=%s" % [str(attached_ok), str(drag_ok), str(inertia_block_ok), str(multitouch_ok), str(occlusion_ok), str(tap_ok), str(nested_drag_ok), str(nested_tap_ok), str(desk_off_ok)])
