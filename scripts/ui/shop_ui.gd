extends Control
class_name ShopUI

## 波间大脑进化与整备中心
## 展示关卡难度/完美无伤脑细胞经验结算、大脑等级经验条、免费整备选取与分解卡槽萃取

var current_offers: Array[Dictionary] = []
var _exp_bar: ProgressBar = null
var _pending_replace_offer_idx: int = -1
var _pending_decompose_slot: int = -1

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
	VisualAssets.apply_stone_button_style(reroll_button)
	VisualAssets.apply_stone_button_style(save_exit_button)
	VisualAssets.apply_cta_button_style(next_wave_button)
	VisualAssets.add_hover_pop(reroll_button, 1.04)
	VisualAssets.add_hover_pop(save_exit_button, 1.04)
	VisualAssets.add_hover_pop(next_wave_button, 1.04)

	_ensure_exp_bar()
	reroll_button.pressed.connect(_on_reroll_pressed)
	save_exit_button.pressed.connect(_on_save_exit_pressed)
	next_wave_button.pressed.connect(_on_next_wave_pressed)
	RunData.shop_reroll_count = 0
	if not RunData.saved_shop_offers.is_empty():
		current_offers = RunData.saved_shop_offers.duplicate(true)
		RunData.saved_shop_offers.clear()
	else:
		current_offers = ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, 4)
	_refresh_all()
	_check_level_up_popup()


func _ensure_exp_bar() -> void:
	if _exp_bar != null:
		return
	_exp_bar = ProgressBar.new()
	_exp_bar.position = Vector2(476, 42); _exp_bar.size = Vector2(282, 16)
	_exp_bar.show_percentage = false; _exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := VisualAssets.make_health_bar_styles(Color(0.95, 0.48, 0.72))
	_exp_bar.add_theme_stylebox_override("background", bs["background"]); _exp_bar.add_theme_stylebox_override("fill", bs["fill"])
	top_bar.add_child(_exp_bar)


func _refresh_all() -> void:
	var cleared_wave := maxi(1, RunData.current_wave - 1)
	var st := RunData.last_wave_settlement
	if not st.is_empty():
		var perf_tag := " ★无伤+40%" if bool(st.get("is_perfect", false)) else ""
		var sun_tag := " · 余阳+%d" % RunData.carryover_sun if RunData.carryover_sun > 0 else ""
		wave_status_label.text = "第 %d 波【%s】%s · +%d 脑细胞 · ♥%d%s" % [int(st.get("wave", cleared_wave)), str(st.get("difficulty_label", "普通关")), perf_tag, int(st.get("total_exp", 0)), RunData.run_lives, sun_tag]
	else:
		wave_status_label.text = "补给整备中心 · 大脑生命 ♥ %d/%d" % [RunData.run_lives, RunData.MAX_RUN_LIVES]

	var need := RunData.get_xp_for_next_level()
	brain_label.text = "大脑 Lv.%d  (%d/%d 脑细胞)" % [RunData.player_level, RunData.brain_cells, need]
	if _exp_bar:
		_exp_bar.max_value = need
		_exp_bar.value = clampi(RunData.brain_cells, 0, need)

	var mod := RunData.next_wave_mod
	var env_h := RunData.next_env_hazard
	var env_name := str(env_h.get("name", "晴朗草坪"))
	var env_tip := "" if str(env_h.get("id", "clear")) == "clear" else (" · 环境:【%s】%s" % [env_name, str(env_h.get("desc", ""))])
	var has_map := not RunData.current_map.is_empty()
	if has_map:
		next_wave_banner.text = "整备完毕后返回分支路线图，依据僵尸情报与环境规划下一路径！"
		next_wave_button.text = "返回路线图"
	else:
		next_wave_banner.text = "第 %d/%d 波预告: 【%s】%s" % [RunData.current_wave, RunData.max_waves, str(mod.get("name", "常规")), env_tip]
		next_wave_button.text = "进入第 %d 波" % RunData.current_wave

	shop_title.text = "波间整备（剩余 %d 次选取 · 同卡加经验升阶 · 满槽可替换）" % RunData.shop_picks_remaining
	reroll_button.text = "免费刷新 (%d 次)" % RunData.free_rerolls
	reroll_button.disabled = (RunData.free_rerolls <= 0 or RunData.shop_picks_remaining <= 0)
	_render_offers()
	_render_deck()
	_render_stats()
	if not RunData.current_map.is_empty():
		RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", current_offers)


func _check_level_up_popup() -> void:
	if RunData.pending_level_ups <= 0:
		level_up_overlay.visible = false
		return
	level_up_overlay.visible = true
	var lv := RunData.player_level
	level_up_title.text = "★ 大脑进化至 Lv.%d！全队潜能提升，选 1 项强化芯片 (剩 %d 次) ★" % [lv, RunData.pending_level_ups]
	for child in level_up_cards.get_children():
		child.queue_free()

	for choice in ShopService.roll_level_up_choices(4):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(226, 330)
		var r := str(choice.get("rarity", "common"))
		var is_epic := r == "epic"; var is_rare := r == "rare"
		var bg_c := Color(0.24, 0.12, 0.32, 0.98) if is_epic else (Color(0.16, 0.22, 0.34, 0.96) if is_rare else Color(0.20, 0.14, 0.08, 0.96))
		var bd_c := Color(1.0, 0.78, 0.20, 1.0) if is_epic else (Color(0.38, 0.78, 1.0, 1.0) if is_rare else Color(0.75, 0.56, 0.22, 1.0))
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg_c, bd_c))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.22, 0.12, 0.98), Color(1.0, 0.90, 0.25, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.04)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14; vb.offset_top = 28; vb.offset_right = -14; vb.offset_bottom = -18
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 20)
		btn.add_child(vb)
		var tag_t := "【★ 史诗芯片】" if is_epic else ("【稀有芯片】" if is_rare else "【基础芯片】")
		var tag_c := Color(1.0, 0.80, 0.24) if is_epic else (Color(0.45, 0.85, 1.0) if is_rare else Color(0.65, 0.95, 0.55))
		vb.add_child(_make_label(tag_t, 15, tag_c))
		vb.add_child(_make_label(str(choice["title"]), 24, Color(1.0, 0.92, 0.38)))
		vb.add_child(_make_label(str(choice["stat_label"]), 21, Color(0.98, 0.96, 0.88), true))

		btn.pressed.connect(func() -> void:
			RunData.apply_stat_deltas({str(choice["stat"]): float(choice["val"])})
			RunData.pending_level_ups -= 1
			_refresh_all()
			_check_level_up_popup()
		)
		level_up_cards.add_child(btn)


