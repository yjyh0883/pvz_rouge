extends RefCounted
class_name SettlementLootHelper


const PLANT_REROLL_MAX := 3
const PLANT_REROLL_BASE_COST := 15
const PLANT_REROLL_STEP_COST := 10


static func get_plant_reroll_cost(used_count: int) -> int:
	var base := PLANT_REROLL_BASE_COST + maxi(0, used_count) * PLANT_REROLL_STEP_COST
	return maxi(5, int(round(float(base) * BrainTraitService.get_shop_reroll_mult() * AscensionConfig.get_reroll_cost_mult())))


static func populate_plant_loot(owner_ov: Control, row: HBoxContainer, title_lbl: Label, cont_btn: Button, is_elite: bool = false) -> void:
	title_lbl.text = "战利品植物 · 三选一"
	cont_btn.disabled = false
	SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, false, true, owner_ov.call("_get_map_continue_text", false))
	owner_ov.set_meta("plant_loot_rerolls", 0)
	var picks: Array[Dictionary] = []
	var st := RunData.last_wave_settlement
	if int(st.get("waterpark_fallback_gold", 0)) > 0: title_lbl.text += "｜乐园额外 +%dG" % int(st["waterpark_fallback_gold"])
	var water_pick := str(st.get("waterpark_plant_pick", ""))
	if water_pick != "":
		owner_ov.set("_picked_loot_pid", water_pick)
		var pd := DataRegistry.get_plant(water_pick)
		title_lbl.text = "植物奖励已领取"
		var received := Pvz1UiStyle.make_wood_label("已获得：%s" % (pd.plant_name if pd != null else water_pick), 17, 22, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		row.add_child(received)
		clear_plant_reroll_button(row)
		cont_btn.text = owner_ov.call("_get_map_continue_text", true)
		return
	if not st.has("early_plants") and bool(RunModifierHelper.get_mods(RunData).get("no_battle_plant_draft", false)):
		for c in row.get_children(): c.queue_free()
		title_lbl.text = "【精兵简政】生效：战后不提供免费植物3选1"
		clear_plant_reroll_button(row)
		return
	if st.has("early_plants"):
		picks.assign(st["early_plants"])
		var eb_tier: String = str(st.get("early_boss_tier", ""))
		if eb_tier == "early_boss_t1":
			var item: Dictionary = st.get("early_item_granted", {})
			title_lbl.text = "第一层奖励：卡槽+%d  %s  · 植物三选一" % [int(st.get("early_slot_gain", 0)), str(item.get("name", "普通饰品补偿"))]
		elif eb_tier == "early_boss_mid":
			var sg: int = int(st.get("early_slot_gain", 0))
			title_lbl.text = ("中段首领奖励 1/2：卡槽+%d · 植物三选一" % sg) if sg > 0 else "中段首领奖励 1/2：植物三选一"
		else:
			title_lbl.text = "第二层奖励 1/2：植物三选一"
	else:
		picks = PostBattleLootHelper.roll_battle_plant_rewards(RunData, is_elite, 3)
	if str(st.get("waterpark_reward_stage", "")) == "plant":
		title_lbl.text = "水上乐园 1/2：植物三选一"
	_render_plant_choices(owner_ov, row, picks)
	if not st.has("early_plants"):
		SettlementLootCardHelper.sync_plant_reroll_button(owner_ov, row, is_elite)
	elif str(st.get("early_plant_pick", "")) != "":
		owner_ov.set("_picked_loot_pid", str(st["early_plant_pick"]))
		for btn in row.get_children():
			if btn is Button: btn.disabled = true
		cont_btn.text = owner_ov.call("_get_map_continue_text", true)


static func _render_plant_choices(owner_ov: Control, row: HBoxContainer, picks: Array[Dictionary]) -> void:
	for c in row.get_children():
		c.queue_free()
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.clear()
	var shown_ids: Array[String] = []
	for item: Dictionary in picks:
		shown_ids.append(str(item.get("plant_id", "")))
		row.add_child(build_plant_loot_card(owner_ov, item))
	owner_ov.set_meta("plant_loot_shown_ids", shown_ids)
	RunTelemetryService.present(RunData, "plant_loot", picks)


static func clear_plant_reroll_button(row: HBoxContainer) -> void:
	SettlementLootCardHelper.clear_plant_reroll_button(row)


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
	SettlementLootCardHelper.sync_plant_reroll_button(owner_ov, row, is_elite)
	if owner_ov.has_method("_refresh_gold_balance_line"):
		owner_ov.call("_refresh_gold_balance_line")
	Sfx.play("shop_reroll", 0.04)
	return true


static func build_plant_loot_card(owner_ov: Control, item: Dictionary) -> Button:
	return SettlementLootCardHelper.build_plant_loot_card(owner_ov, item)


static func pick_plant_loot(owner_ov: Control, item: Dictionary, picked_btn: Button) -> void:
	if str(owner_ov.get("_picked_loot_pid")) != "": return
	var pid := str(item["plant_id"])
	owner_ov.set("_picked_loot_pid", pid)
	RunData.add_plant_card(pid, int(item.get("star", 1)), true)
	EarlyBossRewards.save_pick(RunData, "plant", pid)
	WaterparkRewardService.save_plant_pick(RunData, pid)
	RunTelemetryService.choose(RunData, "plant_loot", "pick", item)
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		SettlementLootCardHelper.mark_card_picked(picked_btn, loot_btns)
	SettlementLootCardHelper.set_sub_hint(picked_btn.get_parent() as HBoxContainer if picked_btn != null else null, "")
	FeedbackFX.spawn_buff_banner(owner_ov, "收获战利品：%s" % str(item["name"]), "已加入植物库 / 同名升阶", Color(0.55, 1.0, 0.45), VisualAssets.get_plant_card_texture(pid))
	Sfx.play("shop_buy", 0.04)
	var cont_btn := owner_ov.get("_continue_btn") as Button
	if cont_btn != null:
		SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, true, true, owner_ov.call("_get_map_continue_text", true))
	var rr_row := picked_btn.get_parent() as HBoxContainer if picked_btn != null else null
	if rr_row != null and rr_row.get_parent() != null:
		var rr_btn := rr_row.get_parent().get_node_or_null("PlantLootRerollBtn") as Button
		if rr_btn != null: rr_btn.disabled = true


