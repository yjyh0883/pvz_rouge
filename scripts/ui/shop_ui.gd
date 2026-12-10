extends Control
class_name ShopUI

## 土豆兄弟式单屏波间商店（升级4选1 + 4格货架 + 6格2合1升星 + 6维属性）

var current_offers: Array[Dictionary] = []

@onready var top_bar: Panel = $TopBar
@onready var wave_status_label: Label = $TopBar/WaveStatusLabel
@onready var brain_label: Label = $TopBar/BrainLabel
@onready var next_wave_banner: Label = $TopBar/NextWaveBanner
@onready var shop_panel: Panel = $ShopPanel
@onready var reroll_button: Button = $ShopPanel/RerollButton
@onready var offers_container: HBoxContainer = $ShopPanel/OffersContainer
@onready var deck_panel: Panel = $DeckPanel
@onready var deck_header_label: Label = $DeckPanel/DeckHeaderLabel
@onready var synergy_label: Label = $DeckPanel/SynergyLabel
@onready var deck_container: HBoxContainer = $DeckPanel/DeckContainer
@onready var stats_panel: Panel = $StatsPanel
@onready var stats_list_label: Label = $StatsPanel/StatsListLabel
@onready var items_count_label: Label = $StatsPanel/ItemsCountLabel
@onready var next_wave_button: Button = $NextWaveButton
@onready var level_up_overlay: Control = $LevelUpOverlay
@onready var level_up_panel: Panel = $LevelUpOverlay/LevelUpPanel
@onready var level_up_title: Label = $LevelUpOverlay/LevelUpPanel/LevelUpTitle
@onready var level_up_cards: HBoxContainer = $LevelUpOverlay/LevelUpPanel/LevelUpCards


func _ready() -> void:
	for p in [top_bar, shop_panel, deck_panel, stats_panel, level_up_panel]:
		p.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.12, 0.06, 0.94), Color(0.64, 0.45, 0.18, 1.0)))
	VisualAssets.apply_stone_button_style(reroll_button)
	VisualAssets.apply_cta_button_style(next_wave_button)
	VisualAssets.add_hover_pop(reroll_button, 1.04)
	VisualAssets.add_hover_pop(next_wave_button, 1.04)

	reroll_button.pressed.connect(_on_reroll_pressed)
	next_wave_button.pressed.connect(_on_next_wave_pressed)
	RunData.shop_reroll_count = 0
	current_offers = ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, 4)
	_refresh_all()
	_check_level_up_popup()


func _refresh_all() -> void:
	var cleared_wave := maxi(1, RunData.current_wave - 1)
	wave_status_label.text = "第 %d 波完成 · 波间补给" % cleared_wave
	brain_label.text = "%d   (Lv.%d)" % [RunData.brains, RunData.player_level]
	var mod := RunData.next_wave_mod
	next_wave_banner.text = "第 %d/%d 波预告: 【%s】 %s" % [RunData.current_wave, RunData.max_waves, str(mod.get("name", "常规")), str(mod.get("desc", ""))]
	next_wave_button.text = "进入第 %d 波" % RunData.current_wave

	var rcost := ShopService.get_reroll_cost(RunData.shop_reroll_count, RunData.current_wave)
	reroll_button.text = "免费刷新 (%d)" % RunData.free_rerolls if rcost == 0 else "刷新货架 (%d 脑币)" % rcost
	reroll_button.disabled = (RunData.brains < rcost and rcost > 0)
	_render_offers()
	_render_deck()
	_render_stats()


