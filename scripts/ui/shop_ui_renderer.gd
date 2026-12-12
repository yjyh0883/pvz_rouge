extends RefCounted
class_name ShopUIRenderer

## 商店货架与底部卡槽渲染器（拆分自 ShopUI 以保持脚本精简可读）


static func render_offers(shop_ui: ShopUI, container: HBoxContainer, offers: Array[Dictionary], replace_idx: int) -> void:
	for child in container.get_children():
		child.queue_free()

	var is_deck_full := RunData.deck.size() >= RunData.MAX_DECK_SIZE
	for i in range(offers.size()):
		var offer: Dictionary = offers[i]
		var card := Panel.new()
		card.custom_minimum_size = Vector2(206, 266)
		var is_plant := str(offer.get("kind", "")) == "plant"
		var pid := str(offer.get("plant_id", ""))
		var star := int(offer.get("star", 1))
		var exp_gain := int(offer.get("exp_gain", PlantGrowthService.get_card_exp_value(star)))
		var owned_idx := RunData.find_plant_slot(pid) if is_plant else -1
		var is_owned := owned_idx >= 0
		var owned_tier := int(RunData.deck[owned_idx].get("star", 1)) if is_owned else 0
		var owned_exp := int(RunData.deck[owned_idx].get("exp", 0)) if is_owned else 0
		var is_max_owned := is_owned and owned_tier >= PlantGrowthService.MAX_TIER
		var can_upgrade := is_owned and not is_max_owned
		var need_replace := is_plant and not is_owned and is_deck_full
		var is_replacing_this := (replace_idx == i)

		var bg_col := Color(0.28, 0.16, 0.08, 0.98) if is_replacing_this else (Color(0.24, 0.18, 0.08, 0.96) if can_upgrade else (Color(0.20, 0.14, 0.24, 0.96) if is_max_owned else Color(0.16, 0.11, 0.06, 0.95)))
		var bd_col := Color(1.0, 0.62, 0.18, 1.0) if is_replacing_this else (Color(1.0, 0.85, 0.18, 1.0) if can_upgrade else (Color(0.84, 0.54, 1.0, 1.0) if is_max_owned else Color(0.55, 0.38, 0.16, 1.0)))
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(bg_col, bd_col))

		var icon := TextureRect.new()
		icon.position = Vector2(68, 18); icon.size = Vector2(70, 60)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = VisualAssets.get_plant_portrait(pid) if is_plant else VisualAssets.get_texture(str(offer.get("icon_path", "res://assets/ui/icon_upgrade.png")))
		card.add_child(icon)

		var sold := bool(offer.get("sold", false))
		var top_tag := _get_offer_top_tag(offer, is_plant, is_owned, owned_tier, owned_exp, exp_gain, need_replace, is_replacing_this)
		if top_tag != "" and not sold:
			var tag_col := Color(1.0, 0.92, 0.25) if can_upgrade else (Color(0.92, 0.68, 1.0) if is_max_owned else (Color(1.0, 0.72, 0.32) if need_replace else Color(0.45, 0.94, 1.0)))
			var m_lbl := _make_label(top_tag, 12, tag_col)
			m_lbl.position = Vector2(6, 4); m_lbl.size = Vector2(194, 18); card.add_child(m_lbl)

		var name_l := _make_label(str(offer["name"]), 16, StatPipeline.get_star_color(star) if is_plant else Color(0.98, 0.92, 0.65))
		name_l.position = Vector2(10, 80); name_l.size = Vector2(186, 26); card.add_child(name_l)

		var desc_txt := str(offer["desc"])
		if can_upgrade and not sold:
			desc_txt = "%s\n%s" % [PlantGrowthService.format_upgrade_preview(pid, owned_tier, owned_exp, exp_gain), desc_txt]
		var desc_l := _make_label(desc_txt, 12, Color(0.92, 0.90, 0.82), true)
		desc_l.position = Vector2(10, 108); desc_l.size = Vector2(186, 98); card.add_child(desc_l)

		var pick_btn := Button.new()
		pick_btn.position = Vector2(12, 214); pick_btn.size = Vector2(122, 40)
		var no_picks := RunData.shop_picks_remaining <= 0
		pick_btn.text = _get_pick_button_text(sold, no_picks, can_upgrade, is_max_owned, need_replace, is_replacing_this, exp_gain)
		pick_btn.disabled = sold or no_picks
		pick_btn.add_theme_font_size_override("font_size", 14); VisualAssets.apply_cta_button_style(pick_btn)
		pick_btn.pressed.connect(shop_ui._on_pick_offer.bind(i)); card.add_child(pick_btn)

		var lock_btn := Button.new()
		lock_btn.position = Vector2(140, 214); lock_btn.size = Vector2(54, 40)
		lock_btn.text = "已锁" if bool(offer.get("locked", false)) else "锁定"; lock_btn.disabled = sold
		lock_btn.add_theme_font_size_override("font_size", 13); VisualAssets.apply_stone_button_style(lock_btn)
		lock_btn.pressed.connect(shop_ui._on_toggle_lock_offer.bind(i))
		card.add_child(lock_btn); container.add_child(card)


