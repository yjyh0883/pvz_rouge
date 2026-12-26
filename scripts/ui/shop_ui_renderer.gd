extends RefCounted
class_name ShopUIRenderer




static func render_offers(shop_ui: ShopUI, container: HBoxContainer, offers: Array[Dictionary], replace_idx: int) -> void :
	for child in container.get_children():
		child.queue_free()

	var count: = offers.size()
	var card_w: = 136.0 if count >= 6 else (162.0 if count >= 5 else 206.0)
	container.add_theme_constant_override("separation", 8 if count >= 6 else (10 if count >= 5 else 14))
	var is_deck_full: = RunData.deck.size() >= RunData.MAX_ROSTER_SIZE

	for i in range(count):
		var offer: Dictionary = offers[i]
		var card: = Panel.new()
		card.custom_minimum_size = Vector2(card_w, 266)
		var is_plant: = str(offer.get("kind", "")) == "plant"
		var pid: = str(offer.get("plant_id", ""))
		var star: = int(offer.get("star", 1))
		var exp_gain: = int(offer.get("exp_gain", PlantGrowthService.get_card_exp_value(star)))
		var price: = int(offer.get("price", 25))
		var orig_price: = int(offer.get("orig_price", price))
		var can_afford: = RunData.can_afford_gold(price)
		var owned_idx: = RunData.find_plant_slot(pid) if is_plant else -1
		var is_owned: = owned_idx >= 0
		var owned_tier: = int(RunData.deck[owned_idx].get("star", 1)) if is_owned else 0
		var owned_exp: = int(RunData.deck[owned_idx].get("exp", 0)) if is_owned else 0
		var is_max_owned: = is_owned and owned_tier >= PlantGrowthService.MAX_TIER
		var can_upgrade: = is_owned and not is_max_owned
		var need_replace: = is_plant and not is_owned and is_deck_full
		var is_replacing_this: = (replace_idx == i)

		var rar_col: = (StarterShopService.get_rarity_meta(str(offer.get("rarity", "common")))["color"] as Color) if is_plant else Color(0.55, 0.38, 0.16, 1.0)
		var bg_col: = Color(0.28, 0.16, 0.08, 0.98) if is_replacing_this else (Color(0.24, 0.18, 0.08, 0.96) if can_upgrade else Color(0.16, 0.11, 0.06, 0.95))
		var bd_col: = Color(1.0, 0.62, 0.18, 1.0) if is_replacing_this else rar_col
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(bg_col, bd_col))

		var icon: = TextureRect.new()
		icon.position = Vector2(card_w * 0.5 - 32.0, 20);icon.size = Vector2(64, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = VisualAssets.get_plant_portrait(pid) if is_plant else VisualAssets.get_texture(str(offer.get("icon_path", "res://assets/ui/icon_upgrade.png")))
		card.add_child(icon)

		var sold: = bool(offer.get("sold", false))
		var top_tag: = _get_offer_top_tag(offer, is_plant, is_owned, owned_tier, owned_exp, exp_gain, need_replace, is_replacing_this)
		if top_tag != "" and not sold:
			var tag_col: = Color(1.0, 0.92, 0.25) if can_upgrade else (Color(1.0, 0.72, 0.32) if need_replace else Color(0.45, 0.94, 1.0))
			var m_lbl: = _make_label(top_tag, 11, tag_col)
			m_lbl.position = Vector2(4, 3);m_lbl.size = Vector2(card_w - 8, 18);card.add_child(m_lbl)

		var rar_tag: = ("[%s] " % str(StarterShopService.get_rarity_meta(str(offer.get("rarity", "common")))["short"])) if is_plant else ""
		var name_l: = _make_label(rar_tag + str(offer["name"]), 15 if count >= 5 else 16, StatPipeline.get_star_color(star) if (is_plant and star >= 2) else (rar_col if is_plant else Color(0.98, 0.92, 0.65)))
		FontStyles.apply_title(name_l)
		name_l.position = Vector2(6, 86);name_l.size = Vector2(card_w - 12, 24);name_l.clip_text = true; name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;card.add_child(name_l)


		if not sold and orig_price > price:
			var strike: = _make_strike_label("%d" % orig_price, 12, Color(0.84, 0.78, 0.7))
			strike.position = Vector2(12, 184);strike.size = Vector2(card_w - 24, 20)
			card.add_child(strike)

		var btn_w: = card_w - 70.0
		var pick_btn: = Button.new()
		pick_btn.position = Vector2(10, 214);pick_btn.size = Vector2(btn_w, 40)
		pick_btn.text = _get_pick_button_text(sold, can_afford, can_upgrade, is_max_owned, need_replace, is_replacing_this, price)
		if not sold:
			VisualAssets.apply_button_icon(pick_btn, "res://assets/ui/coin_gold.png", 22 if PlatformProfile.is_mobile() else 16)
		pick_btn.disabled = sold or ( not can_afford and not is_replacing_this)
		pick_btn.add_theme_font_size_override("font_size", FontStyles.sz(13 if count >= 5 else 14, 15));VisualAssets.apply_cta_button_style(pick_btn)
		pick_btn.pressed.connect(shop_ui._on_pick_offer.bind(i));card.add_child(pick_btn)

		var lock_btn: = Button.new()
		var lock_ban: = BrainTraitService.is_shop_lock_disabled(RunData)
		lock_btn.position = Vector2(14.0 + btn_w, 214);lock_btn.size = Vector2(48, 40)
		lock_btn.text = "禁锁" if lock_ban else ("已锁" if bool(offer.get("locked", false)) else "锁定")
		lock_btn.disabled = sold or lock_ban
		lock_btn.tooltip_text = "此大脑禁用锁定" if lock_ban else "锁定保留至下波"
		lock_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 14));VisualAssets.apply_stone_button_style(lock_btn)
		lock_btn.pressed.connect(shop_ui._on_toggle_lock_offer.bind(i))
		ShopThemeHelper.decorate_offer_card(card, lock_btn, offer, price, sold, card_w)
		MobileUiInspectHelper.attach_offer_inspect(shop_ui, card, offer, card_w)
		card.add_child(lock_btn);container.add_child(card)


