extends RefCounted
class_name ShopUIRenderer


static func render_offers(shop_ui: ShopUI, container: HBoxContainer, offers: Array[Dictionary], replace_idx: int) -> void:
	for child in container.get_children():
		child.queue_free()

	var count := offers.size()
	var dims: Dictionary = ShopMobileLayoutHelper.get_offer_card_width(container, count)
	var card_w: float = float(dims["card_w"])
	container.add_theme_constant_override("separation", int(dims["sep"]))
	var is_deck_full := RunData.deck.size() >= RunData.MAX_ROSTER_SIZE
	var lock_ban := BrainTraitService.is_shop_lock_disabled(RunData)

	for i in range(count):
		var offer: Dictionary = offers[i]
		var card := Panel.new()
		card.custom_minimum_size = Vector2(card_w, 288)
		var is_plant := str(offer.get("kind", "")) == "plant"
		var pid := str(offer.get("plant_id", ""))
		var star := int(offer.get("star", 1))
		var exp_gain := int(offer.get("exp_gain", PlantGrowthService.get_card_exp_value(star)))
		var price := int(offer.get("price", 25))
		var can_afford := RunData.can_afford_gold(price)
		var owned_idx := RunData.find_plant_slot(pid) if is_plant else -1
		var is_owned := owned_idx >= 0
		var owned_tier := int(RunData.deck[owned_idx].get("star", 1)) if is_owned else 0
		var owned_exp := int(RunData.deck[owned_idx].get("exp", 0)) if is_owned else 0
		var is_max_owned := is_owned and owned_tier >= PlantGrowthService.MAX_TIER
		var can_upgrade := is_owned and not is_max_owned
		var need_replace := is_plant and not is_owned and is_deck_full
		var is_replacing_this := (replace_idx == i)

		var rar_col := (StarterShopService.get_rarity_meta(str(offer.get("rarity", "common")))["color"] as Color) if is_plant else Color(0.62, 0.44, 0.20, 1.0)
		card.add_theme_stylebox_override("panel", ShopCardStyleHelper.make_offer_card_style(is_replacing_this, can_upgrade, rar_col))
		ShopCardStyleHelper.add_offer_icon_backdrop(card, card_w, is_plant)

		var icon := TextureRect.new()
		if card_w < 190.0:
			icon.position = Vector2(roundf((card_w - 58.0) * 0.42), 18.0); icon.size = Vector2(58.0, 58.0)
		else:
			icon.position = Vector2(roundf(card_w * 0.5 - 32.0), 16.0); icon.size = Vector2(64.0, 62.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = VisualAssets.get_plant_portrait(pid) if is_plant else VisualAssets.get_texture(str(offer.get("icon_path", "res://assets/ui/icon_upgrade.png")))
		card.add_child(icon)

		var sold := bool(offer.get("sold", false))
		var top_tag := _get_offer_top_tag(offer, is_plant, is_owned, owned_tier, owned_exp, exp_gain, need_replace, is_replacing_this)
		if top_tag != "" and not sold:
			var tp_bg := Color(0.99, 0.89, 0.42, 0.96) if can_upgrade else (Color(0.99, 0.80, 0.62, 0.96) if need_replace else Color(0.84, 0.94, 0.99, 0.96))
			var tp_rim := Color(0.46, 0.30, 0.06, 1.0) if can_upgrade else (Color(0.62, 0.28, 0.04, 1.0) if need_replace else Pvz1UiStyle.INK_BLUE)
			var tp := Panel.new(); tp.name = "TopTagPill"; tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tp.position = Vector2(12.0, 14.0); tp.size = Vector2(clampf(card_w - 84.0, 74.0, 114.0), 24.0)
			tp.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(tp_bg, tp_rim, 1, 5))
			tp.add_child(ShopCardStyleHelper.make_ink_clamped_label(top_tag, 12, Color(0.16, 0.08, 0.02), Vector2(3.0, 0.0), Vector2(tp.size.x - 6.0, 24.0), 18, true))
			card.add_child(tp)
		if is_plant and star >= 2 and not sold:
			ShopCardStyleHelper.add_tier_pill(card, star, StatPipeline.get_star_color(star))

		var disp_name := str(offer.get("name", ""))
		if is_plant:
			disp_name = disp_name.replace(" (1阶)", "")
		var name_col := StatPipeline.get_star_color(star).darkened(0.42) if (is_plant and star >= 2) else Pvz1UiStyle.INK_DARK
		card.add_child(ShopCardStyleHelper.make_ink_clamped_label(disp_name, 16, name_col, Vector2(6, 86), Vector2(card_w - 12, 28), 18, true))

		var pick_btn := Button.new()
		var btn_w := (card_w - 16.0) if lock_ban else (card_w - 64.0)
		pick_btn.position = Vector2(8.0, 234.0); pick_btn.size = Vector2(btn_w, 46.0)
		pick_btn.focus_mode = Control.FOCUS_NONE
		pick_btn.text = _get_pick_button_text(sold, can_afford, can_upgrade, is_max_owned, need_replace, is_replacing_this, price)
		if not sold:
			VisualAssets.apply_button_icon(pick_btn, "res://assets/ui/coin_gold.png", 20 if PlatformProfile.is_mobile() else 16)
		pick_btn.disabled = sold or (not can_afford and not is_replacing_this)
		pick_btn.clip_text = true; pick_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pick_btn.add_theme_font_size_override("font_size", FontStyles.sz(15 if lock_ban else 14, 18, 18))
		VisualAssets.apply_cta_button_style(pick_btn)
		UiLockIconHelper.tighten_button_margins(pick_btn, 8, 4)
		pick_btn.pressed.connect(shop_ui._on_pick_offer.bind(i)); card.add_child(pick_btn)

		var lock_btn: Button = null
		if not lock_ban:
			lock_btn = Button.new()
			lock_btn.position = Vector2(card_w - 50.0, 234.0); lock_btn.size = Vector2(44.0, 46.0)
			lock_btn.focus_mode = Control.FOCUS_NONE
			lock_btn.text = "已锁" if bool(offer.get("locked", false)) else "锁定"
			lock_btn.disabled = sold
			lock_btn.tooltip_text = ""
			lock_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
			VisualAssets.apply_stone_button_style(lock_btn)
			lock_btn.pressed.connect(shop_ui._on_toggle_lock_offer.bind(i))
		ShopThemeHelper.decorate_offer_card(card, lock_btn, offer, price, sold, card_w)
		if lock_btn != null:
			ShopMobileLayoutHelper.style_lock_button(lock_btn, bool(offer.get("locked", false)))
		MobileUiInspectHelper.attach_offer_inspect(shop_ui, card, offer, card_w)
		if lock_btn != null:
			card.add_child(lock_btn)
		container.add_child(card)


