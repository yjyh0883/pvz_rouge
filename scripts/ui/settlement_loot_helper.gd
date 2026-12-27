extends RefCounted
class_name SettlementLootHelper




const PLANT_REROLL_MAX := 3
const PLANT_REROLL_BASE_COST := 15
const PLANT_REROLL_STEP_COST := 10


static func get_plant_reroll_cost(used_count: int) -> int:
	var base := PLANT_REROLL_BASE_COST + maxi(0, used_count) * PLANT_REROLL_STEP_COST
	return maxi(5, int(round(float(base) * BrainTraitService.get_shop_reroll_mult() * AscensionConfig.get_reroll_cost_mult())))


static func populate_plant_loot(owner_ov: Control, row: HBoxContainer, title_lbl: Label, cont_btn: Button, is_elite: bool = false) -> void :
	title_lbl.text = "战利品植物：任选 1 张"
	cont_btn.disabled = false
	SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, false, true, owner_ov.call("_get_map_continue_text", false))
	owner_ov.set_meta("plant_loot_rerolls", 0)
	var picks: Array[Dictionary] = []
	var st:=RunData.last_wave_settlement
	if not st.has("early_plants") and bool(RunModifierHelper.get_mods(RunData).get("no_battle_plant_draft", false)):
		for c in row.get_children(): c.queue_free()
		title_lbl.text = "【精兵简政】生效：战后不提供免费植物3选1"; clear_plant_reroll_button(row); return
	if st.has("early_plants"):
		picks.assign(st["early_plants"])
		var eb_tier: String = str(st.get("early_boss_tier", ""))
		if eb_tier == "early_boss_t1":
			var item: Dictionary = st.get("early_item_granted", {})
			title_lbl.text = "第一层奖励：卡槽+%d  %s  · 植物三选一" % [int(st.get("early_slot_gain", 0)), str(item.get("name", "普通饰品补偿"))]
		elif eb_tier == "early_boss_mid":
			var sg: int = int(st.get("early_slot_gain", 0))
			title_lbl.text = ("中段首领奖励 1/2：卡槽+%d · 植物三选一" % sg) if sg > 0 else "中段首领奖励 1/2：植物三选一"
		else: title_lbl.text = "第二层奖励 1/2：植物三选一"
	else: picks=PostBattleLootHelper.roll_battle_plant_rewards(RunData,is_elite,3)
	_render_plant_choices(owner_ov,row,picks)
	if not st.has("early_plants"): _sync_plant_reroll_button(owner_ov,row,is_elite)
	elif str(st.get("early_plant_pick",""))!="":
		owner_ov.set("_picked_loot_pid",str(st["early_plant_pick"]))
		for btn in row.get_children():
			if btn is Button: btn.disabled=true
		cont_btn.text=owner_ov.call("_get_map_continue_text",true)


static func _render_plant_choices(owner_ov: Control, row: HBoxContainer, picks: Array[Dictionary]) -> void :
	for c in row.get_children():
		c.queue_free()
	var loot_btns: = owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.clear()
	var shown_ids: Array[String] = []
	for item in picks:
		shown_ids.append(str(item.get("plant_id", "")))
		row.add_child(build_plant_loot_card(owner_ov, item))
	owner_ov.set_meta("plant_loot_shown_ids", shown_ids)
	RunTelemetryService.present(RunData, "plant_loot", picks)


static func clear_plant_reroll_button(row: HBoxContainer) -> void :
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	for n in ["PlantLootRerollBtn", "PlantLootGoldBadge"]:
		var old := box.get_node_or_null(n) as CanvasItem
		if old != null:
			old.visible = false


