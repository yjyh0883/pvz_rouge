extends RefCounted

static func run(r: Node) -> void:
	var tree := r.get_tree()
	PlatformProfile.set_mobile_preview(true)
	DisplayAdaptService.save_and_apply({"font_preset": "xlarge"}, tree, true)
	var rd: Node = tree.root.get_node("RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4123)
	var hero := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	tree.root.add_child(hero)
	await tree.process_frame
	hero._step2_btn.pressed.emit()
	StarterAlmanacPanel.render_plant_almanac(hero._almanac_panel, "peashooter", hero.selected_brain_id, hero.selected_difficulty_id, hero.selected_plants, DataRegistry)
	await tree.process_frame
	var descs := hero._almanac_panel.find_children("*", "ScrollContainer", true, false)
	var step2_ok := hero._almanac_panel.visible and not descs.is_empty()
	for sc in descs:
		step2_ok = step2_ok and sc.size.x >= 300 and sc.size.y >= 100
	r.call("_ok", step2_ok, "AM-23A: mobile step2 reading scroll")
	hero.queue_free()
	await tree.process_frame
	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	tree.root.add_child(shop)
	await tree.process_frame
	await tree.process_frame
	var controls_ok := shop._logistics_box is GridContainer
	for b in shop._logistics_box.get_children():
		if b is Button:
			controls_ok = controls_ok and shop.stats_panel.get_global_rect().encloses(b.get_global_rect()) and b.size.y >= 40.0 and b.get_theme_font_size("font_size") >= 18
	r.call("_ok",controls_ok,"AM-23K: mobile shop logistics fit in side panel with readable buttons")
	var det := MobileUiInspectHelper.show_shop_offer_detail(shop, {"kind":"plant", "plant_id":"peashooter", "name":"Peashooter", "rarity":"common"})
	await tree.process_frame
	var sd_ok := false
	for sc in det.find_children("*","ScrollContainer",true,false):
		for c in sc.get_children():
			if c is Label:
				sd_ok = c.get_theme_font_size("font_size") >= 19 and sc.size.x >= 600
	r.call("_ok",sd_ok,"AM-23B: mobile shop detail scroll and font")
	shop.queue_free()
	await tree.process_frame
	var reward := (load("res://scenes/ui/reward_select.tscn") as PackedScene).instantiate() as RewardSelectUI
	tree.root.add_child(reward)
	await tree.process_frame
	var card := reward._build_reward_card({"name":"Test reward","description": ("Long reading content. ").repeat(30)}, 0)
	reward.add_child(card)
	await tree.process_frame
	await tree.process_frame
	var rs := card.get_node_or_null("ReadingScroll") as ScrollContainer
	var reward_ok := rs != null and rs.get_v_scroll_bar().max_value > rs.get_v_scroll_bar().page
	r.call("_ok",reward_ok,"AM-23C: long reward text can scroll")
	reward.queue_free()
	await tree.process_frame
	var event := MapEventOverlay.new()
	tree.root.add_child(event)
	var choices: Array = []
	for i in range(4):
		choices.append({"label":"Test choice %d"%i,"effect_desc":("Detailed choice. ").repeat(18),"gold_cost":0,"effect_type":"none"})
	event.open_event({"id":"qa_reading","title":"Test event","desc":("Long event intro. ").repeat(30),"choices":choices})
	await tree.process_frame
	await tree.process_frame
	var cs := event._choices_box.get_parent() as ScrollContainer
	r.call("_ok",cs != null and cs.get_v_scroll_bar().max_value > cs.get_v_scroll_bar().page and event._choices_box.get_child_count()==4,"AM-23D: four long event choices reachable")
	event.queue_free()
	await tree.process_frame
	var alm: Array[CanvasLayer] = [PlantAlmanacOverlay.new(),ZombieAlmanacOverlay.new(),ItemAlmanacOverlay.new(),WeatherAlmanacOverlay.new()]
	for a in alm:
		tree.root.add_child(a)
		await tree.process_frame
		var body_fs := 0
		for child in a.find_children("*","RichTextLabel",true,false):
			body_fs = maxi(body_fs,(child as RichTextLabel).get_theme_font_size("normal_font_size"))
		r.call("_ok",body_fs>=18,"AM-23E: almanac reading style "+str(a.get_script().resource_path))
		a.queue_free()
		await tree.process_frame
	var host := Control.new()
	tree.root.add_child(host)
	BattleToastHelper.show_hud_toast(host, ("Important toast. ").repeat(25))
	await tree.process_frame
	await tree.process_frame
	var capsule := host.get_node("HudToastCapsule") as PanelContainer
	var toast := capsule.get_node("ToastLabel") as Label
	r.call("_ok",toast.get_theme_font_size("font_size")>=21 and capsule.get_global_rect().end.x <= host.get_viewport_rect().size.x+1 and capsule.size.y < 140.0,"AM-23F: long HUD toast stays inside viewport", "rect=%s vp=%s font=%d" % [capsule.get_global_rect(),host.get_viewport_rect(),toast.get_theme_font_size("font_size")])
	host.queue_free()
	await tree.process_frame
	var note := BossNoteOverlay.new()
	tree.root.add_child(note)
	await tree.process_frame
	r.call("_ok",note.find_children("*","ScrollContainer",true,false).size()>=1,"AM-23G: boss note long text scroll")
	note.queue_free()
	await tree.process_frame
	var settlement := BattleSettlementOverlay.new()
	tree.root.add_child(settlement)
	settlement.open_settlement({})
	await tree.process_frame
	var loot := SettlementLootHelper.build_plant_loot_card(settlement, {"plant_id":"peashooter","name":"Test","desc":("Long loot text. ").repeat(25),"star":1,"rarity":"common","sun_cost":100})
	settlement.add_child(loot)
	await tree.process_frame
	await tree.process_frame
	var loot_scroll := loot.get_node_or_null("ReadingScroll") as ScrollContainer
	r.call("_ok",loot_scroll != null and loot_scroll.get_v_scroll_bar().max_value > loot_scroll.get_v_scroll_bar().page,"AM-23H: settlement loot long description scroll")
	var settle_panel := settlement._panel
	var gold_box := settlement._gold_total_lbl.get_parent() as Control
	var exp_box := settlement._exp_total_lbl.get_parent() as Control
	var box_bottom := settlement._bottom_row.get_parent() as Control
	var continue_btn := settlement._continue_btn
	var span_ok := settle_panel.size.y == 540 and gold_box.position.y == 98 and exp_box.position.y == 98
	span_ok = span_ok and box_bottom.position.y == 166 and box_bottom.size.y >= 300 and continue_btn.position.y >= box_bottom.position.y + box_bottom.size.y
	span_ok = span_ok and continue_btn.position.y + continue_btn.size.y < settle_panel.size.y
	var overlay_source := FileAccess.get_file_as_string("res://scripts/ui/battle_settlement_overlay.gd")
	r.call("_ok", span_ok and not overlay_source.contains("build_spire_progress"), "Settlement hides duplicate map progress, retains summaries, loot and continue layout")
	settlement.queue_free()
	await tree.process_frame
	await _test_map_inspector(r)
	var hint := TerrainHintPanel.new()
	tree.root.add_child(hint)
	for terrain in [TerrainRule.TerrainType.POWER_TILE, TerrainRule.TerrainType.SUN_TILE, TerrainRule.TerrainType.LAVA_TILE]:
		var meta: Dictionary = TerrainRule.get_terrain_meta(terrain)
		hint._pending_mobile_hints.append({"type":terrain,"meta":meta,"id":str(meta["id"])})
	hint._show_next_mobile_hint()
	await tree.process_frame
	var queue_ok := hint.get_active_card_count() == 1 and hint._pending_mobile_hints.size() == 2
	var first := hint.get_child(0) as PanelContainer
	hint._dismiss_card(first)
	await tree.create_timer(0.3,true,false,true).timeout
	queue_ok = queue_ok and hint.get_active_card_count() == 1 and hint._pending_mobile_hints.size() == 1
	r.call("_ok",queue_ok,"AM-23L: mobile terrain notices are sequential, not stacked past the tools")
	hint.queue_free()
	await tree.process_frame
	var tray := RelocationTrayBar.new()
	tree.root.add_child(tray)
	tray.setup(null, rd, [{"plant_id":"peashooter","star":1}])
	await tree.process_frame
	await tree.process_frame
	var tray_ok := tray._title_lbl.get_theme_font_size("font_size") >= 20 and tray._panel.position.y + tray._panel.size.y <= MobileViewportHelper.compute_centered_stage_offset(tray.get_viewport()).y + 640.0
	var tray_info := "font=%d panel=%s pos=%s visible=%s" % [tray._title_lbl.get_theme_font_size("font_size"), tray._panel.size, tray._panel.position, str(tray.visible)]
	if tray._cards_box.get_child_count() > 0:
		var tile := tray._cards_box.get_child(0) as Button
		tray_ok = tray_ok and tile.size.x >= 120.0 and tile.size.y >= 84.0
		tray_info += " card=%s" % str(tile.size)
	else: tray_ok = false
	r.call("_ok",tray_ok,"AM-23M: readable travel relocation tray stays above bottom tools",tray_info)
	tray.queue_free()
	await tree.process_frame
	await _test_am23n_to_r(r, rd)
	await _test_pvz1_ui_gates(r, rd)
	rd.call("reset_run")
	DisplayAdaptService.reset_to_defaults(tree, true)
	PlatformProfile.reset_override()


static func _test_am23n_to_r(r: Node, rd: Node) -> void:
	var tree := r.get_tree()
	# AM-23N: BossHpBar mobile sizing and fonts
	var bh := BossHpBar.new()
	tree.root.add_child(bh)
	await tree.process_frame
	var boss_ok := bh._panel != null and bh._panel.size.y <= 56.0 and bh._phase_pill.size.x >= 36.0 and bh._track.size.y >= 24.0 and bh._portrait_bg.size.x >= 44.0 and bh._panel.mouse_filter == Control.MOUSE_FILTER_IGNORE
	boss_ok = boss_ok and bh._name_lbl.get_theme_font_size("font_size") >= 18 and bh._phase_lbl.get_theme_font_size("font_size") >= 18 and bh._hp_lbl.get_theme_font_size("font_size") >= 18
	r.call("_ok", boss_ok, "AM-23N: mobile BossHpBar readable >=18px HP/phase/title with corner pill and headshot medallion", "ph=%.0f pw=%.0f th=%.0f" % [bh._panel.size.y if bh._panel else 0.0, bh._phase_pill.size.x if bh._phase_pill else 0.0, bh._track.size.y if bh._track else 0.0])
	bh.queue_free()
	await tree.process_frame

	# AM-23O: Event views & level-up chips
	var vb := VaseBreakerEventView.new()
	tree.root.add_child(vb)
	var sm := SlotMachineEventView.new()
	tree.root.add_child(sm)
	var t2_host := Control.new()
	tree.root.add_child(t2_host)
	EventTier2PickerHelper.show_picker(t2_host, ["peashooter", "sunflower"], 40, func(_s: String) -> void: pass, func() -> void: pass)
	var chip_host := HBoxContainer.new()
	tree.root.add_child(chip_host)
	LevelUpChipHelper.render_compact_chips(chip_host, func(_c: Dictionary, _col: Color) -> void: pass)
	await tree.process_frame
	var ev_ok := vb._status_lbl.get_theme_font_size("font_size") >= 18 and sm._marquee_lbl.get_theme_font_size("font_size") >= 18
	var sm_scroll := sm.find_child("ReadingScroll", true, false) as ScrollContainer
	ev_ok = ev_ok and sm_scroll != null
	for lv in t2_host.find_children("*", "Label", true, false):
		ev_ok = ev_ok and (lv as Label).get_theme_font_size("font_size") >= 18
	for lv in chip_host.find_children("*", "Label", true, false):
		ev_ok = ev_ok and (lv as Label).get_theme_font_size("font_size") >= 18
	r.call("_ok", ev_ok, "AM-23O: event subviews and level-up chips meet >=18px and slot log scrolls")
	vb.queue_free(); sm.queue_free(); t2_host.queue_free(); chip_host.queue_free()
	await tree.process_frame

	# AM-23P: Shop sub-modals, disabled logistics contrast, SeedChooser
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4124)
	var shop2 := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	tree.root.add_child(shop2)
	await tree.process_frame
	var dis_ok := false
	for b in shop2._logistics_box.get_children():
		if b is Button and b.disabled:
			dis_ok = b.get_theme_color("font_disabled_color").get_luminance() >= 0.80
			break
	var lab_ov := ShopLabModal.open(shop2)
	var t4_ov := Tier4BranchModal.open(shop2, rd, func() -> void: pass)
	rd.call("acquire_item", DataRegistry.get_item("curse_tax_collector"))
	var cu_ov := CurseUiHelper.open_purify_modal(shop2, true, func() -> void: pass)
	await tree.process_frame
	var sub_ok := lab_ov != null and lab_ov.is_in_group("mvh_centered") and t4_ov != null and t4_ov.is_in_group("mvh_centered")
	if cu_ov != null:
		sub_ok = sub_ok and cu_ov.is_in_group("mvh_centered")
	for ov in [lab_ov, t4_ov, cu_ov]:
		if ov != null:
			for lv in ov.find_children("*", "Label", true, false):
				if (lv as Label).get_theme_font_size("font_size") < 18: sub_ok = false
	var sc_ov := SeedChooserOverlay.open_for_node(shop2, null, func(_l: Array[String]) -> void: pass, true)
	await tree.process_frame
	var has_dim_selected := false
	var has_crest_on_pool := false
	for ch in sc_ov._board_grid.get_children():
		if ch is Button and bool(ch.get_meta("pvz_selected_dim", false)):
			var art := ch.get_node_or_null("CardArt") as TextureRect
			var cr := ch.get_node_or_null(PlantTierInfoHelper.CREST_NAME) as Control
			if art != null and art.modulate.r < 0.6 and cr != null and cr.visible and cr.modulate.r >= 0.85:
				has_dim_selected = true
		if ch is Button and ch.get_node_or_null(PlantTierInfoHelper.CREST_NAME) != null:
			has_crest_on_pool = true
	var bank_btn0 := sc_ov._bank_box.get_child(0) as Control if sc_ov._bank_box.get_child_count() > 0 else null
	var bank_crest_ok := bank_btn0 != null and bank_btn0.get_node_or_null(PlantTierInfoHelper.CREST_NAME) != null
	var pea_info := PlantTierInfoHelper.build_detail_data({"plant_id": "peashooter", "star": 2, "exp": 1}, [{"plant_id": "peashooter", "star": 2, "exp": 1}], rd)
	var math_ok := ("+27%" in str(pea_info.get("stats_line", ""))) and ("第Ⅱ幕起" in str(pea_info.get("upgrade_text", "")))
	var pot_pd := DataRegistry.get_plant("flower_pot")
	var pot_m_util := PlantGrowthService.get_tier_stat_mult(2, 1, "flower_pot")
	var pot_hp_pipe := StatPipeline.get_plant_stat(pot_pd, "max_health", 2, 0, 1)
	var pot_hp_base := StatPipeline.get_plant_stat(pot_pd, "max_health", 1, 0, 0)
	var util_sync_ok := pot_hp_base > 0.0 and absf((pot_hp_pipe / pot_hp_base) - pot_m_util) < 0.01
	var sc_ok := sc_ov != null and sc_ov._rock_btn.get_theme_font_size("font_size") >= 20 and sc_ov._advisor_lbl.get_parent() is ScrollContainer and sc_ov.get("_synergy_lbl") == null
	sc_ok = sc_ok and (sc_ov._board_bg is NinePatchRect) and sc_ov._board_bg.size.y >= 560.0 and sc_ov._board_grid.get_child_count() >= SeedChooserRenderer.BOARD_MIN_SLOTS and has_dim_selected and has_crest_on_pool and bank_crest_ok and math_ok and util_sync_ok and sc_ov._backdrop_root.get_node_or_null("ChooserShade") == null
	r.call("_ok", dis_ok and sub_ok and sc_ok, "AM-23P: shop sub-modals, disabled logistics ink and seed chooser readability", "dis=%s sub=%s sc=%s dim=%s cr=%s math=%s util=%s" % [str(dis_ok), str(sub_ok), str(sc_ok), str(has_dim_selected), str(bank_crest_ok and has_crest_on_pool), str(math_ok), str(util_sync_ok)])
	shop2.queue_free()
	await tree.process_frame

	# AM-23Q: Landscape card cost contrast, menu button neutral ink, wave label wood backing
	var pcard := (load("res://scenes/ui/plant_card.tscn") as PackedScene).instantiate() as PlantCard
	tree.root.add_child(pcard)
	pcard.set_plant_data(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	pcard.apply_card_width(106.0, 64.0)
	pcard.set_affordable(true)
	var aff_lum := pcard.cost_label.get_theme_color("font_color").get_luminance()
	pcard.set_affordable(false)
	var unaff_col := pcard.cost_label.get_theme_color("font_color")
	var card_ok := pcard.cost_label.get_theme_font_size("font_size") >= 22 and pcard.cost_label.get_theme_constant("outline_size") == 0 and aff_lum < 0.15 and unaff_col.r > 0.65 and unaff_col.g < 0.25 and (not pcard.star_label.visible) and pcard.get_node_or_null(PlantTierInfoHelper.CREST_NAME) != null
	pcard.queue_free()
	var wm := PvzWaveMeter.new()
	tree.root.add_child(wm)
	await tree.process_frame
	var wm_ok := wm._wave_label != null and wm._wave_label.has_theme_stylebox_override("normal")
	wm.queue_free()
	var hud_scene := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as HUD
	tree.root.add_child(hud_scene)
	await tree.process_frame
	var mc := hud_scene.menu_button.get_theme_color("font_color") if hud_scene.menu_button != null else Color.BLACK
	var menu_ok := hud_scene.menu_button != null and mc.r > 0.85 and mc.b > 0.75
	hud_scene.queue_free()
	await tree.process_frame
	r.call("_ok", card_ok and wm_ok and menu_ok, "AM-23Q: landscape card cost plate contrast, wave wood backing and neutral menu text", "card=%s wm=%s menu=%s" % [str(card_ok), str(wm_ok), str(menu_ok)])

	# AM-23R: 4 almanac filter bars >= 18 and AchievementsOverlay no double scaling
	var alm_ok := true
	for a in [PlantAlmanacOverlay.new(), ZombieAlmanacOverlay.new(), ItemAlmanacOverlay.new(), WeatherAlmanacOverlay.new()]:
		tree.root.add_child(a)
		await tree.process_frame
		for k in a._filter_btns:
			var fb := a._filter_btns[k] as Button
			if fb != null and fb.text != "" and fb.get_theme_font_size("font_size") < 18:
				alm_ok = false
		a.queue_free()
		await tree.process_frame
	var ach := AchievementsOverlay.open(tree.root)
	ach._active_tab = "records"
	ach._render_tab()
	await tree.process_frame
	var ach_ok := true
	for lv in ach.find_children("*", "Label", true, false):
		var fsz := (lv as Label).get_theme_font_size("font_size")
		if fsz < 18 or fsz > 30:
			ach_ok = false
	ach.queue_free()
	await tree.process_frame
	r.call("_ok", alm_ok and ach_ok, "AM-23R: almanac filter bars >=18px and AchievementsOverlay no double-scaled fonts", "alm=%s ach=%s" % [str(alm_ok), str(ach_ok)])
	await _test_pvz_system_overhaul(r)


static func _test_pvz_system_overhaul(r: Node) -> void:
	var tree := r.get_tree()
	var no_esc_ok := true
	var alm_shell_ok := true
	var item_mod_ok := true
	var z_ok := true
	for ov in [PlantAlmanacOverlay.new(), ZombieAlmanacOverlay.new(), ItemAlmanacOverlay.new(), WeatherAlmanacOverlay.new(), AchievementsOverlay.new(), ChallengeHubOverlay.new()]:
		tree.root.add_child(ov)
		await tree.process_frame
		for bv in ov.find_children("*", "Button", true, false):
			if (bv as Button).text.strip_edges() == "ESC":
				no_esc_ok = false
		if ov is PlantAlmanacOverlay or ov is ZombieAlmanacOverlay or ov is ItemAlmanacOverlay or ov is WeatherAlmanacOverlay:
			var bk := ov.get_node_or_null("AlmanacBook") as Control
			var pg := bk.get_node_or_null("ParchmentPage") if bk != null else null
			if bk == null or bk.size.x < 1150.0 or pg == null:
				alm_shell_ok = false
		if ov is ItemAlmanacOverlay:
			var io := ov as ItemAlmanacOverlay
			var test_it: ItemData = null
			for it_v: Variant in DataRegistry.get_all_items():
				var it := it_v as ItemData
				if it != null and not it.stat_mods.is_empty() and UnlockService.is_item_unlocked(it.item_id):
					test_it = it; break
			if test_it == null:
				for it_v: Variant in DataRegistry.get_all_items():
					var it := it_v as ItemData
					if it != null and not it.stat_mods.is_empty():
						test_it = it; break
			if test_it != null:
				io.select_item(test_it.item_id)
				await tree.process_frame
				var txt := io._detail_body.text
				for bad_k: String in ["attack_speed_pct", "plant_hp_pct", "damage_pct", "sun_efficiency", "crit_chance", "harvesting"]:
					if bad_k in txt:
						item_mod_ok = false
				if UnlockService.get_entry_state("item", test_it.item_id) != "locked":
					var found_zh := false
					for mk_v: Variant in test_it.stat_mods:
						if str(StatPipeline.STAT_NAMES.get(str(mk_v), "")) in txt:
							found_zh = true
					item_mod_ok = item_mod_ok and found_zh
		if ov is ZombieAlmanacOverlay:
			var zo := ov as ZombieAlmanacOverlay
			zo.select_zombie("basic")
			await tree.process_frame
			var stage := zo.find_child("StageWindowHost", true, false)
			var mg := zo.find_child("MetricGrid", true, false)
			var metric_txt := zo._detail_body.text
			if mg != null:
				for lv in mg.find_children("*", "Label", true, false):
					metric_txt += (lv as Label).text
			z_ok = stage != null and not ("预算" in metric_txt)
		ov.queue_free()
		await tree.process_frame
	for zid: String in ["basic", "imp", "zomboni"]:
		if ZombiePortraitCropHelper.get_headshot_texture(zid) == null:
			z_ok = false
	r.call("_ok", no_esc_ok and alm_shell_ok, "AM-23S: 6 system/almanac overlays replace ESC with X and expand parchment book", "no_esc=%s shell=%s" % [str(no_esc_ok), str(alm_shell_ok)])
	r.call("_ok", item_mod_ok, "AM-23T: item almanac translates stat_mods with no raw English keys")
	r.call("_ok", z_ok, "AM-23U: zombie headshot crop valid, lawn stage present, no raw budget label")

	var old_dir := MobileSaveBundleService.slots_dir
	MobileSaveBundleService.slots_dir = "user://_test_am23v_slots"
	var sm_ov := SaveManagerOverlay.open(tree.root)
	await tree.process_frame
	var close_b := sm_ov.find_child("CloseBtn", true, false) as Button
	var dis_col := sm_ov._slot_load_btns[0].get_theme_color("font_disabled_color")
	var lum := 0.2126 * dis_col.r + 0.7152 * dis_col.g + 0.0722 * dis_col.b
	MobileSaveBundleService.save_to_slot(1)
	sm_ov.refresh_ui()
	await tree.process_frame
	sm_ov._slot_del_btns[0].pressed.emit()
	await tree.process_frame
	var confirm_ok := sm_ov._slot_del_btns[0].text == "确认清空?" and bool(MobileSaveBundleService.get_slot_summary(1).get("exists", false))
	MobileSaveBundleService.delete_slot(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://_test_am23v_slots"))
	MobileSaveBundleService.slots_dir = old_dir
	var save_ok := close_b != null and close_b.text == "×" and lum >= 0.70 and confirm_ok
	sm_ov.queue_free()
	await tree.process_frame
	r.call("_ok", save_ok, "AM-23V: save manager X close, bright disabled ink, two-tap delete confirm", "lum=%.2f confirm=%s" % [lum, str(confirm_ok)])

	var ch_ov := ChallengeHubOverlay.open(tree.root)
	var ach_ov := AchievementsOverlay.open(tree.root)
	await tree.process_frame
	var poster := ch_ov.find_child("DailyBountyPoster", true, false)
	var copy_b := ch_ov.find_child("CopySeedBtn", true, false)
	var pkt_row := ch_ov.find_child("StarterPacketsRow", true, false)
	var ach_card := ach_ov.find_child("AchCard_first_clear", true, false)
	var rew_strip := ach_card.get_node_or_null("RewardStrip") if ach_card != null else null
	var hub_ok := poster != null and copy_b != null and pkt_row != null and pkt_row.get_child_count() >= 1 and ach_card != null and rew_strip != null
	ch_ov.queue_free()
	ach_ov.queue_free()
	await tree.process_frame
	r.call("_ok", hub_ok, "AM-23W: daily parchment bounty poster, seed packets, and achievement reward strip")


static func _test_map_inspector(r: Node) -> void:
	var tree := r.get_tree()
	var ins := MapNodeInspector.new()
	ins.size = Vector2(384, 628)
	tree.root.add_child(ins)
	var combat := MapNode.new()
	combat.node_type = MapNode.NodeType.ELITE; combat.node_name = "Elite test"
	combat.is_available = true; combat.terrain_preset = "ice_lanes"; combat.time_of_day = "night"
	combat.env_hazard = {"id": "fog", "name": "Heavy fog", "forecast_short": "Fog warning"}
	combat.wave_mod = {"id": "qa", "title": "Elite modifier"}
	for i in range(10):
		combat.zombie_preview.append({"id": "basic", "name": "Long zombie name %d" % i})
	ins.inspect_node(combat, false, true)
	ins._tip_label.text = "Read the tactical explanation without truncation. ".repeat(16)
	await tree.process_frame
	await tree.process_frame
	var env := ins.get_node_or_null("MapEnvironmentScroll") as ScrollContainer
	var desc := ins.get_node_or_null("MapDescriptionScroll") as ScrollContainer
	var rew := ins.get_node_or_null("MapRewardScroll") as ScrollContainer
	var tip := ins._tip_strip.get_node_or_null("MapTipScroll") as ScrollContainer
	var ibtn := ins.get_node_or_null(BattleZombieIntelRenderer.INTEL_BTN_NAME) as Button
	var grid_ok := ins._zombie_grid.columns == 2 and ins._zombie_grid.get_child_count() == BattleZombieIntelRenderer.SIDEBAR_PREVIEW_LIMIT and ibtn != null and ibtn.visible and ibtn.position.y + ibtn.size.y <= 554.0 and ins._zombie_scroll.size.y >= 190.0
	for c in ins._zombie_grid.get_children():
		for lbl in c.find_children("*", "Label", false, false):
			grid_ok = grid_ok and (lbl as Label).get_theme_font_size("font_size") >= 18
	var scroll_ok := env != null and env.visible and rew != null and rew.visible and desc != null and not desc.visible and tip != null and tip.get_v_scroll_bar().max_value > tip.get_v_scroll_bar().page
	var fonts_ok := ins._title_label.get_theme_font_size("font_size") >= 23 and ins._arrival_label.get_theme_font_size("font_size") >= 18 and ins._tip_label.get_theme_font_size("font_size") >= 18
	var bounds_ok := ins._launch_btn.position.y + ins._launch_btn.size.y <= ins.size.y and ins._tip_strip.position.y + ins._tip_strip.size.y <= ins._launch_btn.position.y
	r.call("_ok", grid_ok and scroll_ok and fonts_ok and bounds_ok, "AM-23I: mobile map inspector large readable cards and scrollable details", "grid=%s scroll=%s fonts=%s bounds=%s" % [str(grid_ok), str(scroll_ok), str(fonts_ok), str(bounds_ok)])
	var shop := MapNode.new()
	shop.node_type = MapNode.NodeType.SHOP; shop.node_name = "Shop test"; shop.is_available = true
	shop.wave_summary = "Long description of the upcoming route. ".repeat(25)
	shop.reward_preview = "Supplies"
	ins.inspect_node(shop, false, true)
	await tree.process_frame
	await tree.process_frame
	var description_ok := desc != null and desc.visible and not ins._zombie_scroll.visible and desc.get_v_scroll_bar().max_value > desc.get_v_scroll_bar().page
	shop.is_available = false
	ins.inspect_node(shop, false, true)
	await tree.process_frame
	var masked_ok := not ins.is_detail_unlocked() and not env.visible and desc.visible
	r.call("_ok", description_ok and masked_ok, "AM-23J: mobile non-combat and locked node details preserve visibility and scrolling")
	ins.queue_free()
	await tree.process_frame


static func _test_pvz1_ui_gates(r: Node, rd: Node) -> void:
	var tree: SceneTree = r.get_tree()
	# AM-23X: Layered mobile font floor (>=18 body / >=13 icon badge) & dual-standard disabled contrast
	var micro_wl: Array[String] = ["×", "+", "−", "-", "?", "★", "✓", "水", "胜", "败", "终"]
	var host: Control = Control.new()
	host.size = Vector2(1280.0, 720.0)
	tree.root.add_child(host)
	var ov_guide: CoreGuideOverlay = CoreGuideOverlay.open(tree.root)
	var ov_hist: RunHistoryOverlay = RunHistoryOverlay.open(tree.root)
	var ov_disp: DisplayAdaptOverlay = DisplayAdaptOverlay.open(tree.root)
	var ov_pick: Control = Pvz1ChoiceModal.open(host, "选择测试", [{"id": "x", "label": "项目一"}, {"id": "y", "label": "项目二"}], func(_v: Variant) -> void: pass)
	await tree.process_frame
	var bad_fonts: Array[String] = []
	for root_n: Node in [ov_guide, ov_hist, ov_disp, ov_pick]:
		if root_n == null: continue
		for c_n: Node in root_n.find_children("*", "Control", true, false):
			if not (c_n is Label or c_n is Button): continue
			var ctrl: Control = c_n as Control
			if not ctrl.is_visible_in_tree(): continue
			var txt: String = ((ctrl as Label).text if ctrl is Label else (ctrl as Button).text).strip_edges()
			if txt == "": continue
			var fsz: int = ctrl.get_theme_font_size("font_size")
			var min_req: int = 13 if (txt.length() <= 2 and (txt in micro_wl)) else 18
			if fsz < min_req:
				bad_fonts.append("%s:%s=%d<%d" % [root_n.name, txt.left(8), fsz, min_req])
	for root_n: Node in [ov_guide, ov_hist, ov_disp, host]:
		if root_n != null and is_instance_valid(root_n): root_n.queue_free()
	await tree.process_frame

	var b_cta: Button = Button.new(); VisualAssets.apply_cta_button_style(b_cta)
	var b_stone: Button = Button.new(); VisualAssets.apply_stone_button_style(b_stone)
	var b_small: Button = Button.new(); VisualAssets.apply_small_button_style(b_small)
	var b_paper: Button = Button.new()
	b_paper.add_theme_stylebox_override("disabled", Pvz1UiStyle.make_paper_card())
	Pvz1UiStyle.apply_disabled_contrast(b_paper, true)
	var contrast_ok: bool = true
	var c_dbg: String = ""
	for pair: Array in [["cta", b_cta], ["stone", b_stone], ["small", b_small]]:
		var btn: Button = pair[1] as Button
		var sb: StyleBoxFlat = btn.get_theme_stylebox("disabled") as StyleBoxFlat
		var bg_l: float = sb.bg_color.get_luminance() if sb != null else 0.0
		var fg_l: float = btn.get_theme_color("font_disabled_color").get_luminance()
		if bg_l > 0.42 or fg_l < 0.72:
			contrast_ok = false
			c_dbg += "%s(bg=%.2f,fg=%.2f) " % [str(pair[0]), bg_l, fg_l]
	var p_bg_l: float = Pvz1UiStyle.PAPER_BG.get_luminance()
	var p_fg_l: float = b_paper.get_theme_color("font_disabled_color").get_luminance()
	if p_bg_l < 0.72 or p_fg_l > 0.40:
		contrast_ok = false
		c_dbg += "paper(bg=%.2f,fg=%.2f)" % [p_bg_l, p_fg_l]
	for tb: Button in [b_cta, b_stone, b_small, b_paper]: tb.free()
	r.call("_ok", bad_fonts.is_empty() and contrast_ok,
		"AM-23X: Batch 1-4 浮层移动端分层字号达标(>=18px)且深/浅双标准禁用态对比度合规",
		"fonts=%s contrast=%s" % [",".join(bad_fonts.slice(0, 6)), c_dbg])

	# AM-23Y: False-positive-free zero-overlap check on layout containers and sibling labels/buttons
	var overlap_err: String = ""
	var ov_targets: Array[Node] = [
		CoreGuideOverlay.open(tree.root),
		DisplayAdaptOverlay.open(tree.root),
		(load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate(),
		(load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate(),
	]
	for t_node: Node in ov_targets:
		if t_node.get_parent() == null: tree.root.add_child(t_node)
		if t_node.has_method("show_menu"): t_node.call("show_menu", false)
		await tree.process_frame
		await tree.process_frame
		var err: String = _check_layout_overlaps(t_node)
		if err != "" and overlap_err == "":
			overlap_err = "%s: %s" % [t_node.name, err]
		t_node.queue_free()
		await tree.process_frame
	r.call("_ok", overlap_err == "", "AM-23Y: 核心布局容器与同级文本/按钮零重叠校验通过（无背景/边框误报）", overlap_err)

	# AM-23Z: Shop sub-modals Android Back closes ONLY modal, never falls through to exit shop
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 4129)
	rd.call("ensure_map_initialized")
	rd.call("acquire_item", DataRegistry.get_item("curse_tax_collector"))
	var shop: ShopUI = (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	tree.root.add_child(shop)
	await tree.process_frame
	var back_ok: bool = true
	var back_dbg: String = ""
	var modal_cases: Array[Array] = [
		["ShopLab", func() -> Node: return ShopLabModal.open(shop)],
		["Tier4", func() -> Node: return Tier4BranchModal.open(shop, rd, func() -> void: pass)],
		["Purify", func() -> Node: return CurseUiHelper.open_purify_modal(shop, true, func() -> void: pass)],
		["Inherit", func() -> Node: return CardInheritModal.open(shop, rd, func(_s: int, _t: int) -> void: pass)],
		["Choice", func() -> Node: return Pvz1ChoiceModal.open(shop, "测试选择", [{"id": "a", "label": "方案A"}], func(_v: Variant) -> void: pass)],
	]
	for mc: Array in modal_cases:
		var m_name: String = str(mc[0])
		var m: Node = (mc[1] as Callable).call() as Node
		await tree.process_frame
		MobileViewportHelper.reset_back_state()
		MobileUiInspectHelper.handle_shop_notification(shop, Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var m_closed: bool = m == null or (not is_instance_valid(m)) or m.is_queued_for_deletion()
		var s_alive: bool = is_instance_valid(shop) and (not shop.is_queued_for_deletion()) and shop.is_inside_tree()
		if not (m_closed and s_alive):
			back_ok = false
			back_dbg += "%s(closed=%s,shop=%s) " % [m_name, str(m_closed), str(s_alive)]
		await tree.process_frame
	shop.queue_free()
	await tree.process_frame
	r.call("_ok", back_ok, "AM-23Z: 商店 5 类子弹窗触发返回键仅关闭弹窗不穿底退出商店", back_dbg)


static func _check_layout_overlaps(root: Node) -> String:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Control and (cur as Control).is_visible_in_tree():
			var is_layout: bool = (cur is HBoxContainer) or (cur is VBoxContainer) or (cur is GridContainer)
			var kids: Array[Control] = []
			for ch: Node in cur.get_children():
				if ch is Control and (ch as Control).is_visible_in_tree() and (ch as Control).size.x > 1.0 and (ch as Control).size.y > 1.0:
					kids.append(ch as Control)
			if is_layout:
				for i: int in range(kids.size()):
					for j: int in range(i + 1, kids.size()):
						var inter: Rect2 = kids[i].get_global_rect().intersection(kids[j].get_global_rect())
						if inter.size.x > 2.0 and inter.size.y > 2.0:
							return "%s[%s vs %s] inter=%s" % [cur.name, kids[i].name, kids[j].name, str(inter.size)]
			else:
				var txt_kids: Array[Control] = []
				for k: Control in kids:
					if k is Label and (k as Label).text.strip_edges() != "":
						txt_kids.append(k)
					elif k is Button and (k as Button).text.strip_edges() != "":
						txt_kids.append(k)
				for i: int in range(txt_kids.size()):
					for j: int in range(i + 1, txt_kids.size()):
						if not ((txt_kids[i] is Label) or (txt_kids[j] is Label)):
							continue
						var inter: Rect2 = txt_kids[i].get_global_rect().intersection(txt_kids[j].get_global_rect())
						if inter.size.x > 2.0 and inter.size.y > 2.0:
							return "%s[%s vs %s] inter=%s" % [cur.name, txt_kids[i].name, txt_kids[j].name, str(inter.size)]
		for ch: Node in cur.get_children():
			stack.append(ch)
	return ""
