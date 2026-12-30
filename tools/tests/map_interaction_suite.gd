extends RefCounted

## 远征路线图移动端交互重构专项回归测试（16 项契约）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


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


static func _spawn_map(tree: SceneTree, act_idx: int = 1) -> LevelSelectUI:
	var rd: Node = tree.root.get_node("RunData")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9021)
	if act_idx == 4:
		rd.set("max_acts", 4)
		rd.set("current_act", 4)
		rd.set("current_map", {})
	rd.call("ensure_map_initialized")
	var ls := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	tree.root.add_child(ls)
	await tree.process_frame
	await tree.process_frame
	return ls


static func _make_synthetic_dag() -> Dictionary:
	var s := MapNode.new(); s.node_id = "s"; s.node_type = MapNode.NodeType.START; s.col = 0; s.row = 1
	var e := MapNode.new(); e.node_id = "e"; e.node_type = MapNode.NodeType.ELITE; e.col = 1; e.row = 0; e.is_available = true
	var b := MapNode.new(); b.node_id = "b"; b.node_type = MapNode.NodeType.BATTLE; b.col = 1; b.row = 2; b.is_available = true
	var shop1 := MapNode.new(); shop1.node_id = "sh1"; shop1.node_type = MapNode.NodeType.SHOP; shop1.col = 2; shop1.row = 0
	var shop2 := MapNode.new(); shop2.node_id = "sh2"; shop2.node_type = MapNode.NodeType.SHOP; shop2.col = 2; shop2.row = 2
	var rest1 := MapNode.new(); rest1.node_id = "r1"; rest1.node_type = MapNode.NodeType.REST; rest1.col = 2; rest1.row = 1
	var boss := MapNode.new(); boss.node_id = "bo"; boss.node_type = MapNode.NodeType.BOSS; boss.col = 3; boss.row = 1
	s.connected_nodes = [e, b]
	e.connected_nodes = [shop1, rest1]
	b.connected_nodes = [shop2]
	shop1.connected_nodes = [boss]
	rest1.connected_nodes = [boss]
	shop2.connected_nodes = [boss]
	return {
		"map_data": [[s], [e, b], [shop1, rest1, shop2], [boss]],
		"start": s, "elite": e, "battle": b, "shop1": shop1, "shop2": shop2, "rest1": rest1, "boss": boss,
	}


static func run(r: Node) -> void:
	print("\n---------- MI. 远征路线图移动端交互专项 ----------")
	var tree: SceneTree = r.get_tree()
	var vp: Viewport = tree.root
	PlatformProfile.set_mobile_preview(true)
	MobileViewportHelper.reset_back_state()

	await _test_touch_drag_and_inertia(r, tree, vp)
	await _test_no_mobile_double_tap_and_desktop_dblclick(r, tree)
	await _test_scout_corridor_and_back_layers(r, tree)
	await _test_act4_nav_and_save_integrity(r, tree)
	await _test_zero_rebuild_filter_dp_and_wide(r, tree)

	PlatformProfile.reset_override()
	MobileViewportHelper.reset_back_state()
	RunSaveService.clear_save()
	tree.root.get_node("RunData").call("reset_run")
	await tree.process_frame