static func try_reroll_plant_loot(owner_ov: Control, row: HBoxContainer, is_elite: bool = false) -> bool:
	if owner_ov == null or row == null or str(owner_ov.get("_picked_loot_pid")) != "":
		return false
	var used := int(owner_ov.get_meta("plant_loot_rerolls", 0))
	if used >= PLANT_REROLL_MAX:
		return false
	var cost := get_plant_reroll_cost(used)
	if not RunData.spend_gold(cost):
		Sfx.play("ui_error", 0.04)
		return false
	used += 1
	owner_ov.set_meta("plant_loot_rerolls", used)
	var excl: Array = owner_ov.get_meta("plant_loot_shown_ids", []) as Array
	var picks: Array[Dictionary] = PostBattleLootHelper.roll_battle_plant_rewards(RunData, is_elite, 3, null, excl)
	RunTelemetryService.choose(RunData, "plant_loot", "reroll")
	_render_plant_choices(owner_ov, row, picks)
	_sync_plant_reroll_button(owner_ov, row, is_elite)
	if owner_ov.has_method("_refresh_gold_balance_line"):
		owner_ov.call("_refresh_gold_balance_line")
	Sfx.play("shop_reroll", 0.04)
	return true


static func _sync_plant_reroll_button(owner_ov: Control, row: HBoxContainer, is_elite: bool) -> void :
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	var btn := box.get_node_or_null("PlantLootRerollBtn") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "PlantLootRerollBtn"
		btn.position = Vector2(736, 2 if PlatformProfile.is_mobile() else 5)
		btn.size = Vector2(236, 32 if PlatformProfile.is_mobile() else 26)
		btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: try_reroll_plant_loot(owner_ov, row, is_elite))
		box.add_child(btn)
	btn.visible = true
	var badge := box.get_node_or_null("PlantLootGoldBadge") as Panel
	if badge == null:
		badge = Panel.new()
		badge.name = "PlantLootGoldBadge"
		badge.position = Vector2(578, 2 if PlatformProfile.is_mobile() else 5)
		badge.size = Vector2(148, 32 if PlatformProfile.is_mobile() else 26)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.18, 0.13, 0.04, 0.96)
		bs.border_color = Color(0.95, 0.76, 0.22, 0.95)
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(6)
		badge.add_theme_stylebox_override("panel", bs)
		var coin := TextureRect.new()
		coin.position = Vector2(8, 3 if PlatformProfile.is_mobile() else 4); coin.size = Vector2(26, 26) if PlatformProfile.is_mobile() else Vector2(18, 18)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
		badge.add_child(coin)
		var gl := _lbl("", 14, Color(1.0, 0.92, 0.30))
		gl.name = "Val"; gl.position = Vector2(36 if PlatformProfile.is_mobile() else 28, 0); gl.size = Vector2(106, 32) if PlatformProfile.is_mobile() else Vector2(114, 26)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(gl)
		box.add_child(badge)
	badge.visible = true
	var val_lbl := badge.get_node_or_null("Val") as Label
	if val_lbl != null:
		val_lbl.text = "当前 %dG" % RunData.gold
	var used := int(owner_ov.get_meta("plant_loot_rerolls", 0))
	var rem := maxi(0, PLANT_REROLL_MAX - used)
	var picked := str(owner_ov.get("_picked_loot_pid")) != ""
	if rem <= 0:
		btn.text = "刷新植物已用尽 (0/%d)" % PLANT_REROLL_MAX
		btn.disabled = true
	else:
		var cost := get_plant_reroll_cost(used)
		btn.text = "刷新植物 (%dG) 剩%d次" % [cost, rem]
		btn.disabled = picked or not RunData.can_afford_gold(cost)


