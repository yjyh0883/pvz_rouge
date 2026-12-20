extends Control
class_name ShopUI

## 波间大脑进化与金币整备中心
## 展示战后评级/脑细胞/金币结算、金币购买与进阶、阶梯刷新、跨波锁卡、满槽替换与后勤维修

var current_offers: Array[Dictionary] = []
var _exp_bar: ProgressBar = null
var _gold_pill_lbl: Label = null
var _logistics_box: HBoxContainer = null
var _buff_strip: HBoxContainer = null
var _settlement_overlay: BattleSettlementOverlay = null
var _pending_replace_offer_idx: int = -1
var _pending_decompose_slot: int = -1; var inscription_used: bool = false

@onready var top_bar: Panel = $TopBar
@onready var wave_status_label: Label = $TopBar/WaveStatusLabel
@onready var brain_label: Label = $TopBar/BrainLabel
@onready var next_wave_banner: Label = $TopBar/NextWaveBanner
@onready var shop_panel: Panel = $ShopPanel
@onready var shop_title: Label = $ShopPanel/ShopTitle
@onready var reroll_button: Button = $ShopPanel/RerollButton
@onready var offers_container: HBoxContainer = $ShopPanel/OffersContainer
@onready var deck_panel: Panel = $DeckPanel
@onready var deck_header_label: Label = $DeckPanel/DeckHeaderLabel
@onready var synergy_label: Label = $DeckPanel/SynergyLabel
@onready var deck_container: HBoxContainer = $DeckPanel/DeckContainer
@onready var stats_panel: Panel = $StatsPanel
@onready var stats_list_label: Label = $StatsPanel/StatsListLabel
@onready var items_count_label: Label = $StatsPanel/ItemsCountLabel
@onready var save_exit_button: Button = $StatsPanel/SaveExitButton
@onready var next_wave_button: Button = $NextWaveButton
@onready var level_up_overlay: Control = $LevelUpOverlay
@onready var level_up_panel: Panel = $LevelUpOverlay/LevelUpPanel
@onready var level_up_title: Label = $LevelUpOverlay/LevelUpPanel/LevelUpTitle
@onready var level_up_cards: HBoxContainer = $LevelUpOverlay/LevelUpPanel/LevelUpCards


func _ready() -> void:
	for p in [top_bar, shop_panel, deck_panel, stats_panel, level_up_panel]:
		p.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.12, 0.06, 0.94), Color(0.64, 0.45, 0.18, 1.0)))
	VisualAssets.apply_stone_button_style(reroll_button); VisualAssets.apply_stone_button_style(save_exit_button); VisualAssets.apply_cta_button_style(next_wave_button)
	VisualAssets.apply_button_icon(reroll_button, "res://assets/ui/coin_gold.png", 20)
	VisualAssets.add_hover_pop(reroll_button, 1.04); VisualAssets.add_hover_pop(save_exit_button, 1.04); VisualAssets.add_hover_pop(next_wave_button, 1.04)
	_ensure_dynamic_widgets(); ShopThemeHelper.decorate_shop(self)
	reroll_button.pressed.connect(_on_reroll_pressed); save_exit_button.pressed.connect(_on_save_exit_pressed); next_wave_button.pressed.connect(_on_next_wave_pressed)
	RunData.shop_reroll_count = 0; var fresh_entry := RunData.saved_shop_offers.is_empty()
	EconomyService.begin_shop_visit(RunData)
	if not fresh_entry: current_offers = RunData.saved_shop_offers.duplicate(true); RunData.saved_shop_offers.clear()
	else: _init_shop_offers()
	if fresh_entry: ShopThemeHelper.apply_enter_shop_relics(self)
	RunTelemetryService.present(RunData, "shop", current_offers, {"resumed": not fresh_entry})
	_refresh_all(); var st := RunData.last_wave_settlement
	if not st.is_empty() and not bool(st.get("overlay_dismissed", false)) and _settlement_overlay: _settlement_overlay.open_settlement(st)
	else: Sfx.bgm("shop"); Sfx.play("shop_open", 0.02, -3.0); _check_level_up_popup()


