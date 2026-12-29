extends RefCounted
class_name ShopMobileLayoutHelper

## 整备商店移动端/宽屏自适应布局、构筑总览入口与高对比按钮样式助手（零 Autoload 静态引用）

const DESIGN_W: float = 1280.0
const DESIGN_H: float = 720.0
const MAX_STAGE_W: float = 1520.0
const MARGIN_X: float = 20.0
const GAP_X: float = 16.0
const SIDE_W: float = 316.0

const SERVICE_PAPER_BG := Color(0.96, 0.91, 0.79, 0.99)
const SERVICE_PAPER_HOVER := Color(1.0, 0.96, 0.86, 1.0)
const SERVICE_PAPER_PRESSED := Color(0.90, 0.83, 0.68, 0.99)
const SERVICE_PAPER_RIM := Color(0.76, 0.56, 0.24, 1.0)
const SERVICE_PAPER_INK := Color(0.16, 0.08, 0.03, 1.0)

const PURIFY_PAPER_BG := Color(0.94, 0.88, 0.98, 0.99)
const PURIFY_PAPER_HOVER := Color(0.97, 0.93, 1.0, 1.0)
const PURIFY_PAPER_PRESSED := Color(0.86, 0.78, 0.93, 0.99)
const PURIFY_PAPER_RIM := Color(0.54, 0.30, 0.74, 1.0)
const PURIFY_PAPER_INK := Color(0.22, 0.08, 0.34, 1.0)


static func compute_layout_metrics(vp: Viewport, vp_size_override: Vector2 = Vector2.ZERO) -> Dictionary:
	var vsz: Vector2 = vp_size_override if (vp_size_override.x > 1.0 and vp_size_override.y > 1.0) else (vp.get_visible_rect().size if vp != null else Vector2(DESIGN_W, DESIGN_H))
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: float = float(sm["left"])
	var st: float = float(sm["top"])
	var sr: float = float(sm["right"])
	var sb: float = float(sm["bottom"])
	var stage_w: float = DESIGN_W
	var ox: float = 0.0
	if vsz.x > DESIGN_W + 1.0:
		var usable_w: float = maxf(DESIGN_W, vsz.x - sl - sr)
		stage_w = minf(usable_w, MAX_STAGE_W)
		ox = clampf(sl + maxf(0.0, (usable_w - stage_w) * 0.5), 0.0, maxf(0.0, vsz.x - stage_w))
	var oy: float = 0.0
	if vsz.y > DESIGN_H + 1.0:
		var usable_h: float = maxf(DESIGN_H, vsz.y - st - sb)
		oy = clampf(st + maxf(0.0, (usable_h - DESIGN_H) * 0.5), 0.0, maxf(0.0, vsz.y - DESIGN_H))
	ox = roundf(ox)
	oy = roundf(oy)
	var extra_w: float = roundf(stage_w - DESIGN_W)
	var top_w: float = 1240.0 + extra_w
	var left_w: float = 908.0 + extra_w
	var side_x: float = ox + MARGIN_X + left_w + GAP_X
	return {
		"stage_w": stage_w,
		"ox": ox,
		"oy": oy,
		"extra_w": extra_w,
		"top_w": top_w,
		"left_w": left_w,
		"side_x": side_x,
	}


static func attach(shop_ui: ShopUI) -> void:
	if shop_ui == null or not is_instance_valid(shop_ui):
		return
	for nm: String in ["Background", "DimOverlay"]:
		var ctrl := shop_ui.get_node_or_null(nm) as Control
		if ctrl != null:
			ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
			ctrl.offset_left = 0.0
			ctrl.offset_top = 0.0
			ctrl.offset_right = 0.0
			ctrl.offset_bottom = 0.0
	MobileViewportHelper.attach_hud_resize(shop_ui)
	if not shop_ui.is_in_group("mvh_font_refresh"):
		shop_ui.add_to_group("mvh_font_refresh")
	apply_responsive_layout(shop_ui)


