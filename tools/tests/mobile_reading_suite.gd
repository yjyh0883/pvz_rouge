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
	r.call("_ok",note.find_children("*","ScrollContainer",true,false).size()>=2,"AM-23G: boss note long text scroll")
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
	settlement.queue_free()
	await tree.process_frame
	rd.call("reset_run")
	DisplayAdaptService.reset_to_defaults(tree, true)
	PlatformProfile.reset_override()
