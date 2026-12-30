extends RefCounted

## 移动端单列工具栏、园艺袋 2x2 展开、12 卡槽手势分离、空白取消与动态避让回归套件


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _send_touch(vp: Viewport, idx: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx; ev.position = pos; ev.pressed = pressed
	vp.push_input(ev, true)


static func _send_drag(vp: Viewport, idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx; ev.position = pos; ev.relative = rel
	vp.push_input(ev, true)


static func _send_left_click(vp: Viewport, pos: Vector2) -> void:
	var dn := InputEventMouseButton.new()
	dn.button_index = MOUSE_BUTTON_LEFT; dn.position = pos; dn.pressed = true
	vp.push_input(dn, true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT; up.position = pos; up.pressed = false
	vp.push_input(up, true)


static func run(r: Node) -> void:
	await _test_am25f_seed_dock_gesture(r)
	await _test_am25g_blank_cancel_and_pickup_guard(r)
	await _test_am25h_hint_lane_and_counter_avoidance(r)
	DisplayAdaptService.reset_to_defaults(r.get_tree(), true)
	PlatformProfile.reset_override()
	MobileTouchHelper.reset_drag()
	MobileViewportHelper.reset_back_state()


static func _test_am25f_seed_dock_gesture(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var vp: Viewport = tree.root
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4125)
	rd.set("card_slots", 12)
	for extra_id: String in ["snow_pea", "repeater", "potato_mine", "squash", "cherry_bomb", "spikeweed", "tall_nut", "lily_pad", "flower_pot"]:
		rd.call("add_plant_card", extra_id, 1, true)
	var gm := await r.call("_spawn_game") as GameManager
	var scroll_ok := false
	var drag_cancel_ok := false
	var drag_plant_ok := false
	var card_h_ok := false
	var dbg := ""
	if gm != null:
		gm.current_sun = 1000
		gm.hud._on_sun_changed(1000, 0)
		await tree.process_frame
		await tree.process_frame
		var hud := gm.hud as HUD
		var dock := hud.get_node_or_null("MobileSeedDock") as Panel
		var sc := hud.get_node_or_null("MobileSeedDock/Scroll") as ScrollContainer
		var gest := sc.get_node_or_null("MobileSeedDockGesture") as MobileSeedDockGesture if sc != null else null
		card_h_ok = hud.plant_cards.size() >= 12 and hud.plant_cards[0].size.y >= 58.0
		if sc != null and gest != null and dock != null:
			var vb := sc.get_v_scroll_bar()
			if vb != null and vb.max_value <= vb.page:
				sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
				sc.size.y = minf(sc.size.y, 400.0)
				await tree.process_frame
			var pt := sc.get_global_rect().position + Vector2(46.0, 120.0)
			_send_touch(vp, 0, pt, true)
			_send_drag(vp, 0, pt + Vector2(0.0, -32.0), Vector2(0.0, -32.0))
			_send_drag(vp, 0, pt + Vector2(12.0, -84.0), Vector2(12.0, -52.0))
			_send_touch(vp, 0, pt + Vector2(12.0, -84.0), false)
			await tree.process_frame
			scroll_ok = sc.scroll_vertical > 10 and hud.selected_slot == -1
			gest.cancel()
			sc.scroll_vertical = 0
			await tree.process_frame
			var c0 := hud.plant_cards[0]
			var cp := c0.get_global_rect().get_center()
			# Drag out then back inside dock -> cancel drag & selection
			_send_touch(vp, 0, cp, true)
			_send_drag(vp, 0, cp + Vector2(48.0, 0.0), Vector2(48.0, 0.0))
			_send_drag(vp, 0, cp + Vector2(4.0, 0.0), Vector2(-44.0, 0.0))
			_send_touch(vp, 0, cp + Vector2(4.0, 0.0), false)
			await tree.process_frame
			drag_cancel_ok = (not MobileTouchHelper.is_dragging()) and hud.selected_slot == -1
			# Drag right out to lawn cell (2, 2) -> plants
			var dst_screen := gm.get_canvas_transform() * gm.grid_manager.grid_to_world(2, 2) - PlatformProfile.get_drag_finger_offset()
			_send_touch(vp, 0, cp, true)
			_send_drag(vp, 0, cp + Vector2(40.0, 0.0), Vector2(40.0, 0.0))
			_send_drag(vp, 0, dst_screen, dst_screen - (cp + Vector2(40.0, 0.0)))
			_send_touch(vp, 0, dst_screen, false)
			await tree.process_frame
			var cell := gm.grid_manager.get_cell(2, 2)
			drag_plant_ok = cell != null and cell.current_plant != null
			dbg = "sv=%d sel=%d ch=%.0f drag=%s cell=%s" % [sc.scroll_vertical, hud.selected_slot, hud.plant_cards[0].size.y, str(MobileTouchHelper.is_dragging()), str(drag_plant_ok)]
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, card_h_ok and scroll_ok and drag_cancel_ok and drag_plant_ok,
		"AM-25F: 12卡槽高度>=58px、竖滑滚动不误选/斜划不切拖种、拖回卡槽取消、右拖正常种植",
		"ch=%s scr=%s ret=%s plt=%s %s" % [str(card_h_ok), str(scroll_ok), str(drag_cancel_ok), str(drag_plant_ok), dbg])


static func _test_am25g_blank_cancel_and_pickup_guard(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 4126)
	if not ("gold_watering_can" in rd.owned_items): rd.owned_items.append("gold_watering_can")
	var gm := await r.call("_spawn_game") as GameManager
	var sun_guard_ok := false
	var blank_cancel_ok := false
	var roof_zen_ok := false
	if gm != null:
		gm.current_sun = 500
		gm.hud._on_sun_changed(500, 0)
		await tree.process_frame
		await tree.process_frame
		var hud := gm.hud as HUD
		var vp := tree.root
		# Sun outside lawn (right road area x=1160, y=350)
		var sun := (load("res://scenes/effects/sun.tscn") as PackedScene).instantiate() as Sun
		sun.position = Vector2(1160.0, 350.0); sun.fall_speed = 0.0; sun._hover_delay = 0.0
		gm.add_child(sun)
		await tree.process_frame
		hud.selected_slot = 0
		hud._update_card_highlights()
		var sun_scr := gm.get_canvas_transform() * Vector2(1160.0, 350.0)
		_send_touch(vp, 0, sun_scr, true)
		_send_touch(vp, 0, sun_scr, false)
		_send_left_click(vp, sun_scr)
		await tree.process_frame
		sun_guard_ok = hud.selected_slot == 0
		# Clear suns and advance past pickup guard window, then tap true blank outside lawn
		if is_instance_valid(sun): sun.queue_free()
		MobileTouchHelper._last_pickup_ms = -9999
		await tree.process_frame
		var blank_w := Vector2(1140.0, 220.0)
		var blank_s := gm.get_canvas_transform() * blank_w
		blank_cancel_ok = MobileTouchHelper.try_cancel_on_blank_tap(gm, blank_w, blank_s) and hud.selected_slot == -1
		# Roof zen lawn bounds check
		gm.grid_manager.is_roof_layout = true
		RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
		var zc := gm.zen_tool_controller
		var in_roof := RoofLayoutHelper.cell_center(4, 0)
		var out_roof := Vector2(1140.0, 220.0)
		roof_zen_ok = zc._is_in_lawn(in_roof) and (not zc._is_in_lawn(out_roof))
		zc.active_tool = "water"
		var z_cancel := MobileTouchHelper.try_cancel_on_blank_tap(gm, out_roof, gm.get_canvas_transform() * out_roof)
		roof_zen_ok = roof_zen_ok and z_cancel and zc.active_tool == ""
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, sun_guard_ok and blank_cancel_ok and roof_zen_ok,
		"AM-25G: 草坪外点阳光防误取消、真空白区取消、屋顶园艺边界与空白取消一致",
		"sun=%s blk=%s roof=%s" % [str(sun_guard_ok), str(blank_cancel_ok), str(roof_zen_ok)])


static func _test_am25h_hint_lane_and_counter_avoidance(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	rd.call("start_brain_run", "minimalist", ["peashooter", "sunflower"], "day_frontyard", "normal", 4127)
	for item: String in ["gold_watering_can", "zen_fertilizer", "zen_bug_spray", "folding_planter"]:
		if item not in rd.owned_items: rd.owned_items.append(item)
	var gm := await r.call("_spawn_game") as GameManager
	var base_ok := false
	var avoid_ok := false
	var dbg := ""
	if gm != null:
		await tree.process_frame
		await tree.process_frame
		var hud := gm.hud as HUD
		var tr_closed := MobileToolRailHelper.get_occupied_rect(hud)
		var lane_closed := BattleHintLaneHelper.get_lane_rect(hud)
		var mini := hud._minimalist_pill
		base_ok = mini != null and mini.visible and (not Rect2(lane_closed.position, Vector2(lane_closed.size.x, 150.0)).intersects(tr_closed))
		# Open 2x2 pouch so popup pushes upward into hint lane area
		hud.set_meta("_zen_pouch_open", true)
		MobileToolRailHelper.sync_rail(hud)
		BattleHintLaneHelper.layout(hud)
		HudWidgetHelper.apply_mobile_counter_layout(hud)
		await tree.process_frame
		var tr_open := MobileToolRailHelper.get_occupied_rect(hud)
		var lane_open := BattleHintLaneHelper.get_lane_rect(hud)
		var lane_box := Rect2(lane_open.position, Vector2(lane_open.size.x, 150.0))
		avoid_ok = (not lane_box.intersects(tr_open)) and (not mini.get_global_rect().intersects(tr_open))
		dbg = "mv=%s trc=%s lc=%s tro=%s lo=%s mr=%s" % [str(mini.visible), str(tr_closed), str(lane_closed), str(tr_open), str(lane_open), str(mini.get_global_rect())]
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, base_ok and avoid_ok,
		"AM-25H: 极简计数条与情报卡仅在相交时向左避让右侧工具栏（含2x2园艺袋展开）",
		"base=%s avoid=%s %s" % [str(base_ok), str(avoid_ok), dbg])
