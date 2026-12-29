extends RefCounted
class_name ShopCardStyleHelper

## 商店货架/卡组/升级芯片 PvZ1 暖橡木羊皮纸样式助手（零 Autoload 静态引用）

const PAPER_NORMAL := Color(0.96, 0.91, 0.79, 0.99)
const PAPER_UPGRADE := Color(0.99, 0.94, 0.76, 0.99)
const PAPER_REPLACE := Color(0.99, 0.88, 0.76, 0.99)
const PAPER_CONFIRM := Color(0.99, 0.84, 0.80, 0.99)
const PAPER_EMPTY := Color(0.84, 0.78, 0.65, 0.62)


static func make_offer_card_style(is_replacing: bool, can_upgrade: bool, rar_col: Color) -> StyleBoxFlat:
	var bg := PAPER_REPLACE if is_replacing else (PAPER_UPGRADE if can_upgrade else PAPER_NORMAL)
	var bd := Color(0.88, 0.44, 0.10, 1.0) if is_replacing else rar_col.darkened(0.08)
	var sb := Pvz1UiStyle.make_paper_card(bd, 0, 0, bg)
	sb.set_border_width_all(3 if (is_replacing or can_upgrade) else 2)
	sb.border_width_bottom = 4
	return sb


static func make_deck_card_style(is_replacing: bool, is_confirm: bool, tier_col: Color) -> StyleBoxFlat:
	var bg := PAPER_REPLACE if is_replacing else (PAPER_CONFIRM if is_confirm else PAPER_NORMAL)
	var bd := Color(0.92, 0.48, 0.10, 1.0) if is_replacing else (Pvz1UiStyle.INK_RED if is_confirm else tier_col.darkened(0.14))
	var sb := Pvz1UiStyle.make_paper_card(bd, 0, 0, bg)
	sb.set_border_width_all(3 if (is_replacing or is_confirm) else 2)
	sb.border_width_bottom = 4
	return sb


static func make_ink_clamped_label(txt: String, font_sz: int, col: Color, pos: Vector2, sz: Vector2, mob_floor: int = 0, use_title: bool = false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2.ZERO
	if use_title:
		FontStyles.apply_title(l)
	else:
		FontStyles.apply_body(l)
	var fl := mob_floor if mob_floor > 0 else maxi(13, font_sz + 2)
	l.add_theme_font_size_override("font_size", FontStyles.sz(font_sz, fl, maxi(19, fl + 2)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.position = pos
	l.size = sz
	l.text = txt
	return l


static func make_item_trunk_backdrop(pos: Vector2, sz: Vector2) -> Panel:
	var plate := Panel.new()
	plate.position = pos; plate.size = sz; plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.32, 0.21, 0.12, 0.98), Color(0.76, 0.56, 0.24, 0.95), 2, 7))
	var sheen := ColorRect.new()
	sheen.position = Vector2(4.0, 4.0); sheen.size = Vector2(maxf(8.0, sz.x - 8.0), maxf(8.0, sz.y * 0.30))
	sheen.color = Color(1.0, 0.88, 0.62, 0.12); sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(sheen)
	return plate


static func add_offer_icon_backdrop(card: Panel, card_w: float, is_plant: bool = true) -> void:
	var pos := Vector2(10.0, 12.0); var sz := Vector2(card_w - 20.0, 72.0)
	if is_plant: card.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(pos, sz))
	else: card.add_child(make_item_trunk_backdrop(pos, sz))