func _check_level_up_popup() -> void:
	if RunData.pending_level_ups <= 0:
		level_up_overlay.visible = false
		return
	level_up_overlay.visible = true
	level_up_title.text = "★ 升至 Lv.%d！选择 1 项属性强化 (剩余 %d 次) ★" % [RunData.player_level, RunData.pending_level_ups]
	for child in level_up_cards.get_children():
		child.queue_free()

	for choice in ShopService.roll_level_up_choices(4):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(226, 330)
		var is_rare := str(choice.get("rarity", "common")) == "rare"
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(
			Color(0.16, 0.22, 0.34, 0.96) if is_rare else Color(0.20, 0.14, 0.08, 0.96),
			Color(0.38, 0.78, 1.0, 1.0) if is_rare else Color(0.75, 0.56, 0.22, 1.0)
		))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.22, 0.12, 0.98), Color(1.0, 0.90, 0.25, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.04)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14; vb.offset_top = 28; vb.offset_right = -14; vb.offset_bottom = -18
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 20)
		btn.add_child(vb)
		vb.add_child(_make_label("【稀有强化】" if is_rare else "【普通强化】", 15, Color(0.45, 0.85, 1.0) if is_rare else Color(0.65, 0.95, 0.55)))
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
	for child in offers_container.get_children():
		child.queue_free()

	for i in range(current_offers.size()):
		var offer: Dictionary = current_offers[i]
		var card := Panel.new()
		card.custom_minimum_size = Vector2(206, 266)
		var is_plant := str(offer["kind"]) == "plant"
		var can_merge := is_plant and RunData.can_merge_plant(str(offer["plant_id"]), int(offer["star"])) >= 0
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(
			Color(0.24, 0.18, 0.08, 0.96) if can_merge else Color(0.16, 0.11, 0.06, 0.95),
			Color(1.0, 0.85, 0.18, 1.0) if can_merge else Color(0.55, 0.38, 0.16, 1.0)
		))

		var icon := TextureRect.new()
		icon.position = Vector2(68, 14); icon.size = Vector2(70, 64)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = VisualAssets.get_plant_portrait(str(offer["plant_id"])) if is_plant else VisualAssets.get_texture(str(offer.get("icon_path", "res://assets/ui/icon_upgrade.png")))
		card.add_child(icon)

		if can_merge and not bool(offer.get("sold", false)):
			var m_lbl := _make_label("★ 可二合一升星!", 13, Color(1.0, 0.92, 0.25))
			m_lbl.position = Vector2(10, 4); m_lbl.size = Vector2(186, 20)
			card.add_child(m_lbl)

		var name_l := _make_label(str(offer["name"]), 16, StatPipeline.get_star_color(int(offer.get("star", 1))) if is_plant else Color(0.98, 0.92, 0.65))
		name_l.position = Vector2(10, 82); name_l.size = Vector2(186, 28)
		card.add_child(name_l)

		var desc_l := _make_label(str(offer["desc"]), 13, Color(0.92, 0.90, 0.82), true)
		desc_l.position = Vector2(12, 112); desc_l.size = Vector2(182, 92)
		card.add_child(desc_l)

		var buy_btn := Button.new()
		buy_btn.position = Vector2(12, 214); buy_btn.size = Vector2(122, 40)
		var sold := bool(offer.get("sold", false))
		var price := int(offer["price"])
		var deck_full := is_plant and RunData.deck.size() >= RunData.MAX_DECK_SIZE and not can_merge
		buy_btn.text = "已售" if sold else ("满槽" if deck_full else "购买 (%d)" % price)
		buy_btn.disabled = sold or deck_full or (RunData.brains < price)
		buy_btn.add_theme_font_size_override("font_size", 15)
		VisualAssets.apply_cta_button_style(buy_btn)
		buy_btn.pressed.connect(_on_buy_offer.bind(i))
		card.add_child(buy_btn)

		var lock_btn := Button.new()
		lock_btn.position = Vector2(140, 214); lock_btn.size = Vector2(54, 40)
		lock_btn.text = "已锁" if bool(offer.get("locked", false)) else "锁定"
		lock_btn.disabled = sold
		lock_btn.add_theme_font_size_override("font_size", 13)
		VisualAssets.apply_stone_button_style(lock_btn)
		lock_btn.pressed.connect(func() -> void:
			current_offers[i]["locked"] = not bool(current_offers[i].get("locked", false))
			_render_offers()
		)
		card.add_child(lock_btn)
		offers_container.add_child(card)