static func apply_responsive_layout(shop_ui: ShopUI) -> void:
	if shop_ui == null or not is_instance_valid(shop_ui):
		return
	var m: Dictionary = compute_layout_metrics(shop_ui.get_viewport())
	var stage_w: float = float(m["stage_w"])
	var ox: float = float(m["ox"])
	var oy: float = float(m["oy"])
	var extra_w: float = float(m["extra_w"])
	var top_w: float = float(m["top_w"])
	var left_w: float = float(m["left_w"])
	var side_x: float = float(m["side_x"])

	if shop_ui.top_bar != null:
		shop_ui.top_bar.position = Vector2(ox + MARGIN_X, oy + 10.0)
		shop_ui.top_bar.size = Vector2(top_w, 58.0)
		var gold_pill := shop_ui.top_bar.get_node_or_null("GoldPill") as Control
		if gold_pill != null:
			gold_pill.position.x = 422.0 + roundf(extra_w * 0.30)
		var brain_x: float = 606.0 + roundf(extra_w * 0.38)
		var brain_ico := shop_ui.top_bar.get_node_or_null("BrainIcon") as Control
		if brain_ico != null:
			brain_ico.position.x = brain_x
		if shop_ui.brain_label != null:
			shop_ui.brain_label.offset_left = brain_x + 40.0
			shop_ui.brain_label.offset_right = brain_x + 282.0
		if shop_ui._exp_bar != null:
			shop_ui._exp_bar.position.x = brain_x + 40.0
		if shop_ui.save_exit_button != null:
			shop_ui.save_exit_button.position = Vector2(top_w - 128.0, 9.0)
			shop_ui.save_exit_button.size = Vector2(114.0, 40.0)
		if shop_ui.next_wave_banner != null:
			shop_ui.next_wave_banner.offset_right = top_w - 136.0

	if shop_ui.shop_panel != null:
		shop_ui.shop_panel.position = Vector2(ox + MARGIN_X, oy + 76.0)
		shop_ui.shop_panel.size = Vector2(left_w, 358.0)
		var trunk := shop_ui.shop_panel.get_node_or_null("DaveTrunkBg") as Control
		if trunk != null:
			trunk.size = Vector2(left_w - 28.0, 300.0)
		if shop_ui.reroll_button != null:
			shop_ui.reroll_button.position = Vector2(left_w - 180.0, 7.0)
			shop_ui.reroll_button.size = Vector2(166.0, 42.0)
		if shop_ui.offers_container != null:
			shop_ui.offers_container.position = Vector2(16.0, 54.0)
			shop_ui.offers_container.size = Vector2(left_w - 32.0, 294.0)

	if shop_ui.deck_panel != null:
		shop_ui.deck_panel.position = Vector2(ox + MARGIN_X, oy + 446.0)
		shop_ui.deck_panel.size = Vector2(left_w, 254.0)
		if shop_ui.deck_container != null:
			shop_ui.deck_container.position = Vector2(18.0, 44.0)
			shop_ui.deck_container.size = Vector2(left_w - 36.0, 200.0)
		if shop_ui.synergy_label != null:
			shop_ui.synergy_label.offset_right = left_w - 18.0

	if shop_ui.stats_panel != null:
		shop_ui.stats_panel.position = Vector2(side_x, oy + 76.0)
		shop_ui.stats_panel.size = Vector2(SIDE_W, 526.0)
	if shop_ui.next_wave_button != null:
		shop_ui.next_wave_button.position = Vector2(side_x, oy + 616.0)
		shop_ui.next_wave_button.size = Vector2(SIDE_W, 84.0)
	if shop_ui.level_up_panel != null:
		shop_ui.level_up_panel.position = Vector2(roundf(ox + (stage_w - 1040.0) * 0.5), roundf(oy + 110.0))