static func render_deck(shop_ui: ShopUI, container: HBoxContainer, header_lbl: Label, syn_lbl: Label, replace_idx: int, confirm_decompose_idx: int) -> void :
	for child in container.get_children():
		child.queue_free()

	var is_replacing: = replace_idx >= 0
	header_lbl.offset_right = 356.0
	syn_lbl.offset_left = 508.0
	var loadout_ids: = LoadoutService.sanitize_loadout(RunData.deck, RunData.battle_loadout, RunData.card_slots)
	header_lbl.text = "选择替换植物" if is_replacing else ("植物库 %d  槽%d/%d" % [RunData.deck.size(), loadout_ids.size(), RunData.card_slots])
	var deck_panel: = header_lbl.get_parent()
	if deck_panel != null:
		var cfg_btn: = deck_panel.get_node_or_null("LoadoutCfgBtn") as Button
		if cfg_btn == null:
			cfg_btn = Button.new();cfg_btn.name = "LoadoutCfgBtn"
			cfg_btn.position = Vector2(364, 7);cfg_btn.size = Vector2(138, 28)
			cfg_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 14))
			VisualAssets.apply_small_button_style(cfg_btn)
			cfg_btn.pressed.connect(shop_ui._on_open_loadout_chooser)
			deck_panel.add_child(cfg_btn)
		cfg_btn.text = "配置出战 %d/%d" % [loadout_ids.size(), RunData.card_slots]

	var syn: = StatPipeline.get_tag_synergy_bonuses(RunData.get_battle_deck(), RunData.owned_items)
	var labels: Array = syn.get("labels", [])
	syn_lbl.text = "羁绊: " + " | ".join(labels) if labels.size() > 0 else "未激活羁绊"
	FontStyles.apply_title(header_lbl);FontStyles.apply_body(syn_lbl)

	var scroll: = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(872, 196)
	scroll.size = Vector2(872, 196)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	container.add_child(scroll)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	scroll.add_child(row)

	var total_slots: = maxi(RunData.card_slots, RunData.deck.size())
	for i in range(total_slots):
		var slot_btn: = Button.new();slot_btn.custom_minimum_size = Vector2(134, 186)
		if i < RunData.deck.size():
			var slot: Dictionary = PlantGrowthService.normalize_slot(RunData.deck[i])
			var pid: = str(slot["plant_id"]); var tier: = int(slot["star"]); var exp: = int(slot["exp"])
			var in_battle: = pid in loadout_ids
			var pd: = DataRegistry.get_plant(pid); var tier_col: = StatPipeline.get_star_color(tier)
			var is_im: = (pid == "imitater")
			var im_target: = PlantGrowthService.get_imitater_target_id(RunData.deck, i) if is_im else ""
			var im_pd: = DataRegistry.get_plant(im_target) if is_im else null
			var is_confirm: = ( not is_replacing and confirm_decompose_idx == i)
			var bd: = Color(1.0, 0.62, 0.18, 1.0) if is_replacing else (Color(1.0, 0.35, 0.32, 1.0) if is_confirm else tier_col)
			var bg: = Color(0.28, 0.16, 0.08, 0.96) if is_replacing else (Color(0.28, 0.1, 0.1, 0.96) if is_confirm else Color(0.18, 0.13, 0.08, 0.96))
			slot_btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg, bd))

			var img: = TextureRect.new();img.position = Vector2(26, 12);img.size = Vector2(82, 74)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE

			img.texture = VisualAssets.get_plant_card_texture(im_target if (is_im and im_target != "") else pid)
			if is_im:
				img.modulate = Color(0.74, 0.78, 0.94, 1.0)
			slot_btn.add_child(img)

			var tier_l: = _make_label("%s · %s" % [StatPipeline.get_star_text(tier), PlantGrowthService.format_exp_text(tier, exp, pid).replace("EXP ", "")], 12, tier_col)
			tier_l.position = Vector2(4, 90);tier_l.size = Vector2(126, 20);FontStyles.compact_label(tier_l, 12, 14, 16);slot_btn.add_child(tier_l)
			_add_exp_bar(slot_btn, tier, exp, pid)

			var name_txt: = ("模仿→%s" % (im_pd.plant_name if im_pd else im_target)) if is_im else (pd.plant_name if pd else pid)
			if is_im and not is_replacing:

				var cyc: = Button.new()
				cyc.position = Vector2(4, 120);cyc.size = Vector2(126, 28)
				cyc.text = "换目标 → %s" % (im_pd.plant_name if im_pd else im_target)
				cyc.add_theme_font_size_override("font_size", FontStyles.sz(12, 14))
				cyc.add_theme_constant_override("outline_size", 2)
				cyc.tooltip_text = "点击切换模仿目标：轮换卡槽内全部植物"
				VisualAssets.apply_small_button_style(cyc)
				cyc.pressed.connect(shop_ui._on_cycle_imitater.bind(i))
				slot_btn.add_child(cyc)
			else:
				var name_l: = _make_label(name_txt, 14, Color(0.84, 0.8, 1.0) if is_im else Color(0.98, 0.96, 0.88))
				name_l.position = Vector2(4, 124);name_l.size = Vector2(126, 22);FontStyles.compact_label(name_l, 14, 15, 18);slot_btn.add_child(name_l)

			var base_p: = pd.shop_price if pd != null else 28
			var g_ref: = EconomyService.get_plant_refund_gold(base_p, tier, exp)
			var e_ref: = PlantGrowthService.get_decompose_exp(tier, exp)
			var act_txt: = ("替换 +%dG +%d脑" % [g_ref, e_ref]) if is_replacing else ("确认 +%dG" % g_ref if is_confirm else ("+%dG +%d脑" % [g_ref, e_ref] if RunData.deck.size() > 1 else "保底卡"))
			var act_col: = Color(1.0, 0.82, 0.3) if is_replacing else (Color(1.0, 0.45, 0.4) if is_confirm else Color(1.0, 0.86, 0.36))
			var sell_l: = _make_label(act_txt, 11, act_col);sell_l.position = Vector2(4, 152);sell_l.size = Vector2(126, 22);slot_btn.add_child(sell_l)

			var ins_id: = str(slot.get("inscription", ""))
			var ins_def: = CardInscriptionService.get_def(ins_id) if ins_id != "" else {}
			var tr: = UtilityGrowthHelper.get_preview_trait(pid, tier)
			var tr_hint: = ("\n%s" % str(tr["desc"])) if not tr.is_empty() else ""
			var ins_hint: = ("\n铭文【%s】：%s" % [str(ins_def["name"]), str(ins_def["desc"])]) if not ins_def.is_empty() else ""
			if in_battle:
				var eq: = _make_label("出战", 10, Color(0.55, 1.0, 0.55))
				eq.position = Vector2(4, 3);eq.size = Vector2(34, 16);eq.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				slot_btn.add_child(eq)
			if not ins_def.is_empty():
				var il: = _make_label("[%s]" % str(ins_def["short"]), 10, ins_def["color"] as Color)
				il.position = Vector2(96, 3);il.size = Vector2(34, 16);il.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				slot_btn.add_child(il)
			slot_btn.tooltip_text = "%s %s %s%s%s" % [name_txt, StatPipeline.get_star_text(tier), PlantGrowthService.format_exp_text(tier, exp, pid), ins_hint, tr_hint]
			slot_btn.disabled = ( not is_replacing) and (RunData.deck.size() <= 1)
			slot_btn.pressed.connect(shop_ui._on_deck_slot_clicked.bind(i))
		else:
			slot_btn.disabled = true;slot_btn.text = "空卡槽"
			slot_btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.1, 0.08, 0.05, 0.55), Color(0.35, 0.25, 0.14, 0.6)))
		row.add_child(slot_btn)