func _init_shop_offers() -> void:
	var target_n := clampi(RunData.shop_offer_count, 4, 5)
	var locked_keep: Array[Dictionary] = []
	for lo in RunData.locked_shop_offers:
		if not bool(lo.get("sold", false)):
			var copy := lo.duplicate(true)
			if str(copy.get("kind", "")) == "plant":
				var pd := DataRegistry.get_plant(str(copy.get("plant_id", "")))
				if pd:
					copy["price"] = EconomyService.get_plant_offer_price(pd, int(copy.get("star", 1)), RunData.current_wave, RunData.shop_discount_mult)
			else:
				var it := DataRegistry.get_item(str(copy.get("item_id", "")))
				if it: copy["price"] = EconomyService.get_item_offer_price(it, RunData.current_wave, RunData.shop_discount_mult)
			if bool(copy.get("on_sale", false)): copy["price"] = maxi(10, EconomyService.round_to_5(float(copy["price"]) * 0.65))
			locked_keep.append(copy)
	RunData.locked_shop_offers.clear()
	var fresh := ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, target_n, RunData.shop_discount_mult)
	current_offers.clear()
	for i in range(target_n):
		if i < locked_keep.size(): current_offers.append(locked_keep[i])
		elif i < fresh.size(): current_offers.append(fresh[i])
	if not RunData.current_map.is_empty() or TravelRunService.is_active(RunData): PostBattleLootHelper.apply_on_sale_tag(current_offers)


func _ensure_dynamic_widgets() -> void:
	if _exp_bar == null:
		_exp_bar = ProgressBar.new(); _exp_bar.position = Vector2(476, 42); _exp_bar.size = Vector2(282, 16)
		_exp_bar.show_percentage = false; _exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs := VisualAssets.make_health_bar_styles(Color(0.95, 0.48, 0.72))
		_exp_bar.add_theme_stylebox_override("background", bs["background"]); _exp_bar.add_theme_stylebox_override("fill", bs["fill"]); top_bar.add_child(_exp_bar)
	if _gold_pill_lbl == null:
		shop_title.offset_right = 496.0
		var pill := Panel.new(); pill.position = Vector2(502, 8); pill.size = Vector2(174, 40); pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.17, 0.06, 0.96), Color(0.96, 0.78, 0.20, 1.0)))
		_gold_pill_lbl = _make_label("35 金币", 17, Color(1.0, 0.92, 0.34))
		_gold_pill_lbl.set_anchors_preset(Control.PRESET_FULL_RECT); _gold_pill_lbl.offset_left = 28.0; _gold_pill_lbl.offset_right = -6.0
		_gold_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; pill.add_child(_gold_pill_lbl)
		var coin_ico := VisualAssets.make_icon("res://assets/ui/coin_gold.png", 22.0)
		coin_ico.position = Vector2(10, 9); pill.add_child(coin_ico)
		shop_panel.add_child(pill)
	if _logistics_box == null:
		_logistics_box = HBoxContainer.new(); _logistics_box.position = Vector2(20, 342); _logistics_box.size = Vector2(276, 46)
		_logistics_box.add_theme_constant_override("separation", 8); stats_panel.add_child(_logistics_box)
	if _buff_strip == null:
		stats_list_label.offset_bottom = 266.0; _buff_strip = HBoxContainer.new(); _buff_strip.position = Vector2(18, 272); _buff_strip.size = Vector2(280, 62)
		_buff_strip.add_theme_constant_override("separation", 6); stats_panel.add_child(_buff_strip)
	if _settlement_overlay == null:
		_settlement_overlay = BattleSettlementOverlay.new(); _settlement_overlay.settlement_closed.connect(func() -> void: Sfx.bgm("shop"); Sfx.play("shop_open", 0.02, -3.0); _refresh_all(); _check_level_up_popup())
		_settlement_overlay.act_advance_requested.connect(_on_act_advance_requested); add_child(_settlement_overlay)