static func _test_touch_drag_and_inertia(r: Node, tree: SceneTree, vp: Viewport) -> void:
	var ls: LevelSelectUI = await _spawn_map(tree, 1)
	var sc: ScrollContainer = MapScrollHelper.get_scroll(ls.map_container)
	var gest: TouchScrollGestureController = MapScrollHelper.get_gesture(ls.map_container)
	var boss_n: MapNode = MapNavOverlayHelper.find_boss_node(ls.map_data)
	var cur_n: MapNode = RunData.get_current_map_node()
	var elite_n: MapNode = null
	for layer_v in ls.map_data:
		for nv in (layer_v as Array):
			var mn := nv as MapNode
			if mn != null and mn.node_type == MapNode.NodeType.ELITE:
				elite_n = mn; break
		if elite_n != null: break

	# 1. Drag starting directly on Start/Normal/Elite/Boss buttons scrolls without selecting
	var drag_types_ok := true
	for target_n: MapNode in [cur_n, (ls.map_data[1] as Array)[0] as MapNode, elite_n, boss_n]:
		if target_n == null or not ls.node_buttons.has(target_n):
			continue
		var btn: Button = ls.node_buttons[target_n] as Button
		MapScrollHelper.focus_on_x(ls.map_container, (ls._cached_centers[target_n] as Vector2).x, false, 0.5)
		await tree.process_frame
		var pt: Vector2 = btn.get_global_rect().get_center()
		var sx0: int = sc.scroll_horizontal
		var dir_x: float = 1.0 if target_n == boss_n else -1.0
		ls.pinned_node = null; ls.preview_node = null
		_send_touch(vp, 0, pt, true)
		_send_drag(vp, 0, pt + Vector2(40.0 * dir_x, 0.0), Vector2(40.0 * dir_x, 0.0))
		_send_drag(vp, 0, pt + Vector2(110.0 * dir_x, 0.0), Vector2(70.0 * dir_x, 0.0))
		_send_touch(vp, 0, pt + Vector2(110.0 * dir_x, 0.0), false)
		await tree.process_frame
		var moved: bool = (sc.scroll_horizontal < sx0) if dir_x > 0.0 else (sc.scroll_horizontal > sx0)
		if (not moved) or ls.pinned_node != null or ls.preview_node != null:
			drag_types_ok = false
		if gest != null:
			gest.stop_inertia()
	_ok(r, drag_types_ok and gest != null and sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER,
		"MI-1: 从普通/精英/首领节点按钮上起拖可顺畅滚屏且不误选，移动端隐藏原生滚动条")

	# 2. Drag past slop and return to origin does NOT click
	var avail_n: MapNode = (ls.map_data[1] as Array)[0] as MapNode
	MapScrollHelper.focus_on_x(ls.map_container, (ls._cached_centers[avail_n] as Vector2).x, false, 0.35)
	await tree.process_frame
	var apt: Vector2 = (ls.node_buttons[avail_n] as Button).get_global_rect().get_center()
	ls.pinned_node = null; ls.preview_node = null
	_send_touch(vp, 0, apt, true)
	_send_drag(vp, 0, apt + Vector2(-36, 0), Vector2(-36, 0))
	_send_drag(vp, 0, apt, Vector2(36, 0))
	_send_touch(vp, 0, apt, false)
	await tree.process_frame
	_ok(r, ls.pinned_node == null and ls.preview_node == null, "MI-2: 拖出超过 12px 后返回原位仍禁止触发点击")

	# 3. Touching during active inertia stops scroll and does NOT select
	gest._velocity = 320.0; gest._inertia_left = 0.30; gest.set_process(true)
	_send_touch(vp, 0, apt, true)
	_send_touch(vp, 0, apt, false)
	await tree.process_frame
	_ok(r, gest._inertia_left == 0.0 and ls.pinned_node == null and ls.preview_node == null,
		"MI-3: 惯性滑动期间第一次按下仅停止滑动，不选中节点")

	# 9. Vertical scroll inside InspectorPanel._zombie_scroll does NOT move MapScroll
	ls._on_node_clicked(avail_n)
	await tree.process_frame
	var zsc: ScrollContainer = ls.inspector_panel._zombie_scroll
	var zpt: Vector2 = zsc.get_global_rect().get_center()
	var sx_before_z: int = sc.scroll_horizontal
	_send_touch(vp, 0, zpt, true)
	_send_drag(vp, 0, zpt + Vector2(-60, -80), Vector2(-60, -80))
	_send_touch(vp, 0, zpt + Vector2(-60, -80), false)
	await tree.process_frame
	_ok(r, sc.scroll_horizontal == sx_before_z, "MI-9: 情报栏内滑动敌人列表不会带动地图滚屏")

	# 10. Two-finger simultaneous touch cancels tap and does NOT select
	ls._clear_pinned_node()
	await tree.process_frame
	apt = (ls.node_buttons[avail_n] as Button).get_global_rect().get_center()
	_send_touch(vp, 0, apt, true)
	_send_touch(vp, 1, apt + Vector2(24, 0), true)
	_send_touch(vp, 1, apt + Vector2(24, 0), false)
	_send_touch(vp, 0, apt, false)
	await tree.process_frame
	_ok(r, ls.pinned_node == null and ls.preview_node == null, "MI-10: 双指同时触摸节点不误选、不误进关")

	# 11. Starting drag interrupts active auto-scroll tween immediately
	MapScrollHelper.focus_on_x(ls.map_container, 1400.0, true, 0.5)
	var was_auto: bool = MapScrollHelper.is_auto_scrolling(ls.map_container)
	var mp: Vector2 = ls.map_container.get_global_rect().get_center()
	_send_touch(vp, 0, mp, true)
	var stopped_auto: bool = not MapScrollHelper.is_auto_scrolling(ls.map_container)
	_send_touch(vp, 0, mp, false)
	_ok(r, was_auto and stopped_auto, "MI-11: 快捷定位自动滚动期间手指触摸立即打断自动滚屏")

	ls.queue_free()
	await tree.process_frame


