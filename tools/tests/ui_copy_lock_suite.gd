extends RefCounted
class_name UiCopyLockSuite

## UI 文案精简与上锁图标视觉规范回归测试（UL-1 ~ UL-4）


static func run(r: Node) -> void:
	print("\n--- [UiCopyLock] 精简文案与上锁图标回归 ---")
	await _test_ul1_main_menu_locks(r)
	await _test_ul2_almanac_locks(r)
	await _test_ul3_map_inspector_locks(r)
	await _test_ul4_copy_hygiene(r)
	_test_ul5_static_ui_hygiene(r)
	await _test_ul6_platform_copy_and_keybind(r)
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

	var no_dup_top := mm.get_node_or_null("TopAchievementsButton") == null and mm.get_node_or_null("TopAlmanacButton") == null
	var guide_bk := mm.get_node_or_null("TopCoreGuideButton") as Button
	var g_tex_ok := false
	if guide_bk != null:
		for ch in guide_bk.get_children():
			if ch is TextureRect and (ch as TextureRect).texture != null:
				g_tex_ok = true
	var guide_ok := guide_bk != null and guide_bk.visible and guide_bk.position.y >= 480.0 and g_tex_ok and (not guide_bk.get_global_rect().intersects(mm.almanac_button.get_global_rect()))

	mm.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, travel_ok and desk_ok and mob_ok and no_dup_top and guide_ok,
		"UL-1: 主菜单无尽旅行/移动端我是僵尸用 LockIcon，顶部冗余成就与图鉴已删，玩法书位于底部且不与图鉴重叠",
		"travel=%s desk=%s mob=%s nodup=%s guide=%s" % [str(travel_ok), str(desk_ok), str(mob_ok), str(no_dup_top), str(guide_ok)])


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


static func _test_ul5_static_ui_hygiene(r: Node) -> void:
	var violations: Array[String] = []
	var bad_tokens: Array[String] = [
		"ConfirmationDialog.new", "AcceptDialog.new", "PopupMenu.new", "OptionButton.new",
		"extends ConfirmationDialog", "extends AcceptDialog", "extends PopupMenu", "extends OptionButton",
		"👆", "[F9]", "[ESC]", '= "ESC"', ', "ESC"', 'text = "Esc"', '= "Esc"',
	]
	_scan_ui_dir("res://scripts/ui", bad_tokens, violations)
	_ok(r, violations.is_empty(),
		"UL-5: scripts/ui 主流程零 ESC 按钮、零原生弹窗、零保姆式 👆 文案与 [F9] 噪音",
		"; ".join(violations.slice(0, 5)))