static func build_plant_loot_card(owner_ov: Control, item: Dictionary) -> Button:
	var pid: = str(item["plant_id"]); var star: = int(item.get("star", 1))
	var ac: Color = StarterShopService.get_rarity_meta(str(item.get("rarity", "common")))["color"] as Color
	var btn: = Button.new();btn.custom_minimum_size = Vector2(304, 148);btn.flat = false
	var card_sb := PvzSeedPacketHelper.make_parchment_style()
	card_sb.border_color = ac; card_sb.set_border_width_all(3); card_sb.border_width_bottom = 5
	btn.add_theme_stylebox_override("normal", card_sb)
	var h_sb := card_sb.duplicate() as StyleBoxFlat; h_sb.border_color = Color(1.0, 0.88, 0.24)
	btn.add_theme_stylebox_override("hover", h_sb)
	VisualAssets.add_hover_pop(btn, 1.03)
	btn.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(10, 12), Vector2(82, 102)))
	var ico: = TextureRect.new();ico.position = Vector2(14, 16);ico.size = Vector2(74, 94)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE;ico.texture = VisualAssets.get_plant_portrait(pid);btn.add_child(ico)
	var sun_bar := Panel.new(); sun_bar.position = Vector2(10, 114); sun_bar.size = Vector2(82, 22); sun_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun_bar.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.SUN_BAR_BG, PvzSeedPacketHelper.SUN_BAR_BORDER, 1, 4))
	var sun_l := PvzSeedPacketHelper.make_ink_lbl("%d☀" % int(item.get("sun_cost", 100)), FontStyles.sz(13, 14), Color(0.22, 0.12, 0.02), HORIZONTAL_ALIGNMENT_CENTER, false, true)
	sun_l.set_anchors_preset(Control.PRESET_FULL_RECT); sun_bar.add_child(sun_l); btn.add_child(sun_bar)
	var is_owned: = bool(item.get("is_owned", false))
	var top_txt: = ("★ 升阶预览" if is_owned else "免费领取")
	var tag: = _lbl(top_txt, 12, Color(0.46, 0.24, 0.02) if is_owned else Color(0.12, 0.42, 0.10)); tag.add_theme_constant_override("outline_size", 0); tag.position = Vector2(98, 10);tag.size = Vector2(196, 20);tag.clip_text = true;btn.add_child(tag)
	var name_l: = PvzSeedPacketHelper.make_ink_lbl("%s (%s)" % [str(item["name"]), StatPipeline.get_star_text(star)], FontStyles.sz(18, 20), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	name_l.position = Vector2(98, 28);name_l.size = Vector2(196, 26);name_l.clip_text = true;name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;btn.add_child(name_l)
	var desc_l: = PvzSeedPacketHelper.make_ink_lbl(str(item.get("desc", "")), FontStyles.sz(13, 14, 15), FontStyles.INK_PARCHMENT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true, false)
	FontStyles.reading_scroll(btn, desc_l, Vector2(98, 56), Vector2(196, 82))
	btn.pressed.connect( func() -> void : pick_plant_loot(owner_ov, item, btn))
	var loot_btns: = owner_ov.get("_loot_buttons") as Array
	if loot_btns != null: loot_btns.append(btn)
	return btn


static func pick_plant_loot(owner_ov: Control, item: Dictionary, picked_btn: Button) -> void :
	if str(owner_ov.get("_picked_loot_pid")) != "": return
	var pid: = str(item["plant_id"])
	owner_ov.set("_picked_loot_pid", pid)
	RunData.add_plant_card(pid, int(item.get("star", 1)), true);EarlyBossRewards.save_pick(RunData,"plant",pid)
	RunTelemetryService.choose(RunData, "plant_loot", "pick", item)
	var loot_btns: = owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		for b_v in loot_btns:
			var b: = b_v as Button
			if b != null:
				b.disabled = true
				b.modulate = Color.WHITE if b == picked_btn else Color(0.55, 0.55, 0.58, 0.72)
	FeedbackFX.spawn_buff_banner(owner_ov, "收获战利品：%s" % str(item["name"]), "已加入植物库 / 同名升阶", Color(0.55, 1.0, 0.45), VisualAssets.get_plant_card_texture(pid))
	Sfx.play("shop_buy", 0.04)
	var cont_btn: = owner_ov.get("_continue_btn") as Button
	if cont_btn != null:
		SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, true, true, owner_ov.call("_get_map_continue_text", true))
	var rr_row := picked_btn.get_parent() as HBoxContainer if picked_btn != null else null
	if rr_row != null and rr_row.get_parent() != null:
		var rr_btn := rr_row.get_parent().get_node_or_null("PlantLootRerollBtn") as Button
		if rr_btn != null: rr_btn.disabled = true