func _refresh_all() -> void:
	var cleared_wave := maxi(1, RunData.current_wave - 1)
	var st := RunData.last_wave_settlement
	if not st.is_empty():
		wave_status_label.text = EconomyService.build_settlement_banner(st, RunData.carryover_sun, cleared_wave)
	else:
		wave_status_label.text = "整备商店 · 生命 %d/%d" % [RunData.run_lives, RunModifierHelper.get_max_lives(RunData)]

	var need := RunData.get_xp_for_next_level()
	brain_label.text = "大脑 Lv.%d  (%d/%d 脑细胞)" % [RunData.player_level, RunData.brain_cells, need]
	brain_label.tooltip_text = BrainLevelTraitService.format_trait_summary(RunData)
	if _exp_bar:
		_exp_bar.max_value = need; _exp_bar.value = clampi(RunData.brain_cells, 0, need)

	var has_map := not RunData.current_map.is_empty()
	var in_travel := TravelRunService.is_active(RunData)
	if has_map or in_travel:
		next_wave_banner.text = "可锁定保留至下波"
		next_wave_button.text = "返回营地" if in_travel else "返回路线图"
	else:
		var mod := RunData.next_wave_mod
		next_wave_banner.text = "第 %d/%d 波: %s" % [RunData.current_wave, RunData.max_waves, str(mod.get("name", "常规"))]
		next_wave_button.text = "进入第 %d 波" % RunData.current_wave

	var disc_tag := (" · 8折" if RunData.shop_discount_mult < 0.99 else "") + (" · 卷饼85折" if EconomyService.get_item_discount_mult() < 0.99 else "") + (" · 补偿券5折" if EconomyService.has_recovery_voucher(RunData) else "")
	shop_title.text = "整备商店%s" % disc_tag
	if _gold_pill_lbl:
		_gold_pill_lbl.text = "%d 金币" % RunData.gold
	var r_cost := EconomyService.get_reroll_cost(RunData.shop_reroll_count)
	reroll_button.text = ("免费刷新 (%d)" % RunData.free_rerolls) if RunData.free_rerolls > 0 else ("刷新 (%d)" % r_cost)
	reroll_button.disabled = (RunData.free_rerolls <= 0 and not RunData.can_afford_gold(r_cost))
	_render_offers(); _render_deck(); _render_stats()
	ShopUIRenderer.render_logistics(self, _logistics_box); ShopThemeHelper.update_shop_visuals(self, current_offers)
	if not RunData.current_map.is_empty(): RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", current_offers)
	else: TravelBattleBridge.handle_shop_autosave(RunData, current_offers)


func _check_level_up_popup() -> void:
	if RunData.pending_level_ups <= 0:
		level_up_overlay.visible = false
		if _settlement_overlay == null or not _settlement_overlay.visible: RunTelemetryService.mark_shop_available(RunData)
		return
	level_up_overlay.visible = true; level_up_cards.offset_bottom = 422.0
	level_up_title.text = "大脑进化 Lv.%d · 选 1 项 (%d)" % [RunData.player_level, RunData.pending_level_ups]
	ShopUIRenderer.render_level_up_cards(self, level_up_cards, _on_level_up_chip_picked)
	LevelUpChipHelper.ensure_action_bar(level_up_panel, Vector2(270, 434), 500.0, _on_chip_reroll, _on_chip_skip, true)