static func _test_no_mobile_double_tap_and_desktop_dblclick(r: Node, tree: SceneTree) -> void:
	# 4. Mobile rapid consecutive taps NEVER launch
	var ls: LevelSelectUI = await _spawn_map(tree, 1)
	var avail_n: MapNode = (ls.map_data[1] as Array)[0] as MapNode
	var launched: Array[bool] = [false]
	ls.inspector_panel.launch_requested.connect(func(_n: MapNode) -> void: launched[0] = true)
	var orig_pending: Variant = RunData.current_map.get("pending_node", null)
	ls._on_node_clicked(avail_n)
	ls._on_node_clicked(avail_n)
	ls._on_node_clicked(avail_n)
	await tree.process_frame
	var mob_no_launch: bool = (not launched[0]) and RunData.current_map.get("pending_node", null) == orig_pending and ls.get_node_or_null("SeedChooserOverlay") == null
	_ok(r, mob_no_launch, "MI-4: 移动端连续快速点击同一可选节点绝不直接进关")

	# 14. Desktop hover highlights, wheel scrolls, slow repeat-click blocked, rapid double-click launches
	PlatformProfile.set_mobile_preview(false)
	ls._clear_pinned_node()
	ls._render_map()
	await tree.process_frame
	var sc: ScrollContainer = MapScrollHelper.get_scroll(ls.map_container)
	var wheel := InputEventMouseButton.new(); wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN; wheel.pressed = true
	var sx0: int = sc.scroll_horizontal
	MapScrollHelper._on_canvas_gui_input(wheel, sc, MapScrollHelper.get_canvas(ls.map_container))
	var wheel_ok: bool = sc.scroll_horizontal > sx0
	ls._on_node_hover_changed(avail_n, true)
	var hov_ok: bool = _count_preview_edges(ls) > 0
	ls._on_node_hover_changed(avail_n, false)
	var shop_or_battle: MapNode = avail_n
	shop_or_battle.node_type = MapNode.NodeType.EVENT
	shop_or_battle.event_id = "dave_slot_machine"
	ls._on_node_clicked(shop_or_battle)
	ls._last_click_ms = Time.get_ticks_msec() - 600
	ls._on_node_clicked(shop_or_battle)
	var slow_blocked: bool = not ls._event_overlay.visible
	ls._last_click_ms = Time.get_ticks_msec()
	ls._on_node_clicked(shop_or_battle)
	var fast_launched: bool = ls._event_overlay.visible
	_ok(r, wheel_ok and hov_ok and slow_blocked and fast_launched,
		"MI-14: PC 端保留滚轮/悬停预览，慢速复点不误进，350ms 内双击可快速进入",
		"whl=%s hov=%s slow=%s fast=%s" % [str(wheel_ok), str(hov_ok), str(slow_blocked), str(fast_launched)])

	PlatformProfile.set_mobile_preview(true)
	ls.queue_free()
	await tree.process_frame


