extends RefCounted
class_name UiCopyLockSuite

## UI 文案精简与上锁图标视觉规范回归测试（UL-1 ~ UL-4）


static func run(r: Node) -> void:
	print("\n--- [UiCopyLock] 精简文案与上锁图标回归 ---")
	await _test_ul1_main_menu_locks(r)
	await _test_ul2_almanac_locks(r)
	await _test_ul3_map_inspector_locks(r)
	await _test_ul4_copy_hygiene(r)
	PlatformProfile.reset_override()
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_ul1_main_menu_locks(r: Node) -> void:
	PlatformProfile.set_mobile_preview(false)
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	var t_lbl := mm.travel_button.get_node_or_null("CarvedLabel") as Label
	var t_lock := mm.travel_button.get_node_or_null("LockIcon") as TextureRect
	var travel_ok := (not mm.travel_button.disabled) or (t_lbl != null and not ("未解锁" in t_lbl.text) and t_lock != null and t_lock.visible)
	var iz_btn := mm._izombie_slab_btn
	var iz_desk_lock := iz_btn.get_node_or_null("LockIcon") as TextureRect if iz_btn != null else null
	var desk_ok := iz_btn != null and (not iz_btn.disabled) and (iz_desk_lock == null or not iz_desk_lock.visible)

	PlatformProfile.set_mobile_preview(true)
	mm._refresh_save_state()
	var iz_lbl := iz_btn.get_node_or_null("CarvedLabel") as Label if iz_btn != null else null
	var iz_mob_lock := iz_btn.get_node_or_null("LockIcon") as TextureRect if iz_btn != null else null
	var mob_ok := iz_btn != null and iz_btn.disabled and iz_lbl != null and not ("暂未开放" in iz_lbl.text) and iz_mob_lock != null and iz_mob_lock.visible

	mm.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, travel_ok and desk_ok and mob_ok,
		"UL-1: 主菜单无尽旅行与移动端我是僵尸均用 LockIcon 且不含未解锁/暂未开放字样",
		"travel=%s desk=%s mob=%s" % [str(travel_ok), str(desk_ok), str(mob_ok)])


static func _test_ul2_almanac_locks(r: Node) -> void:
	var snap := UnlockService.snapshot_state()
	UnlockService.test_isolate_disk = true
	UnlockService.restore_state({
		"bypass": false,
		"backfilled": true,
		"unlocked": {"plant": {}, "item": {}, "relic": {}},
		"discovered": {"plant": {}, "item": {}, "relic": {}},
		"picks": {"plant": {}, "item": {}, "relic": {}},
		"zombie_kills": {},
		"stats": {},
		"unique_stats": {},
	}, false)

	var p_ov := PlantAlmanacOverlay.new()
	r.get_tree().root.add_child(p_ov)
	var i_ov := ItemAlmanacOverlay.open(r.get_tree().root, 60)
	var r_ov := RelicAlmanacOverlay.open(r.get_tree().root, 60) as ItemAlmanacOverlay
	var z_ov := ZombieAlmanacOverlay.open(r.get_tree().root, 60)
	var w_ov := WeatherAlmanacOverlay.open(r.get_tree().root, 60)
	await r.get_tree().process_frame

	p_ov.select_plant("winter_melon")
	i_ov.select_item("lucky_dice")
	r_ov.select_relic("relic_burn_bridges")
	z_ov.select_zombie("pansidong_queen")
	w_ov.select_weather("blizzard")

	var p_f := p_ov._filter_btns.get("locked") as Button
	var i_f := i_ov._filter_btns.get("locked") as Button
	var r_f := r_ov._filter_btns.get("locked") as Button
	var filters_ok := p_f != null and p_f.text == "" and p_f.icon != null \
		and i_f != null and i_f.text == "" and i_f.icon != null \
		and r_f != null and r_f.text == "" and r_f.icon != null

	var p_lock := p_ov._detail_portrait.get_node_or_null("LockIcon") as TextureRect
	var i_lock := i_ov._detail_icon.get_node_or_null("LockIcon") as TextureRect
	var r_lock := r_ov._detail_icon.get_node_or_null("LockIcon") as TextureRect
	var z_lock := z_ov._detail_portrait.get_node_or_null("LockIcon") as TextureRect
	var w_lock := w_ov._detail_icon.get_node_or_null("LockIcon") as TextureRect
	var z_seen := ZombieAlmanacOverlay.is_zombie_unlocked("pansidong_queen") or UnlockService.get_zombie_kills("pansidong_queen") > 0
	var w_seen := WeatherAlmanacOverlay.is_weather_unlocked("blizzard")
	var details_ok := (not ("未解锁" in p_ov._detail_name.text)) and p_lock != null and p_lock.visible \
		and (not ("未解锁" in i_ov._detail_name.text)) and i_lock != null and i_lock.visible \
		and (not ("未解锁" in r_ov._detail_name.text)) and r_lock != null and r_lock.visible \
		and (not ("未遭遇" in z_ov._detail_tags.text)) and (z_seen or (z_lock != null and z_lock.visible)) \
		and (not ("未初见" in w_ov._detail_tags.text)) and (w_seen or (w_lock != null and w_lock.visible))

	var bb := AlmanacNavBar.format_state_bbcode("plant", "winter_melon")
	var bb_ok := (not ("尚未解锁" in bb)) and (not ("暂未进入卡池" in bb))

	var ach_ov := AchievementsOverlay.open(r.get_tree().root)
	await r.get_tree().process_frame
	var locks_sized_ok := true
	for ov_c in [p_ov, i_ov, r_ov, ach_ov]:
		if ov_c == null: continue
		for lic_v in _find_lock_icons(ov_c):
			var lic := lic_v as TextureRect
			if lic.size.x > 40.0 or lic.size.y > 40.0:
				locks_sized_ok = false
	var tabs_merged_ok := AlmanacNavBar.TABS.size() == 4
	ach_ov.queue_free()

	for ov in [p_ov, i_ov, r_ov, z_ov, w_ov]:
		if ov != null and is_instance_valid(ov):
			ov.queue_free()
	await r.get_tree().process_frame
	UnlockService.test_isolate_disk = false
	UnlockService.restore_state(snap, false)
	_ok(r, filters_ok and details_ok and bb_ok and locks_sized_ok and tabs_merged_ok,
		"UL-2: 统一4页签图鉴(饰品与圣物合并)与成就LockIcon尺寸正确(<=40px)且不含未解锁/未遭遇/未初见文案",
		"flt=%s det=%s bb=%s sz=%s tab=%s" % [str(filters_ok), str(details_ok), str(bb_ok), str(locks_sized_ok), str(tabs_merged_ok)])