static func render_logistics(shop_ui: ShopUI, box: Container) -> void :
	for c in box.get_children():
		box.remove_child(c); c.queue_free()
	var dmg_mowers: = RunData.damaged_mower_rows.size()
	var max_mowers: = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(RunData).size())
	var m_btn: = Button.new();m_btn.custom_minimum_size = Vector2(88, 40);m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_btn.text = "修车 %dG" % EconomyService.get_mower_repair_cost(RunData) if dmg_mowers > 0 else "推车 %d/%d" % [max_mowers, max_mowers]
	m_btn.disabled = dmg_mowers <= 0 or not RunData.can_afford_gold(EconomyService.get_mower_repair_cost(RunData))
	m_btn.add_theme_font_size_override("font_size", FontStyles.sz(11, 13, 15));VisualAssets.apply_stone_button_style(m_btn)
	m_btn.pressed.connect(shop_ui._on_repair_mower_pressed);box.add_child(m_btn)

	var max_hp: = RunModifierHelper.get_max_lives(RunData)
	var need_heal: = RunData.run_lives < max_hp
	var heal_cost: = EconomyService.get_heal_life_cost(RunData)
	var h_btn: = Button.new();h_btn.custom_minimum_size = Vector2(88, 40);h_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_btn.text = "已回血" if RunData.shop_heal_used else ("+1生命 %dG" % heal_cost if need_heal else "满 %d/%d" % [RunData.run_lives, max_hp])
	h_btn.disabled = RunData.shop_heal_used or ( not need_heal) or not RunData.can_afford_gold(heal_cost)
	h_btn.add_theme_font_size_override("font_size", FontStyles.sz(11, 13, 15));VisualAssets.apply_stone_button_style(h_btn)
	h_btn.pressed.connect(shop_ui._on_heal_life_pressed);box.add_child(h_btn)
	ShopThemeHelper.decorate_logistics_buttons(m_btn, h_btn)
	ShopThemeHelper.apply_mobile_logistics_buttons(m_btn, h_btn, need_heal, heal_cost)

	var ins_cost: = CardInscriptionService.get_workshop_cost(RunData)
	var ins_btn: = Button.new();ins_btn.custom_minimum_size = Vector2(84, 40);ins_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ins_btn.text = "已刻铭文" if shop_ui.inscription_used else ("铭文 免费" if ins_cost == 0 else ("铭文 %dG" % ins_cost))
	ins_btn.disabled = shop_ui.inscription_used or RunData.deck.is_empty() or (ins_cost > 0 and not RunData.can_afford_gold(ins_cost))
	ins_btn.add_theme_font_size_override("font_size", FontStyles.sz(11, 13, 15));VisualAssets.apply_small_button_style(ins_btn)
	ins_btn.tooltip_text = "刻录铭文，每店1次"
	ShopThemeHelper.apply_mobile_logistics_button(ins_btn)
	ins_btn.pressed.connect(shop_ui._on_inscribe_pressed);box.add_child(ins_btn)
	BossCurseShopPanel.append_purify(shop_ui, box, RunData);ShopServicesPanelHelper.append_services(shop_ui, box, RunData)