static func _test_scout_corridor_and_back_layers(r: Node, tree: SceneTree) -> void:
	var ls: LevelSelectUI = await _spawn_map(tree, 1)
	var syn: Dictionary = _make_synthetic_dag()
	var s: MapNode = syn["start"] as MapNode
	var e: MapNode = syn["elite"] as MapNode
	var b: MapNode = syn["battle"] as MapNode
	var sh2: MapNode = syn["shop2"] as MapNode
	var boss: MapNode = syn["boss"] as MapNode
	ls.map_data = syn["map_data"] as Array
	RunData.current_map["current_node"] = s
	ls._reachable_from_current = MapRouteGraphHelper.collect_reachable(s)
	ls._render_map()
	await tree.process_frame

	# 5. Select Elite, then scout off-branch Shop2
	ls._on_node_clicked(e)
	var down_e: int = _count_preview_edges(ls)
	ls._on_node_clicked(sh2)
	var scout_ok: bool = (
		ls.pinned_node == e
		and ls.preview_node == sh2
		and ls.inspector_panel._launch_btn.text == "返回当前规划"
		and not ls.inspector_panel._launch_btn.disabled
		and ("不经过此节点" in ls.inspector_panel._tip_label.text)
		and _count_preview_edges(ls) > 0
	)
	ls.inspector_panel._launch_btn.pressed.emit()
	await tree.process_frame
	var restored_ok: bool = (ls.preview_node == null and ls.pinned_node == e and ls.inspector_panel.is_detail_unlocked())
	_ok(r, scout_ok and restored_ok,
		"MI-5: 选中精英后侦察跨分支商店，保留精英锁定、显示偏离提示与返回当前规划按钮并高亮反向路径")

	# 6. Scouting unreachable node keeps pinned intact and marks unreachable
	var unreach := MapNode.new(); unreach.node_id = "off"; unreach.node_type = MapNode.NodeType.SHOP; unreach.col = 2
	ls._on_node_clicked(unreach)
	var off_ok: bool = (ls.pinned_node == e and ls.preview_node == unreach and not ls._reachable_from_current.has(unreach) and "已偏离" in ls.inspector_panel._title_label.text and ls.inspector_panel._launch_btn.text == "返回当前规划")
	ls._clear_preview_node()
	_ok(r, off_ok, "MI-6: 侦察不可达节点保留当前锁定，标明已偏离且不显示可进入状态")

	# 7. Switching route updates downstream highlight accurately without recreating buttons
	var e_btn: Button = ls.node_buttons[e] as Button
	ls._on_node_clicked(b)
	var down_b_same: bool = (ls.node_buttons[e] == e_btn and is_instance_valid(e_btn))
	var corr_ok: bool = ls._downstream_of_inspected.has(sh2) and not ls._downstream_of_inspected.has(syn["shop1"]) and down_e > 0
	_ok(r, down_b_same and corr_ok, "MI-7: 切换可选路线实时更新下游青色分支且不重建按钮")

	# 8. Layered Android Back closes strictly 1 layer per press
	ls._on_filter_selected(MapNode.NodeType.SHOP)
	ls._on_node_clicked(boss)
	var filter_pop := ls.map_frame.get_node("MapNavOverlay/MapFilterPopover") as Control
	filter_pop.visible = true
	MapLayoutAndChromeHelper.toggle_header_popover(ls, ls.header_panel.get_node("ClockPill") as Control, "测试浮卡")
	await tree.process_frame

	MobileViewportHelper.reset_back_state()
	ls.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var b1 := ls.get_node_or_null("HeaderInfoPopover") == null and filter_pop.visible
	MobileViewportHelper.reset_back_state()
	ls.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var b2 := (not filter_pop.visible) and ls.preview_node == boss
	MobileViewportHelper.reset_back_state()
	ls.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var b3 := ls.preview_node == null and ls.pinned_node == b
	MobileViewportHelper.reset_back_state()
	ls.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var b4 := ls.pinned_node == null and ls.active_filter_type == MapNode.NodeType.SHOP
	MobileViewportHelper.reset_back_state()
	ls.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var b5 := ls.active_filter_type == -1 and ls.is_inside_tree()
	_ok(r, b1 and b2 and b3 and b4 and b5,
		"MI-8: 安卓返回键严格逐层收起：顶部浮卡→筛选浮层→远期侦察→情报栏→激活筛选",
		"b=%s/%s/%s/%s/%s" % [str(b1), str(b2), str(b3), str(b4), str(b5)])

	ls.queue_free()
	await tree.process_frame


static func _test_act4_nav_and_save_integrity(r: Node, tree: SceneTree) -> void:
	# 12. Act 4 hides jump pills & edge fades when fully visible
	var ls4: LevelSelectUI = await _spawn_map(tree, 4)
	await tree.process_frame
	var jc: Control = ls4.map_frame.get_node("MapNavOverlay/JumpCurBtn") as Control
	var jb: Control = ls4.map_frame.get_node("MapNavOverlay/JumpBossBtn") as Control
	var lf: Control = ls4.map_frame.get_node("MapNavOverlay/LeftEdgeFade") as Control
	var rf: Control = ls4.map_frame.get_node("MapNavOverlay/RightEdgeFade") as Control
	_ok(r, not jc.visible and not jb.visible and not lf.visible and not rf.visible,
		"MI-12: 第四幕全图可见时自动隐藏无意义的边缘渐隐与定位胶囊")
	ls4.queue_free()
	await tree.process_frame

	# 13. Repeated remote scouting + save_run does NOT mutate progress
	var ls1: LevelSelectUI = await _spawn_map(tree, 1)
	var cur0: Variant = RunData.current_map.get("current_node", null)
	var pend0: Variant = RunData.current_map.get("pending_node", null)
	var wave0: int = RunData.current_wave
	var hist0: int = RunData.path_history.size()
	for nv in (ls1.map_data[3] as Array):
		ls1._on_node_clicked(nv as MapNode)
	ls1._on_node_clicked((ls1.map_data[ls1.map_data.size() - 1] as Array)[0] as MapNode)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	_ok(r, RunData.current_map.get("current_node", null) == cur0 and RunData.current_map.get("pending_node", null) == pend0 and RunData.current_wave == wave0 and RunData.path_history.size() == hist0,
		"MI-13: 多次远期侦察并存档不会篡改 current_node/pending_node/wave/path_history")
	ls1.queue_free()
	await tree.process_frame