static func render_deck(shop_ui: ShopUI, container: HBoxContainer, header_lbl: Label, syn_lbl: Label, replace_idx: int, confirm_decompose_idx: int) -> void:
	for child in container.get_children():
		child.queue_free()

	var is_replacing := replace_idx >= 0
	header_lbl.clip_text = true; header_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_lbl.offset_right = 248.0
	syn_lbl.clip_text = true; syn_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var deck_panel := header_lbl.get_parent() as Control
	var panel_w: float = deck_panel.size.x if (deck_panel != null and deck_panel.size.x > 400.0) else 908.0
	syn_lbl.offset_left = 402.0; syn_lbl.offset_right = panel_w - 18.0
	var loadout_ids := LoadoutService.sanitize_loadout(RunData.deck, RunData.battle_loadout, RunData.card_slots)
	header_lbl.text = "选择替换植物" if is_replacing else ("植物库 %d  槽%d/%d" % [RunData.deck.size(), loadout_ids.size(), RunData.card_slots])
	if deck_panel != null:
		var cfg_btn := deck_panel.get_node_or_null("LoadoutCfgBtn") as Button
		if cfg_btn == null:
			cfg_btn = Button.new(); cfg_btn.name = "LoadoutCfgBtn"
			cfg_btn.position = Vector2(248.0, 5.0); cfg_btn.size = Vector2(142.0, 34.0)
			ShopMobileLayoutHelper.style_utility_button(cfg_btn, FontStyles.sz(14, 18, 18))
			cfg_btn.pressed.connect(shop_ui._on_open_loadout_chooser)
			deck_panel.add_child(cfg_btn)
		cfg_btn.text = "配置出战"

	var syn := StatPipeline.get_tag_synergy_bonuses(RunData.get_battle_deck(), RunData.owned_items)
	var labels: Array = syn.get("labels", [])
	var syn_full := "羁绊: " + " | ".join(labels) if labels.size() > 0 else "未激活羁绊"
	syn_lbl.text = syn_full; syn_lbl.tooltip_text = syn_full
	FontStyles.apply_title(header_lbl); FontStyles.apply_body(syn_lbl)
	syn_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
	syn_lbl.add_theme_color_override("font_color", Color(0.76, 0.98, 0.72) if labels.size() > 0 else Color(0.86, 0.84, 0.76))
	if deck_panel != null:
		var swell := deck_panel.get_node_or_null("DeckSynergyWell") as Panel
		if swell == null:
			swell = Panel.new(); swell.name = "DeckSynergyWell"; swell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			swell.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
			deck_panel.add_child(swell); deck_panel.move_child(swell, 0)
		swell.position = Vector2(syn_lbl.offset_left - 8.0, 5.0); swell.size = Vector2(maxf(120.0, syn_lbl.offset_right - syn_lbl.offset_left + 14.0), 34.0)
		var shit := deck_panel.get_node_or_null("DeckSynergyHit") as Button
		if shit == null:
			shit = Button.new(); shit.name = "DeckSynergyHit"; shit.flat = true; shit.focus_mode = Control.FOCUS_NONE
			var esb := StyleBoxEmpty.new()
			for st: String in ["normal", "hover", "pressed", "focus", "disabled"]: shit.add_theme_stylebox_override(st, esb)
			shit.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); MapRunInspectorOverlay.open(shop_ui, "items"))
			deck_panel.add_child(shit)
		shit.position = swell.position; shit.size = swell.size

	var shop_plant_ids: Dictionary = {}
	for ov: Dictionary in shop_ui.current_offers:
		if not bool(ov.get("sold", false)) and str(ov.get("kind", "")) == "plant":
			shop_plant_ids[str(ov.get("plant_id", ""))] = true

	var scroll_w: float = maxf(872.0, container.size.x)
	var slot_w: float = ShopMobileLayoutHelper.get_deck_slot_width(scroll_w)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(scroll_w, 198.0)
	scroll.size = Vector2(scroll_w, 198.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	container.add_child(scroll)
	TouchScrollGestureController.attach(scroll, "horizontal")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	scroll.add_child(row)

	var total_slots := maxi(RunData.card_slots, RunData.deck.size())
	for i in range(total_slots):
		var slot_btn := Button.new(); slot_btn.custom_minimum_size = Vector2(slot_w, 188.0)
		slot_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		slot_btn.focus_mode = Control.FOCUS_NONE
		if i < RunData.deck.size():
			var slot: Dictionary = PlantGrowthService.normalize_slot(RunData.deck[i])
			var pid := str(slot["plant_id"]); var tier := int(slot["star"]); var exp := int(slot["exp"])
			var in_battle := pid in loadout_ids
			var pd := DataRegistry.get_plant(pid); var tier_col := StatPipeline.get_star_color(tier)
			var is_im := (pid == "imitater")
			var im_target := PlantGrowthService.get_imitater_target_id(RunData.deck, i) if is_im else ""
			var im_pd := DataRegistry.get_plant(im_target) if is_im else null
			var is_confirm := (not is_replacing and confirm_decompose_idx == i)
			var match_shop := shop_plant_ids.has(pid) and tier < PlantGrowthService.MAX_TIER
			var sb := ShopCardStyleHelper.make_deck_card_style(is_replacing or match_shop, is_confirm, tier_col)
			slot_btn.add_theme_stylebox_override("normal", sb)
			slot_btn.add_theme_stylebox_override("hover", sb)
			slot_btn.add_theme_stylebox_override("pressed", sb)
			slot_btn.add_theme_stylebox_override("disabled", sb)
			slot_btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(10.0, 8.0), Vector2(slot_w - 20.0, 74.0)))

			var img := TextureRect.new(); img.position = Vector2(roundf((slot_w - 68.0) * 0.5), 12.0); img.size = Vector2(68.0, 66.0)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			img.texture = VisualAssets.get_plant_portrait(im_target if (is_im and im_target != "") else pid)
			if is_im:
				img.modulate = Color(0.74, 0.78, 0.94, 1.0)
			slot_btn.add_child(img)

			slot_btn.add_child(ShopCardStyleHelper.make_ink_clamped_label("%s · %s" % [StatPipeline.get_star_text(tier), PlantGrowthService.format_exp_text(tier, exp, pid).replace("EXP ", "")], 13, tier_col.darkened(0.40) if tier >= 2 else Pvz1UiStyle.INK_MUTED, Vector2(4.0, 86.0), Vector2(slot_w - 8.0, 20.0), 14, true))
			ShopCardStyleHelper.add_exp_bar(slot_btn, tier, exp, pid, slot_w)

			var name_txt := ("模仿→%s" % (im_pd.plant_name if im_pd else im_target)) if is_im else (pd.plant_name if pd else pid)
			if is_im and not is_replacing:
				var cyc := Button.new()
				cyc.clip_text = true; cyc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				cyc.position = Vector2(4.0, 120.0); cyc.size = Vector2(slot_w - 8.0, 28.0)
				cyc.text = "换目标 → %s" % (im_pd.plant_name if im_pd else im_target)
				cyc.add_theme_font_size_override("font_size", FontStyles.sz(13, 15, 16))
				cyc.tooltip_text = ""; cyc.focus_mode = Control.FOCUS_NONE
				VisualAssets.apply_small_button_style(cyc)
				cyc.pressed.connect(shop_ui._on_cycle_imitater.bind(i))
				slot_btn.add_child(cyc)
			else:
				slot_btn.add_child(ShopCardStyleHelper.make_ink_clamped_label(name_txt, 15, Color(0.26, 0.20, 0.48) if is_im else Pvz1UiStyle.INK_DARK, Vector2(4.0, 122.0), Vector2(slot_w - 8.0, 26.0), 16, true))

			var base_p := pd.shop_price if pd != null else 28
			var g_ref := EconomyService.get_plant_refund_gold(base_p, tier, exp)
			var e_ref := PlantGrowthService.get_decompose_exp(tier, exp)
			if is_replacing or is_confirm:
				var act_txt := ("替换 +%dG" % g_ref) if is_replacing else ("回收 +%dG +%d脑" % [g_ref, e_ref])
				var act_col := Color(0.62, 0.28, 0.04) if is_replacing else Pvz1UiStyle.INK_RED
				slot_btn.add_child(ShopCardStyleHelper.make_ink_clamped_label(act_txt, 13, act_col, Vector2(4.0, 154.0), Vector2(slot_w - 8.0, 24.0), 18, true))

			var ins_id := str(slot.get("inscription", ""))
			var ins_def := CardInscriptionService.get_def(ins_id) if ins_id != "" else {}
			ShopCardStyleHelper.add_deck_corner_badges(slot_btn, in_battle, ins_def, slot_w)
			slot_btn.tooltip_text = ""
			slot_btn.disabled = (not is_replacing) and (RunData.deck.size() <= 1)
			slot_btn.pressed.connect(shop_ui._on_deck_slot_clicked.bind(i))
		else:
			slot_btn.disabled = true; slot_btn.text = "空卡槽"
			slot_btn.add_theme_stylebox_override("disabled", Pvz1UiStyle.make_paper_card(Color(0.52, 0.39, 0.22, 0.72), 0, 0, ShopCardStyleHelper.PAPER_EMPTY))
			Pvz1UiStyle.apply_disabled_contrast(slot_btn, true)
		row.add_child(slot_btn)