static func populate_elite_loot(owner_ov: Control, row: HBoxContainer, title_lbl: Label, cont_btn: Button) -> void :
	title_lbl.text = "精英饰品"
	cont_btn.disabled = false
	SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, false, true, owner_ov.call("_get_map_continue_text", false))
	var picks: Array[Dictionary] = []
	if RunData.last_wave_settlement.has("early_items"):
		picks.assign(RunData.last_wave_settlement["early_items"])
		title_lbl.text = "中段首领奖励 2/2：稀有饰品二选一" if str(RunData.last_wave_settlement.get("early_boss_tier", "")) == "early_boss_mid" else "第二层奖励 2/2：稀有饰品二选一"
		if bool(RunData.last_wave_settlement.get("early_curse_exempt",false)):title_lbl.text+=" · 无损豁免诅咒"
		elif str(RunData.last_wave_settlement.get("early_curse_granted",""))!="":title_lbl.text+=" · 已获得诅咒"
	else: picks=PostBattleLootHelper.roll_elite_item_rewards(RunData,2)
	RunTelemetryService.present(RunData, "elite_loot", picks)
	if picks.is_empty():
		var empty_l: = _lbl("跳过 +%dG" % PostBattleLootHelper.ELITE_SKIP_GOLD, 16, Color(1.0, 0.92, 0.48))
		row.add_child(empty_l)
		return
	for item in picks:
		row.add_child(build_elite_item_card(owner_ov, item))
	var picked:=str(RunData.last_wave_settlement.get("early_item_pick",""))
	if picked!="":
		owner_ov.set("_picked_loot_pid",picked)
		for child in row.get_children():
			if child is Button: child.disabled=true
		cont_btn.text=owner_ov.call("_get_map_continue_text",true)


static func build_elite_item_card(owner_ov: Control, item: Dictionary) -> Button:
	var rar: = str(item.get("rarity", "rare"))
	var ac: = Color(1.0, 0.78, 0.2) if rar == "epic" else (Color(0.38, 0.8, 1.0) if rar == "rare" else Color(0.55, 0.92, 0.5))
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(440, 148)
	btn.flat = false
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.14, 0.17, 0.24, 0.98), ac))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.22, 0.25, 0.34, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
	VisualAssets.add_hover_pop(btn, 1.03)

	var ico: = TextureRect.new()
	ico.position = Vector2(18, 42);ico.size = Vector2(60, 60)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(item.get("icon_path", "")))
	btn.add_child(ico)

	var r_txt: = "史诗饰品" if rar == "epic" else ("稀有饰品" if rar == "rare" else "精英饰品")
	var tag: = _lbl("【%s】" % r_txt, 12, ac)
	tag.position = Vector2(92, 12);tag.size = Vector2(334, 20);btn.add_child(tag)

	var name_l: = _lbl(str(item.get("name", "")), 20, Color(1.0, 0.95, 0.52))
	name_l.position = Vector2(92, 34);name_l.size = Vector2(334, 28);btn.add_child(name_l)

	var desc_l: = _lbl(str(item.get("desc", "")), 13, Color(0.92, 0.94, 0.88), true)
	desc_l.position = Vector2(92, 66);desc_l.size = Vector2(334, 72);FontStyles.reading_scroll(btn, desc_l, Vector2(92, 66), Vector2(334, 72))

	btn.pressed.connect( func() -> void : pick_elite_item(owner_ov, item, btn))
	var loot_btns: = owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.append(btn)
	return btn


static func pick_elite_item(owner_ov: Control, item: Dictionary, picked_btn: Button) -> void :
	if str(owner_ov.get("_picked_loot_pid")) != "":
		return
	var iid: = str(item.get("item_id", ""))
	owner_ov.set("_picked_loot_pid", iid)
	var it: = DataRegistry.get_item(iid)
	if it != null:
		RunData.acquire_item(it)
	EarlyBossRewards.save_pick(RunData,"item",iid)
	RunTelemetryService.choose(RunData, "elite_loot", "pick", item)
	var loot_btns: = owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		for b_v in loot_btns:
			var b: = b_v as Button
			if b != null:
				b.disabled = true
				b.modulate = Color.WHITE if b == picked_btn else Color(0.55, 0.55, 0.58, 0.72)
	FeedbackFX.spawn_buff_banner(owner_ov, "精英饰品：%s" % str(item.get("name", iid)), str(item.get("desc", "")), Color(0.42, 0.88, 1.0), VisualAssets.get_texture(str(item.get("icon_path", ""))))
	Sfx.play("relic_gain", 0.04)
	var cont_btn: = owner_ov.get("_continue_btn") as Button
	if cont_btn != null:
		SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, true, true, owner_ov.call("_get_map_continue_text", true))


static func _lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l: = Label.new()
	l.text = txt;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 2), maxi(20, sz + 3)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