func _render_offers() -> void:
	ShopUIRenderer.render_offers(self, offers_container, current_offers, _pending_replace_offer_idx)


func _on_toggle_lock_offer(idx: int) -> void:
	if idx < 0 or idx >= current_offers.size():
		return
	current_offers[idx]["locked"] = not bool(current_offers[idx].get("locked", false))
	_render_offers()


func _on_pick_offer(idx: int) -> void:
	if idx < 0 or idx >= current_offers.size():
		return
	var offer: Dictionary = current_offers[idx]
	if bool(offer.get("sold", false)) or RunData.shop_picks_remaining <= 0:
		return
	_pending_decompose_slot = -1
	if str(offer["kind"]) == "plant":
		var pid := str(offer["plant_id"])
		var star := int(offer["star"])
		var res := RunData.add_plant_card(pid, star, true)
		if res == "full":
			_pending_replace_offer_idx = (-1 if _pending_replace_offer_idx == idx else idx)
			_render_offers(); _render_deck()
			return
	else:
		var it := DataRegistry.get_item(str(offer["item_id"]))
		if it:
			RunData.owned_items.append(it.item_id)
			RunData.apply_stat_deltas(it.stat_mods)
	_pending_replace_offer_idx = -1
	RunData.shop_picks_remaining -= 1
	offer["sold"] = true
	offer["locked"] = false
	_refresh_all()
	_check_level_up_popup()


func _on_deck_slot_clicked(slot_idx: int) -> void:
	if _pending_replace_offer_idx >= 0 and _pending_replace_offer_idx < current_offers.size():
		var offer: Dictionary = current_offers[_pending_replace_offer_idx]
		if not bool(offer.get("sold", false)) and RunData.shop_picks_remaining > 0:
			var rep := RunData.replace_plant_slot(slot_idx, str(offer["plant_id"]), int(offer["star"]))
			if bool(rep.get("ok", false)):
				RunData.shop_picks_remaining -= 1
				offer["sold"] = true
				offer["locked"] = false
				_pending_replace_offer_idx = -1
				_refresh_all()
				_check_level_up_popup()
		return
	if _pending_decompose_slot == slot_idx:
		_pending_decompose_slot = -1
		RunData.decompose_deck_slot(slot_idx)
		_refresh_all()
		_check_level_up_popup()
	else:
		_pending_decompose_slot = slot_idx
		_render_deck()


func _on_cycle_imitater(slot_idx: int) -> void:
	_pending_decompose_slot = -1
	RunData.cycle_imitater_target(slot_idx)
	_render_deck()


func _on_reroll_pressed() -> void:
	if RunData.free_rerolls <= 0:
		return
	_pending_replace_offer_idx = -1
	_pending_decompose_slot = -1
	RunData.free_rerolls = maxi(0, RunData.free_rerolls - 1)
	var fresh := ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, 4)
	for i in range(4):
		if i < current_offers.size() and bool(current_offers[i].get("locked", false)) and not bool(current_offers[i].get("sold", false)):
			continue
		if i < fresh.size():
			if i < current_offers.size():
				current_offers[i] = fresh[i]
			else:
				current_offers.append(fresh[i])
	_refresh_all()


func _render_deck() -> void:
	ShopUIRenderer.render_deck(self, deck_container, deck_header_label, synergy_label, _pending_replace_offer_idx, _pending_decompose_slot)


func _render_stats() -> void:
	var totals := StatPipeline.get_total_stats(); var lines: Array[String] = []
	for k in StatPipeline.STAT_KEYS:
		lines.append("%s:  %s" % [StatPipeline.STAT_NAMES[k], StatPipeline.format_stat_value(k, float(totals[k]))])
	stats_list_label.text = "\n\n".join(lines)
	var lv_b := BrainExpService.get_level_stat_bonuses(RunData.player_level)
	items_count_label.text = "难度: %s · 潜能 Lv.%d(伤+%d%% 血+%d%%)\n已购饰品: %d 件" % [
		DifficultyConfig.get_tier_name(RunData.difficulty_id), RunData.player_level,
		int(round(float(lv_b["damage_pct"]) * 100.0)), int(round(float(lv_b["plant_hp_pct"]) * 100.0)), RunData.owned_items.size()
	]


func _make_label(txt: String, font_sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not RunData.current_map.is_empty():
		RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", current_offers)


func _on_save_exit_pressed() -> void:
	if not RunData.current_map.is_empty(): RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", current_offers)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_next_wave_pressed() -> void:
	RunData.saved_shop_offers.clear()
	get_tree().change_scene_to_file("res://scenes/level_select.tscn" if not RunData.current_map.is_empty() else "res://scenes/game.tscn")