static func render_deck(shop_ui: ShopUI, container: HBoxContainer, header_lbl: Label, syn_lbl: Label, replace_idx: int, confirm_decompose_idx: int) -> void:
	for child in container.get_children():
		child.queue_free()

	var is_replacing := replace_idx >= 0
	header_lbl.text = "请选择要替换的卡槽（返还对应脑细胞）" if is_replacing else ("我的卡槽 (%d/%d) · 唯一槽位 · 点击两下分解萃取" % [RunData.deck.size(), RunData.MAX_DECK_SIZE])
	var syn := StatPipeline.get_tag_synergy_bonuses(RunData.deck, RunData.owned_items)
	var labels: Array = syn.get("labels", [])
	syn_lbl.text = "激活羁绊(植物+饰品): " + " | ".join(labels) if labels.size() > 0 else "植物+饰品凑齐 2 个同标签激活套装"

	for i in range(RunData.MAX_DECK_SIZE):
		var slot_btn := Button.new(); slot_btn.custom_minimum_size = Vector2(134, 186)
		if i < RunData.deck.size():
			var slot: Dictionary = PlantGrowthService.normalize_slot(RunData.deck[i])
			var pid := str(slot["plant_id"]); var tier := int(slot["star"]); var exp := int(slot["exp"])
			var pd := DataRegistry.get_plant(pid); var tier_col := StatPipeline.get_star_color(tier)
			var is_im := (pid == "imitater")
			var im_target := PlantGrowthService.get_imitater_target_id(RunData.deck, i) if is_im else ""
			var im_pd := DataRegistry.get_plant(im_target) if is_im else null
			var is_confirm := (not is_replacing and confirm_decompose_idx == i)
			var bd := Color(1.0, 0.62, 0.18, 1.0) if is_replacing else (Color(1.0, 0.35, 0.32, 1.0) if is_confirm else tier_col)
			var bg := Color(0.28, 0.16, 0.08, 0.96) if is_replacing else (Color(0.28, 0.10, 0.10, 0.96) if is_confirm else Color(0.18, 0.13, 0.08, 0.96))
			slot_btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg, bd))

			var img := TextureRect.new(); img.position = Vector2(26, 12); img.size = Vector2(82, 74)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE; img.texture = VisualAssets.get_plant_card_texture(pid); slot_btn.add_child(img)

			var tier_l := _make_label("%s · %s" % [StatPipeline.get_star_text(tier), PlantGrowthService.format_exp_text(tier, exp)], 12, tier_col)
			tier_l.position = Vector2(4, 90); tier_l.size = Vector2(126, 20); slot_btn.add_child(tier_l)
			_add_exp_bar(slot_btn, tier, exp)

			var name_txt := ("模仿→%s" % (im_pd.plant_name if im_pd else im_target)) if is_im else (pd.plant_name if pd else pid)
			var name_l := _make_label(name_txt, 14, Color(0.84, 0.80, 1.0) if is_im else Color(0.98, 0.96, 0.88))
			name_l.position = Vector2(4, 124); name_l.size = Vector2(126, 22); slot_btn.add_child(name_l)

			var refund := PlantGrowthService.get_decompose_exp(tier, exp)
			var act_txt := ("⇄ 替换 (+%d脑)" % refund) if is_replacing else ("⚠ 再点确认分解" if is_confirm else ("+%d 脑细胞" % refund if RunData.deck.size() > 1 else "保底卡"))
			var act_col := Color(1.0, 0.82, 0.30) if is_replacing else (Color(1.0, 0.45, 0.40) if is_confirm else Color(1.0, 0.72, 0.88))
			var sell_l := _make_label(act_txt, 12, act_col); sell_l.position = Vector2(4, 152); sell_l.size = Vector2(126, 22); slot_btn.add_child(sell_l)

			if is_im and not is_replacing:
				var cyc_btn := Button.new(); cyc_btn.position = Vector2(76, 4); cyc_btn.size = Vector2(54, 22)
				cyc_btn.text = "换目标"; cyc_btn.add_theme_font_size_override("font_size", 11)
				VisualAssets.apply_small_button_style(cyc_btn)
				cyc_btn.pressed.connect(shop_ui._on_cycle_imitater.bind(i)); slot_btn.add_child(cyc_btn)

			var tr := PlantGrowthService.get_tier_trait(pid, maxi(3, tier))
			var tr_hint := ("\n%s" % str(tr["desc"])) if not tr.is_empty() else ""
			slot_btn.tooltip_text = "%s (%s · %s)%s" % [name_txt, StatPipeline.get_star_text(tier), PlantGrowthService.format_exp_text(tier, exp), tr_hint]
			slot_btn.disabled = (not is_replacing) and (RunData.deck.size() <= 1)
			slot_btn.pressed.connect(shop_ui._on_deck_slot_clicked.bind(i))
		else:
			slot_btn.disabled = true; slot_btn.text = "空卡槽"
			slot_btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.10, 0.08, 0.05, 0.55), Color(0.35, 0.25, 0.14, 0.6)))
		container.add_child(slot_btn)