static func _scan_ui_dir(dir_path: String, bad_tokens: Array[String], out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while fn != "":
		if fn != "." and fn != "..":
			var full: String = dir_path.path_join(fn)
			if da.current_is_dir():
				_scan_ui_dir(full, bad_tokens, out)
			elif fn.ends_with(".gd") and fn != "i_zombie_preview_dialog.gd":
				var f: FileAccess = FileAccess.open(full, FileAccess.READ)
				if f != null:
					var ln: int = 0
					while not f.eof_reached():
						ln += 1
						var line: String = f.get_line()
						var trimmed: String = line.strip_edges()
						if trimmed.begins_with("#") or trimmed == "":
							continue
						for tok: String in bad_tokens:
							if tok in trimmed:
								out.append("%s:%d(%s)" % [fn, ln, tok])
					f.close()
		fn = da.get_next()
	da.list_dir_end()


static func _test_ul6_platform_copy_and_keybind(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	PlatformProfile.set_mobile_preview(false)
	var d_meta: Dictionary = BrainTraitUiCatalog.get_ui_meta("bipolar")
	var d_body: String = str(((d_meta.get("mechanics", []) as Array)[0] as Dictionary).get("body", ""))
	var desk_bipolar_ok: bool = ("按 R" in str(d_meta.get("flavor", ""))) and ("按 [b]R[/b]" in d_body)

	PlatformProfile.set_mobile_preview(true)
	var m_meta: Dictionary = BrainTraitUiCatalog.get_ui_meta("bipolar")
	var m_body: String = str(((m_meta.get("mechanics", []) as Array)[0] as Dictionary).get("body", ""))
	var mob_bipolar_ok: bool = ("点击切态钮" in str(m_meta.get("flavor", ""))) and ("点击切态钮" in m_body) \
		and (not ("按 R" in str(m_meta.get("flavor", "")))) and (not ("[R]" in m_body))

	var guide: CoreGuideOverlay = CoreGuideOverlay.open(tree.root)
	await tree.process_frame
	var found_touch: bool = false
	var found_hotkey: bool = false
	var found_esc: bool = false
	for lv: Node in guide.find_children("*", "Label", true, false):
		var lt: String = (lv as Label).text.strip_edges()
		if lt == "触控操作": found_touch = true
		if lt == "快捷键": found_hotkey = true
	for bv: Node in guide.find_children("*", "Button", true, false):
		if (bv as Button).text.strip_edges().to_upper() == "ESC": found_esc = true
	var guide_ok: bool = found_touch and (not found_hotkey) and (not found_esc)
	guide.queue_free()
	await tree.process_frame

	PlatformProfile.set_mobile_preview(false)
	var kb_ov: KeybindSettingsOverlay = KeybindSettingsOverlay.new()
	tree.root.add_child(kb_ov)
	await tree.process_frame
	await tree.process_frame
	var kb_modal: PanelContainer = kb_ov.find_child("SettingsModal", true, false) as PanelContainer
	var kb_audio: PanelContainer = kb_ov.find_child("AudioPanel", true, false) as PanelContainer
	var kb_scroll: ScrollContainer = kb_ov.find_child("KeybindScroll", true, false) as ScrollContainer
	var kb_footer: HBoxContainer = kb_ov.find_child("FooterBox", true, false) as HBoxContainer
	var dbg_btn: Button = kb_ov.find_child("DebugPanelButton", true, false) as Button
	var vbar: VScrollBar = kb_scroll.get_v_scroll_bar() if kb_scroll != null else null
	var ra: Rect2 = kb_audio.get_global_rect() if kb_audio != null else Rect2()
	var rs: Rect2 = kb_scroll.get_global_rect() if kb_scroll != null else Rect2()
	var rf: Rect2 = kb_footer.get_global_rect() if kb_footer != null else Rect2()
	var no_kb_ov: bool = kb_audio != null and kb_scroll != null and kb_footer != null \
		and ra.end.y <= rs.position.y + 1.0 and rs.end.y <= rf.position.y + 1.0
	var kb_fit: bool = kb_modal != null and kb_modal.size.y <= 700.0 and (vbar == null or not vbar.visible)
	var kb_dbg_ok: bool = dbg_btn != null and dbg_btn.text == "调试面板"
	var kb_centered: bool = kb_ov.is_in_group("mvh_centered")
	MobileViewportHelper.reset_back_state()
	kb_ov.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var kb_back_ok: bool = kb_ov.is_queued_for_deletion()
	await tree.process_frame
	PlatformProfile.reset_override()
	_ok(r, desk_bipolar_ok and mob_bipolar_ok and guide_ok and no_kb_ov and kb_fit and kb_dbg_ok and kb_centered and kb_back_ok,
		"UL-6: 平台感知文案（双态/速查卡）与 KeybindOverlay 无[F9]/一屏零穿模/返回键关闭",
		"d=%s m=%s guide=%s ov=%s fit=%s dbg=%s ctr=%s back=%s" % [
			str(desk_bipolar_ok), str(mob_bipolar_ok), str(guide_ok),
			str(no_kb_ov), str(kb_fit), str(kb_dbg_ok), str(kb_centered), str(kb_back_ok),
		])


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