static func render_logistics(shop_ui: ShopUI, box: Container) -> void:
	ShopServicesPanelHelper.render_camp_services(shop_ui, box, RunData)


static func _get_offer_top_tag(_offer: Dictionary, is_plant: bool, is_owned: bool, cur_tier: int, cur_exp: int, _exp_gain: int, need_replace: bool, replacing_this: bool) -> String:
	if not is_plant:
		var iid: String = str(_offer.get("item_id", ""))
		if VitalityEconomyService.is_expansion_vitality_item(iid):
			var mult: float = VitalityEconomyService.get_tier_price_mult(VitalityEconomyService.get_pricing_basis_lives(RunData))
			if mult > 1.01:
				return "扩容溢价 %.2f×" % mult
		return ""
	if is_owned:
		if cur_tier >= PlantGrowthService.MAX_TIER:
			return "已满阶"
		var need := maxi(1, PlantGrowthService.get_exp_to_next(cur_tier, str(_offer.get("plant_id", ""))))
		return "可进阶 %d/%d" % [clampi(cur_exp, 0, need), need]
	if replacing_this:
		return "请选择替换卡槽"
	return "可替换" if need_replace else ""


static func _get_pick_button_text(sold: bool, can_afford: bool, can_upgrade: bool, is_max_owned: bool, need_replace: bool, replacing_this: bool, price: int) -> String:
	if sold:
		return "已购买"
	if replacing_this:
		return "取消替换"
	var p_str := "%d" % price if can_afford else "%d 缺" % price
	if can_upgrade:
		return "进阶 %s" % p_str
	if is_max_owned:
		return "萃取 %s" % p_str
	if need_replace:
		return "替换 %s" % p_str
	return "购买 %s" % p_str


static func render_level_up_cards(_shop_ui: Node, container: HBoxContainer, on_picked: Callable) -> void:
	ShopCardStyleHelper.render_level_up_cards(container, on_picked)