static func sync_dynamic_layout(shop_ui: ShopUI, rd: Node) -> void:
	if shop_ui == null or not is_instance_valid(shop_ui):
		return
	if shop_ui.shop_panel != null:
		var sp_w: float = shop_ui.shop_panel.size.x
		var promo_pill := shop_ui.shop_panel.get_node_or_null("PromoBannerPill") as Control
		if promo_pill != null:
			var max_w: float = maxf(220.0, (sp_w - 190.0) - 276.0)
			var pw: float = minf(340.0, max_w)
			promo_pill.position = Vector2(276.0, 10.0)
			promo_pill.size = Vector2(pw, 34.0)
			for ch in promo_pill.get_children():
				if ch is Label:
					var lbl := ch as Label
					lbl.position = Vector2(8.0, 2.0)
					lbl.size = Vector2(pw - 16.0, 30.0)
		if shop_ui.shop_title != null:
			shop_ui.shop_title.offset_right = 270.0 if promo_pill != null else (sp_w - 190.0)

	if shop_ui.top_bar != null:
		var tb_w: float = shop_ui.top_bar.size.x
		var wf_btn := shop_ui.top_bar.get_node_or_null("WaterForecastBtn") as Control
		var bubble := shop_ui.top_bar.get_node_or_null("DaveBubbleIcon") as Control
		if wf_btn != null and wf_btn.visible:
			var wf_x: float = clampf(tb_w - 342.0, 898.0, tb_w - 252.0)
			wf_btn.position = Vector2(wf_x, 9.0)
			wf_btn.size = Vector2(112.0, 40.0)
			if shop_ui.next_wave_banner != null:
				shop_ui.next_wave_banner.offset_left = wf_x + 116.0
		elif shop_ui._exp_bar != null:
			if bubble != null:
				bubble.visible = false
			if shop_ui.next_wave_banner != null:
				shop_ui.next_wave_banner.offset_left = shop_ui._exp_bar.position.x + shop_ui._exp_bar.size.x + 12.0
		if shop_ui.next_wave_banner != null:
			shop_ui.next_wave_banner.offset_right = tb_w - 136.0

	if shop_ui.deck_panel != null and shop_ui.synergy_label != null:
		shop_ui.synergy_label.offset_right = shop_ui.deck_panel.size.x - 18.0

	sync_build_overview_footer(shop_ui, rd)


static func sync_build_overview_footer(shop_ui: ShopUI, rd: Node) -> void:
	if shop_ui == null or shop_ui.stats_panel == null or shop_ui._logistics_box == null:
		return
	var btn := shop_ui.stats_panel.get_node_or_null("ShopBuildOverviewBtn") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "ShopBuildOverviewBtn"
		btn.position = Vector2(16.0, 456.0)
		btn.size = Vector2(284.0, 54.0)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		style_utility_button(btn, FontStyles.sz(16, 18, 20))
		VisualAssets.apply_button_icon(btn, "res://assets/ui/moneybag.png", 24)
		btn.pressed.connect(func() -> void:
			Sfx.play("ui_click", 0.04)
			MapRunInspectorOverlay.open(shop_ui, "items")
		)
		shop_ui.stats_panel.add_child(btn)
	var item_cnt: int = 0
	if rd != null:
		var owned_v: Variant = rd.get("owned_items")
		var relics_v: Variant = rd.get("boss_relics")
		if owned_v is Array:
			item_cnt += (owned_v as Array).size()
		if relics_v is Array:
			item_cnt += (relics_v as Array).size()
	btn.text = "查看全部构筑 (%d)" % item_cnt
	btn.visible = shop_ui._logistics_box.get_child_count() <= 8


static func get_offer_card_width(container: Control, count: int) -> Dictionary:
	var cw: float = container.size.x if (container != null and container.size.x > 400.0) else 876.0
	var sep: int = 8 if count >= 6 else (12 if (count >= 5 and cw >= 1000.0) else (10 if count >= 5 else (16 if cw >= 1000.0 else 14)))
	var max_w: float = 256.0 if count <= 4 else 224.0
	var card_w: float = clampf(floorf((cw - float(maxi(0, count - 1)) * float(sep)) / float(maxi(1, count))), 136.0, max_w)
	return {"card_w": card_w, "sep": sep}