static func _test_zero_rebuild_filter_dp_and_wide(r: Node, tree: SceneTree) -> void:
	# 15. 100 consecutive selections reuse nodes & canvas cleanly
	var ls: LevelSelectUI = await _spawn_map(tree, 1)
	var n_cnt0: int = ls.nodes_layer.get_child_count()
	var p_cnt0: int = ls.path_lines_layer.get_child_count()
	var sample_n: MapNode = (ls.map_data[1] as Array)[0] as MapNode
	var sample_btn: Button = ls.node_buttons[sample_n] as Button
	var far_n: MapNode = (ls.map_data[4] as Array)[0] as MapNode
	for i: int in range(100):
		ls._on_node_clicked(sample_n if (i % 2 == 0) else far_n)
	_ok(r, ls.nodes_layer.get_child_count() == n_cnt0 and ls.path_lines_layer.get_child_count() == p_cnt0 and ls.node_buttons[sample_n] == sample_btn and is_instance_valid(sample_btn),
		"MI-15: 连续选中 100 次节点不重建节点/画布、子节点数恒定")

	# 16. Filter highlights ONLY reachable nodes, DP ranges are single-path exact, and widescreen expands MapFrame
	var syn: Dictionary = _make_synthetic_dag()
	var off_shop := MapNode.new(); off_shop.node_id = "dead_shop"; off_shop.node_type = MapNode.NodeType.SHOP; off_shop.col = 2
	(syn["map_data"][2] as Array).append(off_shop)
	ls.map_data = syn["map_data"] as Array
	RunData.current_map["current_node"] = syn["start"] as MapNode
	ls._reachable_from_current = MapRouteGraphHelper.collect_reachable(syn["start"] as MapNode)
	ls._clear_pinned_node()
	ls._render_map()
	ls._on_filter_selected(MapNode.NodeType.SHOP)
	var reach_shop_btn: Button = ls.node_buttons[syn["shop1"]] as Button
	var dead_shop_btn: Button = ls.node_buttons[off_shop] as Button
	var filter_ok: bool = reach_shop_btn.modulate.is_equal_approx(Color.WHITE) and dead_shop_btn.modulate.a < 0.5
	var ranges: Array[Dictionary] = MapRouteGraphHelper.compute_route_resource_ranges(syn["start"] as MapNode, ls.map_data)
	var shop_range_ok := false
	for rd: Dictionary in ranges:
		if int(rd["type"]) == MapNode.NodeType.SHOP:
			shop_range_ok = (int(rd["min"]) == 0 and int(rd["max"]) == 1)
	var wide_m: Dictionary = MapLayoutAndChromeHelper.compute_stage_metrics(null)
	var fake_vp_ok: bool = float(wide_m["full_w"]) == 1240.0
	_ok(r, filter_ok and shop_range_ok and fake_vp_ok,
		"MI-16: 筛选仅提亮可达节点、单路径 DP 不累加互斥分支商店(0~1)",
		"flt=%s dp=%s" % [str(filter_ok), str(shop_range_ok)])

	ls.queue_free()
	await tree.process_frame


static func _count_preview_edges(ls: LevelSelectUI) -> int:
	if ls.path_lines_layer.get_child_count() == 0:
		return 0
	var cnt := 0
	var canvas := ls.path_lines_layer.get_child(0)
	for ed in (canvas.get("edges") as Array):
		if str((ed as Dictionary).get("kind", "")) == "future_preview":
			cnt += 1
	return cnt