func _on_level_up_chip_picked(choice: Dictionary, bd_c: Color) -> void:
	LevelUpChipHelper.apply_picked_chip(RunData, choice)
	FeedbackFX.spawn_buff_banner(self, ("大脑特性：%s" if str(choice.get("kind", "")) == "brain_trait" else "大脑芯片：%s") % str(choice["title"]), str(choice["stat_label"]), bd_c, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
	FeedbackFX.pulse_control(stats_panel, 1.03); Sfx.play("shop_buy", 0.04); _refresh_all(); _check_level_up_popup()

func _on_chip_reroll() -> void:
	if LevelUpChipHelper.try_reroll(RunData): Sfx.play("shop_reroll", 0.04); _refresh_all(); _check_level_up_popup()

func _on_chip_skip() -> void:
	var g := LevelUpChipHelper.skip_chip(RunData); FeedbackFX.spawn_buff_banner(self, "跳过芯片", "+%dG" % g, Color(1.0, 0.86, 0.34), VisualAssets.get_texture("res://assets/ui/icon_shop.png")); Sfx.play("dave_short", 0.04, -2.0); _refresh_all(); _check_level_up_popup()

func _render_offers() -> void: ShopUIRenderer.render_offers(self, offers_container, current_offers, _pending_replace_offer_idx)
func _render_deck() -> void: ShopUIRenderer.render_deck(self, deck_container, deck_header_label, synergy_label, _pending_replace_offer_idx, _pending_decompose_slot)
func _on_cycle_imitater(slot_idx: int) -> void: _pending_decompose_slot = -1; RunData.cycle_imitater_target(slot_idx); _render_deck()
func _on_open_loadout_chooser() -> void:
	SeedChooserOverlay.open_for_node(self, null, func(lo: Array[String]) -> void:
		RunData.set_battle_loadout(lo)
		_refresh_all()
	, true)
func _on_toggle_lock_offer(idx: int) -> void:
	if BrainTraitService.is_shop_lock_disabled(RunData): Sfx.play("ui_error", 0.03); return
	if idx >= 0 and idx < current_offers.size(): current_offers[idx]["locked"] = not bool(current_offers[idx].get("locked", false)); _render_offers()


func _on_pick_offer(idx: int) -> void:
	if idx < 0 or idx >= current_offers.size(): return
	var offer: Dictionary = current_offers[idx]
	var price := int(offer.get("price", 25))
	if bool(offer.get("sold", false)) or not RunData.can_afford_gold(price):
		Sfx.play("ui_error", 0.03); return
	_pending_decompose_slot = -1
	if str(offer["kind"]) == "plant":
		var pid := str(offer["plant_id"]); var star := int(offer["star"])
		if RunData.find_plant_slot(pid) < 0 and RunData.deck.size() >= RunData.MAX_ROSTER_SIZE:
			_pending_replace_offer_idx = (-1 if _pending_replace_offer_idx == idx else idx)
			_render_offers(); _render_deck(); return
		if not RunData.spend_gold(price): return
		RunData.add_plant_card(pid, star, true)
		FeedbackFX.spawn_buff_banner(self, "购买植物：%s" % str(offer["name"]), "已加入植物库/进阶", Color(0.55, 1.0, 0.45), VisualAssets.get_plant_card_texture(pid))
	else:
		if not RunData.spend_gold(price): return
		var it := DataRegistry.get_item(str(offer["item_id"]))
		if it:
			var gained_slots := RunData.acquire_item(it)
			var extra := "（卡槽上限 +%d → %d/12）" % [gained_slots, RunData.card_slots] if gained_slots > 0 else ""
			FeedbackFX.spawn_buff_banner(self, "获得饰品：%s" % it.item_name, it.description + extra, Color(0.45, 0.88, 1.0), VisualAssets.get_texture(it.icon_path))
	FeedbackFX.pulse_control(stats_panel, 1.03); Sfx.play("shop_buy", 0.04)
	_pending_replace_offer_idx = -1
	RunTelemetryService.choose(RunData, "shop", "pick", offer)
	offer["sold"] = true; offer["locked"] = false
	_refresh_all(); _check_level_up_popup()


func _on_deck_slot_clicked(slot_idx: int) -> void:
	if _pending_replace_offer_idx >= 0 and _pending_replace_offer_idx < current_offers.size():
		var offer: Dictionary = current_offers[_pending_replace_offer_idx]
		var price := int(offer.get("price", 25))
		if not bool(offer.get("sold", false)) and RunData.can_afford_gold(price):
			if RunData.spend_gold(price):
				var rep := RunData.replace_plant_slot(slot_idx, str(offer["plant_id"]), int(offer["star"]))
				if bool(rep.get("ok", false)):
					RunTelemetryService.choose(RunData, "shop", "pick", offer)
					offer["sold"] = true; offer["locked"] = false; _pending_replace_offer_idx = -1
					_refresh_all(); _check_level_up_popup()
		return
	if _pending_decompose_slot == slot_idx:
		_pending_decompose_slot = -1; RunData.decompose_deck_slot(slot_idx); _refresh_all(); _check_level_up_popup()
	else:
		_pending_decompose_slot = slot_idx; _render_deck()

func _on_repair_mower_pressed() -> void:
	if RunData.damaged_mower_rows.is_empty(): return
	if RunData.spend_gold(EconomyService.get_mower_repair_cost(RunData)):
		EconomyService.consume_recovery_voucher(RunData)
		RunData.damaged_mower_rows.remove_at(0); _refresh_all()

func _on_heal_life_pressed() -> void:
	if RunData.shop_heal_used or RunData.run_lives >= RunModifierHelper.get_max_lives(RunData): return
	if RunData.spend_gold(EconomyService.get_heal_life_cost(RunData)):
		EconomyService.consume_recovery_voucher(RunData)
		RunData.shop_heal_used = true; RunData.heal_run_lives(1); _refresh_all()

func _on_inscribe_pressed() -> void: EventPlantPickerHelper.open_shop_inscription_modal(self)


func _on_reroll_pressed() -> void:
	if RunData.free_rerolls > 0:
		RunData.free_rerolls -= 1
	else:
		var cost := EconomyService.get_reroll_cost(RunData.shop_reroll_count)
		if not RunData.spend_gold(cost): Sfx.play("ui_error", 0.03); return
		RunData.shop_reroll_count += 1
	RunTelemetryService.choose(RunData, "shop", "reroll")
	Sfx.play("shop_reroll", 0.05); UnlockService.add_stat("total_shop_rerolls", 1, false); _pending_replace_offer_idx = -1; _pending_decompose_slot = -1
	var target_n := maxi(4, current_offers.size())
	var fresh := ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, target_n, RunData.shop_discount_mult)
	for i in range(target_n):
		if i < current_offers.size() and bool(current_offers[i].get("locked", false)) and not bool(current_offers[i].get("sold", false)):
			continue
		if i < fresh.size():
			if i < current_offers.size(): current_offers[i] = fresh[i]
			else: current_offers.append(fresh[i])
	if not RunData.current_map.is_empty() or TravelRunService.is_active(RunData): PostBattleLootHelper.apply_on_sale_tag(current_offers)
	RunTelemetryService.present(RunData, "shop", current_offers)
	RunTelemetryService.mark_shop_available(RunData)
	_refresh_all()