static func populate_elite_loot(owner_ov: Control, row: HBoxContainer, title_lbl: Label, cont_btn: Button) -> void:
	title_lbl.text = "精英饰品 · 二选一"
	cont_btn.disabled = false
	SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, false, true, owner_ov.call("_get_map_continue_text", false))
	var picks: Array[Dictionary] = []
	var water_bonus := str(RunData.last_wave_settlement.get("waterpark_reward_stage", "")) == "item"
	if water_bonus:
		picks.assign(RunData.last_wave_settlement.get("waterpark_items", []))
		title_lbl.text = "水上乐园 2/2：额外水系饰品三选一"
		SettlementLootCardHelper.set_sub_hint(row, "")
	elif RunData.last_wave_settlement.has("early_items"):
		picks.assign(RunData.last_wave_settlement["early_items"])
		title_lbl.text = "中段首领奖励 2/2：稀有饰品二选一" if str(RunData.last_wave_settlement.get("early_boss_tier", "")) == "early_boss_mid" else "第二层奖励 2/2：稀有饰品二选一"
		if bool(RunData.last_wave_settlement.get("early_curse_exempt", false)): title_lbl.text += " · 无损豁免诅咒"
		elif str(RunData.last_wave_settlement.get("early_curse_granted", "")) != "": title_lbl.text += " · 已获得诅咒"
		SettlementLootCardHelper.set_sub_hint(row, "")
	else:
		picks = PostBattleLootHelper.roll_elite_item_rewards(RunData, 2)
		SettlementLootCardHelper.set_sub_hint(row, "点击卡片领取，或底部跳过换 +%dG" % PostBattleLootHelper.ELITE_SKIP_GOLD)
	RunTelemetryService.present(RunData, "waterpark_loot" if water_bonus else "elite_loot", picks)
	if picks.is_empty():
		var empty_l := Pvz1UiStyle.make_wood_label("无额外饰品" if water_bonus else "跳过 +%dG" % PostBattleLootHelper.ELITE_SKIP_GOLD, 16, 18, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		row.add_child(empty_l)
		return
	for item: Dictionary in picks:
		row.add_child(build_elite_item_card(owner_ov, item))
	var picked := str(RunData.last_wave_settlement.get("waterpark_item_pick" if water_bonus else "early_item_pick", ""))
	if picked != "":
		owner_ov.set("_picked_loot_pid", picked)
		for child in row.get_children():
			if child is Button: child.disabled = true
		cont_btn.text = owner_ov.call("_get_map_continue_text", true)


static func build_elite_item_card(owner_ov: Control, item: Dictionary) -> Button:
	return SettlementLootCardHelper.build_elite_item_card(owner_ov, item)


static func pick_elite_item(owner_ov: Control, item: Dictionary, picked_btn: Button) -> void:
	if str(owner_ov.get("_picked_loot_pid")) != "":
		return
	var iid := str(item.get("item_id", ""))
	var water_bonus := str(RunData.last_wave_settlement.get("waterpark_reward_stage", "")) == "item"
	if water_bonus:
		if not WaterparkRewardService.save_pick(RunData, iid): Sfx.play("ui_error", 0.04); return
	else:
		var it := DataRegistry.get_item(iid)
		if it != null: RunData.acquire_item(it)
		EarlyBossRewards.save_pick(RunData, "item", iid)
	owner_ov.set("_picked_loot_pid", iid)
	RunTelemetryService.choose(RunData, "waterpark_loot" if water_bonus else "elite_loot", "pick", item)
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		SettlementLootCardHelper.mark_card_picked(picked_btn, loot_btns)
	SettlementLootCardHelper.set_sub_hint(picked_btn.get_parent() as HBoxContainer if picked_btn != null else null, "")
	FeedbackFX.spawn_buff_banner(owner_ov, "精英饰品：%s" % str(item.get("name", iid)), str(item.get("desc", "")), Color(0.42, 0.88, 1.0), VisualAssets.get_texture(str(item.get("icon_path", ""))))
	Sfx.play("relic_gain", 0.04)
	var cont_btn := owner_ov.get("_continue_btn") as Button
	if cont_btn != null:
		SettlementStyleHelper.sync_bottom_action_layout(owner_ov.get("_panel") as Panel, cont_btn, true, true, owner_ov.call("_get_map_continue_text", true))