func _on_buy_offer(idx: int) -> void:
	var offer: Dictionary = current_offers[idx]
	var price := int(offer["price"])
	if bool(offer.get("sold", false)) or not RunData.spend_brains(price):
		return
	if str(offer["kind"]) == "plant":
		RunData.add_plant_card(str(offer["plant_id"]), int(offer["star"]), true)
	else:
		var it := DataRegistry.get_item(str(offer["item_id"]))
		if it:
			RunData.owned_items.append(it.item_id)
			RunData.apply_stat_deltas(it.stat_mods)
	offer["sold"] = true
	offer["locked"] = false
	_refresh_all()


func _on_reroll_pressed() -> void:
	var cost := ShopService.get_reroll_cost(RunData.shop_reroll_count, RunData.current_wave)
	if cost == 0:
		RunData.free_rerolls = maxi(0, RunData.free_rerolls - 1)
	else:
		if not RunData.spend_brains(cost):
			return
		RunData.shop_reroll_count += 1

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
	for child in deck_container.get_children():
		child.queue_free()
	deck_header_label.text = "我的卡槽 (%d/%d) · 点击可回收换 50%% 脑币" % [RunData.deck.size(), RunData.MAX_DECK_SIZE]
	var syn := StatPipeline.get_tag_synergy_bonuses(RunData.deck)
	var labels: Array = syn.get("labels", [])
	synergy_label.text = "激活羁绊: " + " | ".join(labels) if labels.size() > 0 else "凑齐 2 张同标签植物激活套装"

	for i in range(RunData.MAX_DECK_SIZE):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(134, 186)
		if i < RunData.deck.size():
			var slot: Dictionary = RunData.deck[i]
			var pid := str(slot["plant_id"])
			var star := int(slot["star"])
			var pd := DataRegistry.get_plant(pid)
			var star_col := StatPipeline.get_star_color(star)
			slot_btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.18, 0.13, 0.08, 0.96), star_col))

			var img := TextureRect.new()
			img.position = Vector2(22, 14); img.size = Vector2(90, 84)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			img.texture = VisualAssets.get_plant_card_texture(pid)
			slot_btn.add_child(img)

			var star_l := _make_label(StatPipeline.get_star_text(star), 16, star_col)
			star_l.position = Vector2(8, 104); star_l.size = Vector2(118, 24)
			slot_btn.add_child(star_l)

			var name_l := _make_label(pd.plant_name if pd else pid, 15, Color(0.98, 0.96, 0.88))
			name_l.position = Vector2(6, 128); name_l.size = Vector2(122, 24)
			slot_btn.add_child(name_l)

			var refund := maxi(8, int(round(float(ShopService.get_card_price(pid, star)) * 0.5)))
			var sell_l := _make_label("回收 +%d" % refund if RunData.deck.size() > 1 else "保底卡", 13, Color(0.95, 0.85, 0.45))
			sell_l.position = Vector2(6, 154); sell_l.size = Vector2(122, 22)
			slot_btn.add_child(sell_l)

			slot_btn.disabled = RunData.deck.size() <= 1
			slot_btn.pressed.connect(func() -> void:
				RunData.recycle_deck_slot(i)
				_refresh_all()
			)
		else:
			slot_btn.disabled = true
			slot_btn.text = "空卡槽"
			slot_btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.10, 0.08, 0.05, 0.55), Color(0.35, 0.25, 0.14, 0.6)))
		deck_container.add_child(slot_btn)


func _render_stats() -> void:
	var totals := StatPipeline.get_total_stats()
	var lines: Array[String] = []
	for k in StatPipeline.STAT_KEYS:
		lines.append("%s:  %s" % [StatPipeline.STAT_NAMES[k], StatPipeline.format_stat_value(k, float(totals[k]))])
	stats_list_label.text = "\n\n".join(lines)
	var th := DataRegistry.get_theme(RunData.selected_theme_id)
	items_count_label.text = "已购饰品: %d 件\n主题: %s" % [RunData.owned_items.size(), th.display_name if th else "阳光前院"]


func _make_label(txt: String, font_sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _on_next_wave_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")