static func add_tier_pill(card: Panel, star: int, star_col: Color) -> void:
	var tp := PanelContainer.new()
	tp.position = Vector2(6.0, 52.0)
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := Pvz1UiStyle.make_wood_pill(Color(0.28, 0.18, 0.06, 0.96), star_col, 5, 5, 1)
	tp.add_theme_stylebox_override("panel", tsb)
	var tl := Pvz1UiStyle.make_wood_label("%d阶" % star, 13, 14, star_col, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	tp.add_child(tl)
	card.add_child(tp)


static func add_exp_bar(parent: Control, tier: int, exp: int, plant_id: String = "", slot_w: float = 136.0) -> void:
	var bar := ProgressBar.new()
	bar.name = "TierExpBar"
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := VisualAssets.make_health_bar_styles(PlantGrowthService.get_tier_color(tier))
	for k: String in ["background", "fill"]:
		var sb := bs[k] as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = 0
			sb.content_margin_right = 0
			sb.content_margin_top = 0
			sb.content_margin_bottom = 0
	var bg_sb := bs["background"] as StyleBoxFlat
	if bg_sb != null:
		bg_sb.bg_color = Color(0.28, 0.20, 0.12, 0.92)
		bg_sb.border_color = Color(0.50, 0.36, 0.20, 0.90)
	bar.add_theme_stylebox_override("background", bs["background"])
	bar.add_theme_stylebox_override("fill", bs["fill"])
	var need := PlantGrowthService.get_exp_to_next(tier, plant_id)
	var bar_w: float = maxf(60.0, slot_w - 30.0)
	bar.max_value = maxf(1.0, float(need))
	bar.value = bar.max_value if tier >= PlantGrowthService.MAX_TIER else float(clampi(exp, 0, need))
	bar.custom_minimum_size = Vector2(bar_w, 8.0)
	bar.position = Vector2(15.0, 108.0)
	bar.size = Vector2(bar_w, 8.0)
	parent.add_child(bar)


static func add_deck_corner_badges(slot_btn: Button, in_battle: bool, ins_def: Dictionary, slot_w: float = 136.0) -> void:
	if in_battle:
		var ep := Panel.new()
		ep.position = Vector2(4.0, 4.0)
		ep.size = Vector2(48.0, 24.0)
		ep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ep.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.16, 0.56, 0.18, 0.96), Color(0.68, 1.0, 0.58), 5, 0, 0))
		var eq := Label.new()
		eq.text = "出战"
		eq.set_anchors_preset(Control.PRESET_FULL_RECT)
		eq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eq.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		eq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eq.add_theme_font_size_override("font_size", FontStyles.sz(12, 18, 18))
		eq.add_theme_color_override("font_color", Color.WHITE)
		FontStyles.apply_title(eq)
		ep.add_child(eq)
		slot_btn.add_child(ep)
	if not ins_def.is_empty():
		var ic: Color = ins_def["color"] as Color
		var ip := Panel.new()
		ip.position = Vector2(slot_w - 56.0, 4.0)
		ip.size = Vector2(52.0, 24.0)
		ip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ip.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.24, 0.15, 0.08, 0.95), ic, 5, 0, 0))
		var il := Label.new()
		il.text = str(ins_def["short"])
		il.set_anchors_preset(Control.PRESET_FULL_RECT)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		il.mouse_filter = Control.MOUSE_FILTER_IGNORE
		il.add_theme_font_size_override("font_size", FontStyles.sz(12, 18, 18))
		il.add_theme_color_override("font_color", ic.lightened(0.22))
		FontStyles.apply_title(il)
		ip.add_child(il)
		slot_btn.add_child(ip)


static func render_level_up_cards(container: HBoxContainer, on_picked: Callable) -> void:
	for child in container.get_children():
		child.queue_free()
	var telemetry_choices: Array[Dictionary] = ShopService.roll_level_up_choices(4)
	RunTelemetryService.present(RunData, "chip", telemetry_choices)
	for choice: Dictionary in telemetry_choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(226, 330)
		var kind := str(choice.get("kind", ""))
		var is_mut := kind == "mutator"
		var is_duo := kind == "duo"
		var is_brain := kind == "brain_trait"
		var r := str(choice.get("rarity", "common"))
		var is_epic := r == "epic"
		var is_rare := r == "rare"
		var bd_c := Color(0.84, 0.28, 0.68) if is_duo else (Color(0.88, 0.56, 0.16) if is_brain else (Color(0.18, 0.60, 0.72) if is_mut else (Color(0.76, 0.46, 0.10) if is_epic else (Color(0.20, 0.50, 0.78) if is_rare else Pvz1UiStyle.WOOD_RIM))))
		var n_sb := Pvz1UiStyle.make_paper_card(bd_c, 0, 0, Color(0.96, 0.91, 0.78, 0.99))
		n_sb.set_border_width_all(4)
		var h_sb := Pvz1UiStyle.make_paper_card(Color(1.0, 0.84, 0.20), 0, 0, Color(1.0, 0.97, 0.86, 1.0))
		h_sb.set_border_width_all(4)
		btn.add_theme_stylebox_override("normal", n_sb)
		btn.add_theme_stylebox_override("hover", h_sb)
		btn.add_theme_stylebox_override("pressed", h_sb)
		btn.add_theme_stylebox_override("focus", h_sb)
		VisualAssets.add_hover_pop(btn, 1.04)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14; vb.offset_top = 24; vb.offset_right = -14; vb.offset_bottom = -18
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 18)
		btn.add_child(vb)

		var tag_t := ("大脑特性 · %s" % str(choice.get("arch_name", ""))) if is_brain else (("双核共振 · %s" % str(choice.get("arch_name", ""))) if is_duo else (("流派机制 · %s" % str(choice.get("arch_name", ""))) if is_mut else ("史诗芯片" if is_epic else ("稀有芯片" if is_rare else "基础芯片"))))
		var tag_pill := PanelContainer.new()
		tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.28, 0.17, 0.08, 0.96), bd_c, 6, 8, 4))
		var tag_l := Pvz1UiStyle.make_wood_label(tag_t, 14, 15, Color(1.0, 0.95, 0.78), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		tag_pill.add_child(tag_l)
		vb.add_child(tag_pill)

		vb.add_child(Pvz1UiStyle.make_ink_label(str(choice["title"]), 22, 22, Pvz1UiStyle.INK_DARK, true, true, HORIZONTAL_ALIGNMENT_CENTER))
		vb.add_child(Pvz1UiStyle.make_ink_label(str(choice["stat_label"]), 19, 19, Pvz1UiStyle.INK_MUTED, false, true, HORIZONTAL_ALIGNMENT_CENTER))
		btn.pressed.connect(on_picked.bind(choice, bd_c))
		container.add_child(btn)
