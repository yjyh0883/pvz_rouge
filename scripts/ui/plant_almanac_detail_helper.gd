extends RefCounted
class_name PlantAlmanacDetailHelper

## 植物图鉴右侧羊皮纸排版与双页签渲染（动态舞台 + 满宽标题 + 2×2 实图指标 + 属性下置 44px 双页签）

const CHIP_STYLES := {
	"pro": {"bg": Color(0.82, 0.93, 0.78), "bd": Color(0.32, 0.58, 0.24), "fg": Color(0.10, 0.34, 0.08)},
	"util": {"bg": Color(0.80, 0.90, 0.97), "bd": Color(0.28, 0.52, 0.76), "fg": Color(0.08, 0.28, 0.48)},
	"con": {"bg": Color(0.97, 0.85, 0.80), "bd": Color(0.76, 0.36, 0.24), "fg": Color(0.50, 0.14, 0.08)},
}


static func build_detail_panel(right_bg: Panel, on_stage_click: Callable, on_tab_select: Callable) -> Dictionary:
	var rw := right_bg.size.x
	var rh := right_bg.size.y
	var mob := PlatformProfile.is_mobile()

	var stage := PlantAlmanacStageHelper.create_stage(right_bg, Vector2(18.0, 12.0), Vector2(146.0, 112.0), on_stage_click)
	var text_x := 176.0
	var text_w := maxf(160.0, rw - text_x - 18.0)

	var name_lbl := AlmanacBookHelper.make_paper_lbl(right_bg, Vector2(text_x, 14.0), Vector2(text_w, 38.0), "", 26, AlmanacBookHelper.INK_PAPER, true)
	var tags_row := HFlowContainer.new()
	tags_row.name = "DetailTagsRow"
	tags_row.position = Vector2(text_x, 54.0)
	tags_row.size = Vector2(text_w, 32.0)
	tags_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags_row.add_theme_constant_override("h_separation", 5)
	tags_row.add_theme_constant_override("v_separation", 3)
	right_bg.add_child(tags_row)

	var stamp := AlmanacBookHelper.make_paper_lbl(right_bg, Vector2(text_x, 90.0), Vector2(text_w, 30.0), "", 16, Color(0.14, 0.44, 0.12), false)
	stamp.name = "CollectionStamp"

	var tab_y := 246.0
	var tab_h := 44.0 if mob else 40.0
	var tab_gap := 8.0
	var tab_w := floorf((rw - 36.0 - tab_gap) * 0.5)
	var tab_base := Button.new()
	tab_base.name = "DetailTabBase"
	tab_base.position = Vector2(18.0, tab_y)
	tab_base.size = Vector2(tab_w, tab_h)
	tab_base.text = "基础与生态"
	tab_base.focus_mode = Control.FOCUS_NONE
	tab_base.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 19))
	tab_base.pressed.connect(func() -> void: Sfx.play("paper_flip", 0.04); on_tab_select.call("base"))
	right_bg.add_child(tab_base)

	var tab_growth := Button.new()
	tab_growth.name = "DetailTabGrowth"
	tab_growth.position = Vector2(18.0 + tab_w + tab_gap, tab_y)
	tab_growth.size = Vector2(tab_w, tab_h)
	tab_growth.text = "升阶与构筑"
	tab_growth.focus_mode = Control.FOCUS_NONE
	tab_growth.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 19))
	tab_growth.pressed.connect(func() -> void: Sfx.play("paper_flip", 0.04); on_tab_select.call("growth"))
	right_bg.add_child(tab_growth)

	var body_y := tab_y + tab_h + 8.0
	var eco_row := HFlowContainer.new()
	eco_row.name = "EcoChipsRow"
	eco_row.position = Vector2(18.0, body_y)
	eco_row.size = Vector2(rw - 36.0, 32.0)
	eco_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eco_row.add_theme_constant_override("h_separation", 6)
	eco_row.add_theme_constant_override("v_separation", 4)
	right_bg.add_child(eco_row)

	var body_rtl := AlmanacBookHelper.make_paper_richtext(right_bg, Vector2(18.0, body_y), Vector2(rw - 36.0, maxf(140.0, rh - body_y - 12.0)), 16, 17)
	body_rtl.name = "DetailBodyRtl"

	return {
		"right_bg": right_bg,
		"stage": stage,
		"name_lbl": name_lbl,
		"tags_row": tags_row,
		"stamp": stamp,
		"tab_base": tab_base,
		"tab_growth": tab_growth,
		"eco_row": eco_row,
		"body_rtl": body_rtl,
		"body_y": body_y,
	}