static func _add_exp_bar(parent: Control, tier: int, exp: int, plant_id: String = "") -> void :
	var bar: = ProgressBar.new()
	bar.position = Vector2(14, 112);bar.size = Vector2(106, 8);bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need: = PlantGrowthService.get_exp_to_next(tier, plant_id)
	bar.max_value = maxf(1.0, float(need))
	bar.value = bar.max_value if tier >= PlantGrowthService.MAX_TIER else float(clampi(exp, 0, need))
	var bs: = VisualAssets.make_health_bar_styles(PlantGrowthService.get_tier_color(tier))
	bar.add_theme_stylebox_override("background", bs["background"]);bar.add_theme_stylebox_override("fill", bs["fill"])
	parent.add_child(bar)


static func _make_strike_label(txt: String, font_sz: int, col: Color) -> RichTextLabel:
	var l: = RichTextLabel.new()
	l.bbcode_enabled = true;l.fit_content = true;l.scroll_active = false;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = "[center][color=#%s][s]%s[/s][/color][/center]" % [col.to_html(false), txt]
	l.add_theme_font_size_override("normal_font_size", FontStyles.sz(font_sz, 14, 18));l.add_theme_font_size_override("bold_font_size", FontStyles.sz(font_sz, 14, 18))
	return l

static func _get_offer_top_tag(offer: Dictionary, is_plant: bool, is_owned: bool, cur_tier: int, cur_exp: int, _exp_gain: int, need_replace: bool, replacing_this: bool) -> String:
	if not is_plant: return ""
	if is_owned:
		if cur_tier >= PlantGrowthService.MAX_TIER: return "已满阶"
		var need: = maxi(1, PlantGrowthService.get_exp_to_next(cur_tier, str(offer.get("plant_id", ""))))
		return "可进阶 %d/%d" % [clampi(cur_exp, 0, need), need]
	if replacing_this: return "请选择替换卡槽"
	return "可替换" if need_replace else ""