static func get_deck_slot_width(scroll_w: float) -> float:
	return clampf(floorf((maxf(872.0, scroll_w) - 50.0) / 6.0), 136.0, 168.0)


static func _make_service_box(bg: Color, rim: Color, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(9)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func style_camp_service_button(btn: Button, btn_h: float, fsz: int) -> void:
	if btn == null:
		return
	btn.modulate = Color.WHITE
	btn.custom_minimum_size = Vector2(134.0, btn_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.focus_mode = Control.FOCUS_NONE
	FontStyles.apply_title(btn)
	btn.add_theme_font_size_override("font_size", fsz)

	var is_purify: bool = (btn.name == "PurifyCurse")
	var pad_x: int = 10 if btn.icon != null else 8
	var n_sb := _make_service_box(PURIFY_PAPER_BG if is_purify else SERVICE_PAPER_BG, PURIFY_PAPER_RIM if is_purify else SERVICE_PAPER_RIM, pad_x, 4)
	var h_sb := _make_service_box(PURIFY_PAPER_HOVER if is_purify else SERVICE_PAPER_HOVER, (PURIFY_PAPER_RIM if is_purify else SERVICE_PAPER_RIM).lightened(0.18), pad_x, 4)
	var p_sb := _make_service_box(PURIFY_PAPER_PRESSED if is_purify else SERVICE_PAPER_PRESSED, PURIFY_PAPER_RIM if is_purify else SERVICE_PAPER_RIM, pad_x, 4)
	p_sb.border_width_bottom = 2
	var is_full_ok: bool = btn.disabled and (btn.name in ["RepairMowerBtn", "HealLifeBtn"])
	var d_sb := _make_service_box(Color(0.32, 0.23, 0.14, 0.96), Color(0.50, 0.72, 0.36, 0.92), pad_x, 4) if is_full_ok else VisualButtonStyles.make_disabled_stone_style(pad_x, 4)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)

	var ink: Color = PURIFY_PAPER_INK if is_purify else SERVICE_PAPER_INK
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_disabled_color", Color(0.90, 0.98, 0.86, 1.0) if is_full_ok else Color(0.92, 0.94, 0.97, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2 if btn.disabled else 0)
	if btn.icon != null:
		btn.add_theme_constant_override("icon_max_width", 24)


static func style_lock_button(btn: Button, is_locked: bool) -> void:
	if btn == null: return
	var bg := Color(0.99, 0.86, 0.36, 0.99) if is_locked else SERVICE_PAPER_BG
	var rim := Color(0.76, 0.46, 0.08, 1.0) if is_locked else SERVICE_PAPER_RIM
	btn.add_theme_stylebox_override("normal", _make_service_box(bg, rim, 5, 4))
	btn.add_theme_stylebox_override("hover", _make_service_box(bg.lightened(0.08), rim.lightened(0.14), 5, 4))
	btn.add_theme_stylebox_override("pressed", _make_service_box(bg.darkened(0.08), rim, 5, 4))
	btn.add_theme_stylebox_override("focus", _make_service_box(bg.lightened(0.08), rim.lightened(0.14), 5, 4))
	btn.add_theme_stylebox_override("disabled", VisualButtonStyles.make_disabled_stone_style(5, 4))


static func style_utility_button(btn: Button, fsz: int = -1) -> void:
	if btn == null: return
	VisualAssets.apply_stone_button_style(btn)
	UiLockIconHelper.tighten_button_margins(btn, 8, 4)
	btn.focus_mode = Control.FOCUS_NONE
	if fsz > 0: btn.add_theme_font_size_override("font_size", fsz)