static func render_detail(ui: Dictionary, pd: PlantData, detail_tab: String, tree: SceneTree) -> void:
	if ui.is_empty():
		return
	var right_bg := ui["right_bg"] as Panel
	var stage := ui["stage"] as Dictionary
	var name_lbl := ui["name_lbl"] as Label
	var tags_row := ui["tags_row"] as HFlowContainer
	var stamp := ui["stamp"] as Label
	var tab_base := ui["tab_base"] as Button
	var tab_growth := ui["tab_growth"] as Button
	var eco_row := ui["eco_row"] as HFlowContainer
	var body_rtl := ui["body_rtl"] as RichTextLabel
	var body_y := float(ui["body_y"])
	var rw := right_bg.size.x
	var rh := right_bg.size.y

	for ch: Node in tags_row.get_children():
		tags_row.remove_child(ch); ch.queue_free()
	for ch: Node in eco_row.get_children():
		eco_row.remove_child(ch); ch.queue_free()

	if pd == null:
		name_lbl.text = ""
		stamp.text = ""
		eco_row.visible = false
		body_rtl.text = ""
		return

	var st := UnlockService.get_entry_state("plant", pd.plant_id)
	var locked := (st == "locked")
	PlantAlmanacStageHelper.show_plant(stage, pd, locked)
	name_lbl.text = "???" if locked else pd.plant_name

	if not locked:
		var r_meta := StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
		var r_col := r_meta["color"] as Color
		tags_row.add_child(_make_chip(str(r_meta["label"]), r_col.lightened(0.60), r_col.darkened(0.18), r_col.darkened(0.50)))
		var role_txt := str(StatPipeline.TAG_NAMES.get(pd.tags[0], pd.tags[0])) if not pd.tags.is_empty() else "常规"
		tags_row.add_child(_make_chip(role_txt, Color(0.84, 0.92, 0.78), Color(0.36, 0.56, 0.26), Color(0.10, 0.34, 0.08)))
		tags_row.add_child(_make_chip(PlantFamilyService.get_family_name(PlantFamilyService.get_family_id(pd)), Color(0.95, 0.90, 0.76), Color(0.62, 0.46, 0.22), Color(0.32, 0.18, 0.04)))
	else:
		tags_row.add_child(_make_chip("暂未收录", Color(0.84, 0.84, 0.84), Color(0.52, 0.52, 0.52), Color(0.24, 0.24, 0.24)))

	if locked:
		var prog := UnlockService.get_rule_progress("plant", pd.plant_id)
		stamp.text = "进度 %d/%d" % [int(prog["cur"]), int(prog["target"])]
		stamp.add_theme_color_override("font_color", Color(0.56, 0.10, 0.06))
	elif st == "unlocked":
		stamp.text = "待收录 · 首次获取后记录"
		stamp.add_theme_color_override("font_color", Color(0.08, 0.38, 0.12))
	else:
		var cnt := UnlockService.get_pick_count("plant", pd.plant_id)
		stamp.text = ("✓ 已收录 · 累计获取 %d 次" % cnt) if cnt > 0 else "✓ 已收录"
		stamp.add_theme_color_override("font_color", Color(0.42, 0.20, 0.02))

	AlmanacBookHelper.make_metric_grid(right_bg, Vector2(18.0, 130.0), Vector2(rw - 36.0, 108.0), PlantAlmanacInfoHelper.build_metrics(pd, locked))

	var is_base := (detail_tab != "growth")
	AlmanacStyleHelper.apply_filter_btn_style(tab_base, is_base, locked)
	AlmanacStyleHelper.apply_filter_btn_style(tab_growth, (not is_base) and (not locked), locked)

	if is_base and not locked:
		var eco := PlantAlmanacInfoHelper.get_eco_profile(pd)
		for chip_d: Dictionary in (eco["chips"] as Array):
			var sty := CHIP_STYLES.get(str(chip_d.get("kind", "util")), CHIP_STYLES["util"]) as Dictionary
			eco_row.add_child(_make_chip(str(chip_d["text"]), sty["bg"] as Color, sty["bd"] as Color, sty["fg"] as Color))
		eco_row.visible = true
		body_rtl.position = Vector2(18.0, body_y + 32.0)
		body_rtl.size = Vector2(rw - 36.0, maxf(100.0, rh - body_y - 42.0))
		body_rtl.text = PlantAlmanacInfoHelper.build_base_tab_bbcode(pd, st)
	else:
		eco_row.visible = false
		body_rtl.position = Vector2(18.0, body_y)
		body_rtl.size = Vector2(rw - 36.0, maxf(120.0, rh - body_y - 12.0))
		body_rtl.text = PlantAlmanacInfoHelper.build_growth_tab_bbcode(pd, st, tree) if not locked else PlantAlmanacInfoHelper.build_base_tab_bbcode(pd, st)


static func _make_chip(txt: String, bg: Color, bd: Color, fg: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := AlmanacBookHelper.make_tile_style(bg, bd, 1, 6)
	sb.content_margin_left = 8; sb.content_margin_right = 8
	sb.content_margin_top = 2; sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	var l := PvzSeedPacketHelper.make_ink_lbl(txt, FontStyles.sz(13, 15, 16), fg, HORIZONTAL_ALIGNMENT_CENTER, false, false)
	pc.add_child(l)
	return pc