static func _get_pick_button_text(sold: bool, can_afford: bool, can_upgrade: bool, is_max_owned: bool, need_replace: bool, replacing_this: bool, price: int) -> String:
	if sold: return "已购买"
	if replacing_this: return "取消替换"
	var p_str: = "%d" % price if can_afford else "%d 缺" % price
	if can_upgrade: return "进阶 %s" % p_str
	if is_max_owned: return "萃取 %s" % p_str
	if need_replace: return "替换 %s" % p_str
	return "购买 %s" % p_str

static func render_level_up_cards(shop_ui: Node, container: HBoxContainer, on_picked: Callable) -> void :
	for child in container.get_children():
		child.queue_free()
	var telemetry_choices: Array[Dictionary] = ShopService.roll_level_up_choices(4)
	RunTelemetryService.present(RunData, "chip", telemetry_choices)
	for choice in telemetry_choices:
		var btn: = Button.new();btn.custom_minimum_size = Vector2(226, 330)
		var kind: = str(choice.get("kind", ""))
		var is_mut: = kind == "mutator"; var is_duo: = kind == "duo"; var is_brain: = kind == "brain_trait"
		var r: = str(choice.get("rarity", "common"))
		var is_epic: = r == "epic"; var is_rare: = r == "rare"
		var bg_c: = Color(0.28, 0.12, 0.24, 0.98) if is_duo else (Color(0.18, 0.12, 0.3, 0.98) if is_brain else (Color(0.14, 0.2, 0.28, 0.98) if is_mut else (Color(0.24, 0.12, 0.32, 0.98) if is_epic else (Color(0.16, 0.22, 0.34, 0.96) if is_rare else Color(0.2, 0.14, 0.08, 0.96)))))
		var bd_c: = Color(1.0, 0.46, 0.88, 1.0) if is_duo else (Color(1.0, 0.72, 0.36, 1.0) if is_brain else (Color(0.42, 0.92, 0.98, 1.0) if is_mut else (Color(1.0, 0.78, 0.2, 1.0) if is_epic else (Color(0.38, 0.78, 1.0, 1.0) if is_rare else Color(0.75, 0.56, 0.22, 1.0)))))
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg_c, bd_c))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.22, 0.12, 0.98), Color(1.0, 0.9, 0.25, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.04)
		var vb: = VBoxContainer.new();vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14;vb.offset_top = 28;vb.offset_right = -14;vb.offset_bottom = -18
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE;vb.add_theme_constant_override("separation", 20);btn.add_child(vb)
		var tag_t: = ("大脑特性 · %s" % str(choice.get("arch_name", ""))) if is_brain else (("双核共振 · %s" % str(choice.get("arch_name", ""))) if is_duo else (("流派机制 · %s" % str(choice.get("arch_name", ""))) if is_mut else ("史诗芯片" if is_epic else ("稀有芯片" if is_rare else "基础芯片"))))
		var tag_c: = Color(1.0, 0.56, 0.92) if is_duo else (Color(0.48, 0.96, 1.0) if is_mut else (Color(1.0, 0.8, 0.24) if is_epic else (Color(0.45, 0.85, 1.0) if is_rare else Color(0.65, 0.95, 0.55))))
		vb.add_child(_make_label(tag_t, 15, tag_c))
		vb.add_child(_make_label(str(choice["title"]), 24, Color(1.0, 0.92, 0.38)))
		vb.add_child(_make_label(str(choice["stat_label"]), 21, Color(0.98, 0.96, 0.88), true))
		btn.pressed.connect(on_picked.bind(choice, bd_c))
		container.add_child(btn)


static func _make_label(txt: String, font_sz: int, col: Color, wrap: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(font_sz, maxi(13, font_sz + 2), maxi(18, font_sz + 3)));l.add_theme_color_override("font_color", col);l.add_theme_constant_override("outline_size", 2);l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.92))
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
