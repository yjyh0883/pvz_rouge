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

	# Right-side cards must never occupy the same mobile lane simultaneously.
	var lane_ok: bool = false
	if lht_node != null and hud_n.terrain_hint_panel != null:
		var terrain_panel: TerrainHintPanel = hud_n.terrain_hint_panel
		terrain_panel.dismiss_all()
		terrain_panel._add_hint_card(TerrainRule.TerrainType.POWER_TILE, TerrainRule.get_terrain_meta(TerrainRule.TerrainType.POWER_TILE), 4.5)
		var auto_card: Control = terrain_panel.get_child(0) as Control
		var auto_tw: Tween = auto_card.get_meta("auto_tw") as Tween
		lht_node._pending_queue.append({"title": "首领", "body": "遭遇说明", "accent": Color.GOLD, "icon_tex": null})
		lht_node._show_next()
		var auto_wait: bool = lht_node.visible and not terrain_panel.visible and not auto_tw.is_running()
		terrain_panel.show_inspect_card(TerrainRule.TerrainType.SUN_TILE)
		var toast_tw: Tween = lht_node._active_card.get_meta("auto_tw") as Tween
		var manual_first: bool = terrain_panel.visible and not lht_node.visible and not toast_tw.is_running()
		terrain_panel.hide_inspect_card()
		var resume_toast: bool = lht_node.visible and not terrain_panel.visible and toast_tw.is_running()
		lht_node.advance_current_hint_for_test()
		await tree.create_timer(0.25, true, false, true).timeout
		BattleHintLaneHelper.sync(hud_n)
		lane_ok = auto_wait and manual_first and resume_toast and terrain_panel.visible and auto_card.visible and auto_tw.is_running()
		terrain_panel.dismiss_all()
	ok.call(lane_ok, "移动端首遇提示与地形说明共用单列，手动查看优先且隐藏计时暂停后恢复")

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

	# 8. Plan A: Desktop unified top-right single lane + mutual exclusion + tween pause/resume
	var thp_plan: TerrainHintPanel = hud_n.terrain_hint_panel
	var desktop_lane_ok: bool = false
	var digest_ok: bool = false
	var single_terrain_ok: bool = false
	var potion_excl_ok: bool = false
	var toast_close_badge_ok: bool = false
	var no_auto_terrain_ok: bool = false
	var short_tap_blocked_ok: bool = false
	var long_press_merged_ok: bool = false
	var potion_warn_multi_ok: bool = false
	var guide_once_ok: bool = false
	if thp_plan != null and lht_node != null and gm.grid_manager != null:
		PlatformProfile.set_mobile_preview(false)
		HudLayoutHelper.apply_top_bar_layout(hud_n)
		await tree.process_frame
		thp_plan.dismiss_all()
		lht_node._pending_queue.clear()
		if lht_node._active_card != null and is_instance_valid(lht_node._active_card):
			lht_node.advance_current_hint_for_test()
		var pos_match: bool = thp_plan.position.x >= 960.0 and thp_plan.position.is_equal_approx(lht_node.position)
		thp_plan._add_hint_card(TerrainRule.TerrainType.POWER_TILE, TerrainRule.get_terrain_meta(TerrainRule.TerrainType.POWER_TILE), 4.5)
		var d_auto: Control = thp_plan.get_child(0) as Control
		var d_auto_tw: Tween = d_auto.get_meta("auto_tw") as Tween
		lht_node._pending_queue.append({"title": "桌面首遇", "body": "互斥验证", "accent": Color.GOLD, "icon_tex": null})
		lht_node._show_next()
		var d_wait: bool = lht_node.visible and (not thp_plan.visible) and (not d_auto_tw.is_running())
		thp_plan.show_inspect_card(TerrainRule.TerrainType.SUN_TILE)
		var d_toast_tw: Tween = lht_node._active_card.get_meta("auto_tw") as Tween
		var d_insp: bool = thp_plan.visible and (not lht_node.visible) and (not d_toast_tw.is_running())
		thp_plan.hide_inspect_card()
		var d_resume: bool = lht_node.visible and (not thp_plan.visible) and d_toast_tw.is_running()
		lht_node.advance_current_hint_for_test()
		desktop_lane_ok = pos_match and d_wait and d_insp and d_resume
		await tree.create_timer(0.25, true, false, true).timeout
		thp_plan.dismiss_all()

		# 8b. Multi-terrain first-time digest card vs single unseen terrain
		var saved_terrains: Array[int] = []
		for c_v: Variant in gm.grid_manager.cells:
			var cc: Cell = c_v as Cell
			saved_terrains.append(cc.terrain_type if cc != null else TerrainRule.TerrainType.GRASS)
			if cc != null:
				cc.terrain_type = TerrainRule.TerrainType.GRASS
		(gm.grid_manager.get_cell(0, 0) as Cell).terrain_type = TerrainRule.TerrainType.POWER_TILE
		(gm.grid_manager.get_cell(0, 1) as Cell).terrain_type = TerrainRule.TerrainType.SUN_TILE
		(gm.grid_manager.get_cell(0, 2) as Cell).terrain_type = TerrainRule.TerrainType.LAVA_TILE
		SaveService.reset_seen_terrains()
		var first_multi: Array[String] = thp_plan.show_first_time_hints(gm.grid_manager)
		var cnt_digest: int = thp_plan.get_active_card_count()
		var d_card: PanelContainer = thp_plan.get_child(0) as PanelContainer if thp_plan.get_child_count() > 0 else null
		var d_has_widgets: bool = d_card != null and d_card.find_child("CloseBtn", true, false) != null and d_card.find_child("AutoDismissBar", true, false) != null
		var second_multi: Array[String] = thp_plan.show_first_time_hints(gm.grid_manager)
		digest_ok = first_multi.size() == 3 and cnt_digest == 1 and d_has_widgets and second_multi.is_empty() and thp_plan.get_active_card_count() == 0
		thp_plan.dismiss_all()

		(gm.grid_manager.get_cell(0, 0) as Cell).terrain_type = TerrainRule.TerrainType.ICE
		(gm.grid_manager.get_cell(0, 1) as Cell).terrain_type = TerrainRule.TerrainType.GRASS
		(gm.grid_manager.get_cell(0, 2) as Cell).terrain_type = TerrainRule.TerrainType.GRASS
		SaveService.reset_seen_terrains()
		var first_one: Array[String] = thp_plan.show_first_time_hints(gm.grid_manager)
		single_terrain_ok = first_one == ["ice"] and thp_plan.get_active_card_count() == 1
		thp_plan.dismiss_all()

		# 8c. Potion note mutual exclusion + resume
		lht_node._pending_queue.clear()
		lht_node._pending_queue.append({"title": "毒药互斥", "body": "待恢复", "accent": Color.GOLD, "icon_tex": null})
		lht_node._show_next()
		var p_toast_tw: Tween = lht_node._active_card.get_meta("auto_tw") as Tween
		var p_note: PanelContainer = LawnPotionUiHelper.show_potion_note(hud_n, IZombiePotionCatalog.CATALYST, false)
		var p_same_lane: bool = p_note != null and p_note.position.is_equal_approx(lht_node.position)
		var p_hidden: bool = (not lht_node.visible) and (not p_toast_tw.is_running())
		LawnPotionUiHelper.dismiss_potion_note(hud_n)
		potion_excl_ok = p_same_lane and p_hidden and lht_node.visible and p_toast_tw.is_running()
		lht_node.advance_current_hint_for_test()

		# 8d. LeftHintToast clickable CloseBtn + QueueBadge "+1"
		lht_node._pending_queue.clear()
		lht_node._pending_queue.append({"title": "卡A", "body": "第一张", "accent": Color.GOLD, "icon_tex": null})
		lht_node._pending_queue.append({"title": "卡B", "body": "第二张", "accent": Color.AQUA, "icon_tex": null})
		lht_node._show_next()
		var c_a: PanelContainer = lht_node._active_card
		var qb_a: Label = c_a.find_child("QueueBadge", true, false) as Label if c_a != null else null
		var cb_a: Button = c_a.find_child("CloseBtn", true, false) as Button if c_a != null else null
		var badge_1: bool = qb_a != null and qb_a.visible and qb_a.text == "+1"
		if cb_a != null:
			cb_a.emit_signal("pressed")
		await tree.process_frame
		var c_b: PanelContainer = lht_node._active_card
		var qb_b: Label = c_b.find_child("QueueBadge", true, false) as Label if c_b != null else null
		toast_close_badge_ok = badge_1 and c_b != null and c_b != c_a and (qb_b == null or not qb_b.visible)
		lht_node.advance_current_hint_for_test()

		# 8e. Minimalist finalized spec: no auto terrain popup, strict long-press, merged potion+terrain, multi-cell warning, one-time guide
		# (1) Battle-start initialize does NOT auto-pop terrain cards or bulk-mark seen_terrains
		for c_v: Variant in gm.grid_manager.cells:
			var cc: Cell = c_v as Cell
			if cc != null:
				cc.terrain_type = TerrainRule.TerrainType.GRASS
		(gm.grid_manager.get_cell(1, 2) as Cell).terrain_type = TerrainRule.TerrainType.POWER_TILE
		(gm.grid_manager.get_cell(1, 3) as Cell).terrain_type = TerrainRule.TerrainType.SUN_TILE
		SaveService.reset_seen_terrains()
		thp_plan.dismiss_all()
		hud_n.initialize(gm)
		no_auto_terrain_ok = thp_plan.get_active_card_count() == 0 and (not SaveService.has_seen_terrain("power_tile")) and (not SaveService.has_seen_terrain("sun_tile"))

		# (2) Short tap on terrain/potion & drag > 46px / leaving cell NEVER pop cards
		var prev_state: int = gm.game_state
		gm.game_state = GameManager.GameState.PLAYING
		var lp: Dictionary = {}
		var gp_pow := Vector2i(2, 1)
		var wp_pow: Vector2 = gm.grid_manager.grid_to_world(gp_pow.y, gp_pow.x)
		PreviewDrawHelper.begin_long_press(lp, gm, gp_pow, wp_pow)
		PreviewDrawHelper.tick_long_press(lp, gm, 0.15, wp_pow, PlacementPreview.LONG_PRESS_DURATION, 1)
		PreviewDrawHelper.cancel_long_press(lp, gm)
		var st_terr_ok: bool = thp_plan.get_active_card_count() == 0

		LawnPotionService.reset_battle()
		LawnPotionService._place_entry(gm.grid_manager, gp_pow, IZombiePotionCatalog.CATALYST, false, 0.0)
		PreviewDrawHelper.begin_long_press(lp, gm, gp_pow, wp_pow)
		PreviewDrawHelper.tick_long_press(lp, gm, 0.15, wp_pow, PlacementPreview.LONG_PRESS_DURATION, 1)
		PreviewDrawHelper.cancel_long_press(lp, gm)
		var st_pot_ok: bool = hud_n.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) == null

		PreviewDrawHelper.begin_long_press(lp, gm, gp_pow, wp_pow)
		PreviewDrawHelper.tick_long_press(lp, gm, 0.40, wp_pow + Vector2(60.0, 0.0), PlacementPreview.LONG_PRESS_DURATION, 1)
		var drag_cancel_ok: bool = hud_n.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) == null and (not bool(lp.get("active", false)))

		var gp_other := Vector2i(3, 1)
		var wp_other: Vector2 = gm.grid_manager.grid_to_world(gp_other.y, gp_other.x)
		PreviewDrawHelper.begin_long_press(lp, gm, gp_pow, wp_pow)
		PreviewDrawHelper.tick_long_press(lp, gm, 0.40, wp_other, PlacementPreview.LONG_PRESS_DURATION, 1)
		var leave_cancel_ok: bool = hud_n.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) == null and (not bool(lp.get("active", false)))
		short_tap_blocked_ok = st_terr_ok and st_pot_ok and drag_cancel_ok and leave_cancel_ok

		# (3) Strict 0.35s real-time long press (independent of Engine.time_scale), merged potion+terrain, hold/release, empty grass closes
		var prev_ts: float = Engine.time_scale
		Engine.time_scale = 3.0
		PreviewDrawHelper.begin_long_press(lp, gm, gp_pow, wp_pow)
		PreviewDrawHelper.tick_long_press(lp, gm, 0.20, wp_pow, PlacementPreview.LONG_PRESS_DURATION, 1)
		var not_early: bool = hud_n.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) == null
		PreviewDrawHelper.tick_long_press(lp, gm, 0.16, wp_pow, PlacementPreview.LONG_PRESS_DURATION, 1)
		Engine.time_scale = prev_ts
		var merged_card: PanelContainer = hud_n.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) as PanelContainer
		var merged_sec: Node = merged_card.find_child("MergedTerrainSection", true, false) if merged_card != null else null
		var held_ok: bool = merged_card != null and bool(merged_card.get_meta("_hold_open", false)) and merged_sec != null
		PreviewDrawHelper.cancel_long_press(lp, gm)
		var rel_tw: Tween = merged_card.get_meta("auto_tw", null) as Tween if merged_card != null else null
		var rel_ok: bool = merged_card != null and (not bool(merged_card.get_meta("_hold_open", true))) and rel_tw != null and rel_tw.is_running()
		# Empty grass closes open inspect cards immediately
		PreviewDrawHelper.begin_long_press(lp, gm, Vector2i(4, 2), gm.grid_manager.grid_to_world(2, 4))
		var grass_closed_ok: bool = hud_n.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) == null
		long_press_merged_ok = not_early and held_ok and rel_ok and grass_closed_ok
		LawnPotionService.reset_battle()

		# (4) Shortened potion warnings + multi-cell footprint non-anchor detection + mobile pre-highlight coords
		var short_warns_ok: bool = true
		for pid: String in LawnPotionService.POTION_IDS:
			var wt: String = str(LawnPotionHoverHelper.HOVER_WARN_TEXT.get(pid, ""))
			if wt == "" or wt.length() > 14:
				short_warns_ok = false
		var cob_pd: PlantData = DataRegistry.get_plant("cob_cannon")
		LawnPotionService._place_entry(gm.grid_manager, Vector2i(6, 1), IZombiePotionCatalog.CATALYST, false, 0.0)
		var non_anchor_hits: Array[Dictionary] = LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(5, 1), cob_pd)
		LawnPotionService._place_entry(gm.grid_manager, Vector2i(5, 1), IZombiePotionCatalog.RAGE, true, 10.0)
		var order_hits: Array[Dictionary] = LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(5, 1), cob_pd)
		var active_coords: Array[Vector2i] = LawnPotionService.get_active_coords()
		potion_warn_multi_ok = short_warns_ok and non_anchor_hits.size() == 1 and str(non_anchor_hits[0]["id"]) == IZombiePotionCatalog.CATALYST \
			and order_hits.size() == 2 and str(order_hits[0]["id"]) == IZombiePotionCatalog.RAGE and active_coords.size() == 2
		var pea_pd: PlantData = DataRegistry.get_plant("peashooter")
		var single_rage := LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(5, 1), pea_pd)
		var single_catalyst := LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(6, 1), pea_pd)
		var single_empty := LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(4, 1), pea_pd)
		LawnPotionService.remove_at(Vector2i(6, 1))
		var cleared := LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(6, 1), pea_pd)
		ok.call(single_rage.size() == 1 and str(single_rage[0]["id"]) == IZombiePotionCatalog.RAGE and single_catalyst.size() == 1 and str(single_catalyst[0]["id"]) == IZombiePotionCatalog.CATALYST and single_empty.is_empty() and cleared.is_empty(), "Potion hover: single-cell warning follows hovered potion and clears when removed")
		var null_hits := LawnPotionHoverHelper.find_footprint_potion_hits(gm.grid_manager, Vector2i(5, 1), null)
		var draw_canvas := Node2D.new()
		tree.root.add_child(draw_canvas)
		var draw_hits: Array[Vector2i] = []
		draw_canvas.draw.connect(func() -> void:
			var dh: Array[Vector2i] = LawnPotionHoverHelper.draw_potion_hover_warning(draw_canvas, gm.grid_manager, Vector2i(5, 1), gm.grid_manager.grid_to_world(1, 5), 0.5, pea_pd)
			draw_hits.assign(dh)
		)
		draw_canvas.queue_redraw()
		await tree.process_frame
		draw_canvas.queue_free()
		await tree.process_frame
		ok.call(null_hits.size() == 1 and draw_hits.size() == 1, "Potion hover: single-cell and null PlantData draw_potion_hover_warning succeed with zero error")
		LawnPotionService.reset_battle()
		gm.game_state = prev_state

		# (4b) Onboarding guide mutual exclusion with right hint lane & ordinary toast protection
		hud_n.set_meta(InspectGuideHelper.PENDING_META, 0)
		BattleToastHelper.show_hud_toast(hud_n, "普通战斗提示", Color.YELLOW, 1.0)
		InspectGuideHelper.sync_with_lane(hud_n, true, 100)
		var cap_node: PanelContainer = hud_n.get_node_or_null("HudToastCapsule") as PanelContainer
		var ordinary_kept: bool = cap_node != null and cap_node.visible and hud_n.has_meta(InspectGuideHelper.PENDING_META)
		BattleToastHelper.show_hud_toast(hud_n, InspectGuideHelper.get_guide_text(), Color.YELLOW, 2.0, InspectGuideHelper.GUIDE_TOAST_TAG)
		InspectGuideHelper.sync_with_lane(hud_n, true, 100)
		var guide_dismissed: bool = cap_node != null and not cap_node.visible
		InspectGuideHelper.sync_with_lane(hud_n, false, 100)
		var guide_fired: bool = cap_node != null and cap_node.visible and not hud_n.has_meta(InspectGuideHelper.PENDING_META)
		BattleToastHelper.dismiss_hud_toast_if_tagged(hud_n, InspectGuideHelper.GUIDE_TOAST_TAG)
		ok.call(ordinary_kept and guide_dismissed and guide_fired, "Guide banner strictly yields to right-hand cards without dismissing ordinary battle toasts")

		# (4c) LeftHintToast queue cap (<=3) and dead-zombie skip
		lht_node._pending_queue.clear()
		lht_node._is_showing = false
		lht_node._active_card = null
		for zi: Dictionary in [
			{"title": "A", "body": "a", "zombie_id": "football", "threat": 20},
			{"title": "B", "body": "b", "zombie_id": "zomboni", "threat": 40},
			{"title": "C", "body": "c", "zombie_id": "gargantuar", "threat": 60},
			{"title": "D", "body": "d", "zombie_id": "catapult", "threat": 50},
		]:
			lht_node._enqueue_entry(zi, 1)
		var cap3_ok: bool = lht_node._pending_queue.size() == LeftHintToast.MAX_PENDING_ZOMBIE_HINTS
		var dropped_low: bool = true
		for qi: Dictionary in lht_node._pending_queue:
			if str(qi.get("zombie_id", "")) == "football":
				dropped_low = false
		var z_stub := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
		z_stub.setup(DataRegistry.get_zombie("basic"))
		tree.root.add_child(z_stub)
		var skip_dead_ok: bool = not lht_node._has_live_zombie_in_tree("zomboni")
		z_stub.is_active = false
		z_stub.queue_free()
		lht_node._pending_queue.clear()
		await tree.process_frame
		ok.call(cap3_ok and dropped_low and skip_dead_ok, "LeftHintToast caps pending zombie queue at 3, keeps higher threat, and detects missing live zombies", "cap3=%s drop=%s dead=%s" % [str(cap3_ok), str(dropped_low), str(skip_dead_ok)])

		# (4d) Mobile compact heights: 5-terrain digest <= 300px, 4 potion notes <= 240px with two sections & no generic tip
		PlatformProfile.set_mobile_preview(true)
		var five_entries: Array[Dictionary] = []
		for t_id: int in [TerrainRule.TerrainType.POWER_TILE, TerrainRule.TerrainType.SUN_TILE, TerrainRule.TerrainType.LAVA_TILE, TerrainRule.TerrainType.ICE, TerrainRule.TerrainType.GRAVE]:
			five_entries.append({"type": t_id, "meta": TerrainRule.get_terrain_meta(t_id), "id": str(TerrainRule.get_terrain_meta(t_id).get("id", ""))})
		var d5 := TerrainHintCardHelper.build_digest_card(five_entries, TerrainHintPanel.MOBILE_PANEL_WIDTH, func(_c: PanelContainer) -> void: pass)
		tree.root.add_child(d5)
		await tree.process_frame
		await tree.process_frame
		var d5_h: float = d5.size.y
		var d5_has_lp := false
		for lv: Node in d5.find_children("*", "Label", true, false):
			if "长按" in (lv as Label).text: d5_has_lp = true
		d5.queue_free()
		var pot_cards_ok := true
		var pot_max_h := 0.0
		for pid: String in LawnPotionService.POTION_IDS:
			var pc := LawnPotionUiHelper._build_note_card(pid, IZombiePotionCatalog.get_offer(pid), false, TerrainRule.TerrainType.GRASS, TerrainHintPanel.MOBILE_PANEL_WIDTH, true, func() -> void: pass)
			tree.root.add_child(pc)
			await tree.process_frame
			await tree.process_frame
			pot_max_h = maxf(pot_max_h, pc.size.y)
			var has_z := pc.find_child("ZombieEffectBox", true, false) != null
			var has_p := pc.find_child("PlantEffectBox", true, false) != null
			var no_generic := true
			for lv: Node in pc.find_children("*", "Label", true, false):
				if "低费炮灰" in (lv as Label).text or "气球减半" in (lv as Label).text:
					no_generic = false
			if not (has_z and has_p and no_generic and pc.size.y <= 240.0):
				pot_cards_ok = false
			pc.queue_free()
		await tree.process_frame
		PlatformProfile.reset_override()
		ok.call(d5_h <= 300.0 and d5_has_lp and pot_cards_ok, "Mobile digest (5 tiles <=300px) and potion notes (2 sections, <=240px, no boilerplate)", "d5_h=%.0f pot_max_h=%.0f" % [d5_h, pot_max_h])

		# (5) One-time save-scoped long-press onboarding toast (independent of seen_terrains)
		for c_v: Variant in gm.grid_manager.cells:
			var cc: Cell = c_v as Cell
			if cc != null:
				cc.terrain_type = TerrainRule.TerrainType.GRASS
		SaveService.reset_seen_hints()
		SaveService.reset_seen_terrains()
		var grass_skip: bool = not InspectGuideHelper.try_show_once(hud_n, gm.grid_manager)
		(gm.grid_manager.get_cell(1, 2) as Cell).terrain_type = TerrainRule.TerrainType.POWER_TILE
		var guide_first: bool = InspectGuideHelper.try_show_once(hud_n, gm.grid_manager)
		var guide_second: bool = not InspectGuideHelper.try_show_once(hud_n, gm.grid_manager)
		var terrains_untouched: bool = not SaveService.has_seen_terrain("power_tile")
		PlatformProfile.set_mobile_preview(false)
		var desk_txt_ok: bool = "鼠标左键" in InspectGuideHelper.get_guide_text()
		PlatformProfile.set_mobile_preview(true)
		var mob_txt_ok: bool = "长按" in InspectGuideHelper.get_guide_text()
		PlatformProfile.reset_override()
		guide_once_ok = grass_skip and guide_first and guide_second and terrains_untouched and desk_txt_ok and mob_txt_ok

		for idx: int in range(mini(saved_terrains.size(), gm.grid_manager.cells.size())):
			var rc: Cell = gm.grid_manager.cells[idx] as Cell
			if rc != null:
				rc.terrain_type = saved_terrains[idx]
	ok.call(desktop_lane_ok, "桌面端地板/首遇统一右上角单一阅读栏，严格互斥且暂停/恢复倒计时")
	ok.call(digest_ok and single_terrain_ok, "首次遭遇多新地形合并为1张速览卡并全部标记已读，单新地形显示1张卡")
	ok.call(potion_excl_ok, "毒药便签共用右上角阅读栏，打开时暂停背景提示且关闭后恢复")
	ok.call(toast_close_badge_ok, "LeftHintToast 支持右上角关闭按钮与队列 +N 角标")
	ok.call(no_auto_terrain_ok, "开局初始化不再自动弹出特殊地板速览卡且不批量标记已读地形")
	ok.call(short_tap_blocked_ok, "空手短按地板/魔药、拖拽超46px或移出原格均不误弹详情卡")
	ok.call(long_press_merged_ok, "长按0.35s不受倍速影响，重叠魔药合并所在地形且松开才开始倒计时、点空地即关")
	ok.call(potion_warn_multi_ok, "魔药悬停警告精简短文，多格植物非锚点魔药按吸收顺序预警且活跃坐标可预高亮")
	ok.call(guide_once_ok, "首次长按引导按存档仅触发一次，双端文案区分且不污染 seen_terrains")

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