static func _add_exp_bar(parent: Control, tier: int, exp: int) -> void:
	var bar := ProgressBar.new()
	bar.position = Vector2(14, 112); bar.size = Vector2(106, 8); bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need := PlantGrowthService.get_exp_to_next(tier)
	bar.max_value = maxf(1.0, float(need))
	bar.value = bar.max_value if tier >= PlantGrowthService.MAX_TIER else float(clampi(exp, 0, need))
	var bs := VisualAssets.make_health_bar_styles(PlantGrowthService.get_tier_color(tier))
	bar.add_theme_stylebox_override("background", bs["background"]); bar.add_theme_stylebox_override("fill", bs["fill"])
	parent.add_child(bar)


static func _get_offer_top_tag(offer: Dictionary, is_plant: bool, is_owned: bool, cur_tier: int, cur_exp: int, exp_gain: int, need_replace: bool, replacing_this: bool) -> String:
	if not is_plant:
		return str(offer.get("counter_tag", ""))
	if is_owned:
		if cur_tier >= PlantGrowthService.MAX_TIER:
			return "★ 已满阶 · 萃取 +%d脑" % PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS
		var sim := PlantGrowthService.simulate_exp_gain(cur_tier, cur_exp, exp_gain)
		if int(sim["tier"]) > cur_tier:
			return "★ 进阶 → %d阶!" % int(sim["tier"])
		return "★ 经验 +%d (%d/%d)" % [exp_gain, int(sim["exp"]), PlantGrowthService.get_exp_to_next(cur_tier)]
	if replacing_this:
		return "⇄ 请点击下方要替换的卡槽"
	if need_replace:
		return "⇄ 满槽可点击替换入队"
	return str(offer.get("counter_tag", ""))


static func _get_pick_button_text(sold: bool, no_picks: bool, can_upgrade: bool, is_max_owned: bool, need_replace: bool, replacing_this: bool, exp_gain: int) -> String:
	if sold: return "已选"
	if no_picks: return "次数耗尽"
	if can_upgrade: return "★ 进阶 +%dEXP" % exp_gain
	if is_max_owned: return "★ +%d脑细胞" % PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS
	if replacing_this: return "取消替换"
	if need_replace: return "⇄ 替换入队"
	return "免费选取"


static func _make_label(txt: String, font_sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