func _render_stats() -> void:
	var totals := StatPipeline.get_total_stats(); var lines: Array[String] = []
	for k in StatPipeline.STAT_KEYS:
		lines.append("%s:  %s" % [StatPipeline.STAT_NAMES[k], StatPipeline.format_stat_value(k, float(totals[k]))])
	stats_list_label.text = "\n".join(lines)
	if _buff_strip: TowerProgressBar.build_relic_and_buff_strip(_buff_strip, RunData, 3)
	items_count_label.text = "难度:%s · Lv.%d · 卡槽:%d/12 · 饰品:%d" % [DifficultyConfig.get_tier_name(RunData.difficulty_id), RunData.player_level, RunData.card_slots, RunData.owned_items.size()]

func _make_label(txt: String, font_sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not RunData.current_map.is_empty(): RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", current_offers)
		else: TravelBattleBridge.handle_shop_autosave(RunData, current_offers)
func _on_save_exit_pressed() -> void:
	if TravelBattleBridge.handle_shop_exit(RunData, current_offers, true): return
	if not RunData.current_map.is_empty(): RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", current_offers)
	Sfx.play("shop_close", 0.02, -3.0); get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
func _on_act_advance_requested() -> void:
	EconomyService.end_shop_visit(RunData)
	if RunData.advance_to_next_act(): RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	Sfx.play("shop_close", 0.02, -3.0); get_tree().change_scene_to_file("res://scenes/level_select.tscn")
func _on_next_wave_pressed() -> void:
	RunTelemetryService.choose(RunData, "shop", "leave")
	EconomyService.end_shop_visit(RunData); UnlockService.evaluate_and_queue(true)
	if TravelBattleBridge.handle_shop_exit(RunData, current_offers, false): return
	RunData.locked_shop_offers.clear()
	for o in current_offers:
		if bool(o.get("locked", false)) and not bool(o.get("sold", false)):
			RunData.locked_shop_offers.append(o.duplicate(true))
	RunData.shop_discount_mult = 1.0; RunData.shop_offer_count = 4; RunData.free_rerolls = 0; RunData.saved_shop_offers.clear()
	Sfx.play("shop_close", 0.02, -3.0); get_tree().change_scene_to_file("res://scenes/level_select.tscn" if not RunData.current_map.is_empty() else "res://scenes/game.tscn")