static func _find_lock_icons(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node is TextureRect and node.name == "LockIcon":
		out.append(node)
	for ch in node.get_children():
		out.append_array(_find_lock_icons(ch))
	return out


static func _test_ul3_map_inspector_locks(r: Node) -> void:
	var insp := MapNodeInspector.new()
	r.get_tree().root.add_child(insp)
	await r.get_tree().process_frame
	var mn := MapNode.new()
	mn.node_type = MapNode.NodeType.BATTLE
	mn.node_name = "测试战斗"
	mn.is_available = false
	mn.is_visited = false

	insp.inspect_node(mn, false, true)
	var lic := insp.get_node_or_null("LockIcon") as TextureRect
	var reach_ok := insp._state_label.text == "" and lic != null and lic.visible \
		and insp._launch_btn.text == "" and insp._launch_btn.icon != null

	insp.inspect_node(mn, false, false)
	var off_ok := insp._launch_btn.text == "不可前往" and insp._launch_btn.icon == null \
		and (lic == null or not lic.visible)

	insp.queue_free()
	await r.get_tree().process_frame
	_ok(r, reach_ok and off_ok,
		"UL-3: 地图节点情报未到达态显示 LockIcon，偏离态精简为不可前往",
		"reach=%s off=%s" % [str(reach_ok), str(off_ok)])


static func _test_ul4_copy_hygiene(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	var ev_ok := true
	var bad_lbl := ""
	var all_evs: Array = []
	all_evs.append_array(MapEventCatalog.EVENTS)
	all_evs.append_array(MapEventCatalogExt.EVENTS)
	all_evs.append(MapEventCatalog.get_rest_event(rd))
	all_evs.append(MapEventCatalog.get_treasure_event(rd))
	all_evs.append(MinigameCatalog.build_event_payload(rd, RandomNumberGenerator.new()))
	for ev in all_evs:
		for ch in ((ev as Dictionary).get("choices", []) as Array):
			var lbl := str((ch as Dictionary).get("label", ""))
			if ("（" in lbl) or ("(" in lbl) or ("未解锁" in lbl):
				ev_ok = false
				bad_lbl = lbl

	var kb_ok := true
	for entry in SaveService.KEYBIND_ACTIONS:
		var kl := str((entry as Dictionary).get("label", ""))
		if ("（" in kl) or ("(" in kl):
			kb_ok = false
			bad_lbl = kl

	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	HeroSelectWizardHelper.apply_step_visibility(hs, 2, true)
	var hs_ok := hs.start_run_button.text == "摇滚吧！"
	hs.queue_free()

	var pm := (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate() as PauseMenu
	r.get_tree().root.add_child(pm)
	await r.get_tree().process_frame
	var pm_ok := pm.hint_label.text == "" and (not pm.hint_label.visible)
	pm.queue_free()

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4199)
	rd.call("ensure_map_initialized")
	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	r.get_tree().root.add_child(shop)
	await r.get_tree().process_frame
	var shop_ok := shop.next_wave_banner.text != "可锁定保留至下波"
	shop.queue_free()
	await r.get_tree().process_frame

	_ok(r, ev_ok and kb_ok and hs_ok and pm_ok and shop_ok,
		"UL-4: 事件标签/按键标签/选卡出战/暂停提示/商店横幅无多余解释文案",
		"ev=%s kb=%s hs=%s pm=%s shop=%s bad=%s" % [str(ev_ok), str(kb_ok), str(hs_ok), str(pm_ok), str(shop_ok), bad_lbl])


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
