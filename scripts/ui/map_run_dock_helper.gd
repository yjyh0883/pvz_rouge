extends RefCounted
class_name MapRunDockHelper

## 远征路线图底部状态栏：分队/大脑 | 饰品与首领圣物 | 已拥有植物与编成槽位

const GOLD_SEL: Color = Color(1.0, 0.86, 0.28, 1.0)
const DIV_COLOR: Color = Color(0.52, 0.39, 0.20, 0.55)
const MAX_VISIBLE_ICONS: int = 10
const MAX_PIP_SLOTS: int = 12


static func build_dock(host: Node, dock_panel: Panel, _opts: Dictionary = {}) -> void:
	if dock_panel == null:
		return
	for ch: Node in dock_panel.get_children():
		dock_panel.remove_child(ch)
		ch.queue_free()

	var sb: StyleBoxFlat = Pvz1UiStyle.make_wood_well(Color(0.24, 0.15, 0.08, 0.97), Color(0.70, 0.50, 0.22, 0.95), 8)
	dock_panel.add_theme_stylebox_override("panel", sb)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "DockRow"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4.0; row.offset_right = -4.0
	row.offset_top = 2.0; row.offset_bottom = -2.0
	row.add_theme_constant_override("separation", 0)
	dock_panel.add_child(row)

	row.add_child(_build_brain_slot(host))
	row.add_child(_make_divider(40.0))
	row.add_child(_build_relics_items_slot(host))
	row.add_child(_make_divider(40.0))
	row.add_child(_build_synergy_slot(host))
	row.add_child(_make_divider(40.0))
	row.add_child(_build_plants_slot(host))


static func _build_brain_slot(host: Node) -> Button:
	var bid: String = RunData.selected_brain_id
	var hid: String = RunData.selected_hero_id
	var t: Dictionary = BrainTraitCatalog.get_trait(bid)
	var accent: Color = t.get("accent", Color(0.84, 0.56, 0.88)) as Color
	var diff_id: String = RunData.difficulty_id
	var diff_name: String = DifficultyConfig.get_tier_name(diff_id)
	var asc: int = AscensionConfig.get_level(RunData)
	var diff_rim: Color = DifficultySelectHelper.get_tier_style(diff_id).get("rim", GOLD_SEL) as Color

	var btn: Button = _make_slot_button("BrainSquadSlot", Vector2(104.0, 56.0), host, "brain")
	btn.tooltip_text = ""

	var inner: HBoxContainer = _make_inner(btn, 6.0, 6.0, 8, BoxContainer.ALIGNMENT_CENTER)
	var brain_frame: Panel = MapRunInfoRenderer.make_icon_frame(Vector2(40.0, 40.0), Color(0.14, 0.11, 0.08, 0.96), accent, 6)
	brain_frame.name = "BrainIconFrame"
	brain_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER; brain_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ico: TextureRect = TextureRect.new()
	ico.position = Vector2(4.0, 4.0); ico.size = Vector2(32.0, 32.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = RunHistoryDetailHelper.get_brain_icon(bid, "main")
	brain_frame.add_child(ico); inner.add_child(brain_frame)

	var diff_frame: Panel = MapRunInfoRenderer.make_icon_frame(Vector2(38.0, 38.0), Color(0.14, 0.11, 0.08, 0.96), diff_rim, 6)
	diff_frame.name = "DifficultyIconFrame"
	diff_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER; diff_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m_path: String = BrainMedalHelper.get_medal_path(diff_id)
	var d_ico: TextureRect = TextureRect.new()
	d_ico.position = Vector2(4.0, 4.0); d_ico.size = Vector2(30.0, 30.0)
	d_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; d_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_ico.texture = VisualAssets.get_texture(m_path if m_path != "" else "res://assets/ui/medals/medal_normal.png")
	diff_frame.add_child(d_ico)
	if asc > 0:
		var asc_l: Label = MapRunInfoRenderer.lbl("A%d" % asc, FontStyles.sz(11, 13, 14), GOLD_SEL)
		asc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		asc_l.position = Vector2(6.0, 20.0); asc_l.size = Vector2(30.0, 16.0)
		asc_l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.98))
		asc_l.add_theme_constant_override("outline_size", 2)
		diff_frame.add_child(asc_l)
	inner.add_child(diff_frame)
	return btn


static func _build_relics_items_slot(host: Node) -> Button:
	var relics: Array = RunData.boss_relics
	var items: Array = RunData.owned_items
	var btn: Button = _make_slot_button("RelicsItemsSlot", Vector2(210.0, 56.0), host, "items")
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.tooltip_text = ""

	var inner: HBoxContainer = _make_inner(btn, 10.0, 8.0, 8, BoxContainer.ALIGNMENT_BEGIN)
	var metric: VBoxContainer = VBoxContainer.new()
	metric.custom_minimum_size = Vector2(56.0, 50.0); metric.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	metric.alignment = BoxContainer.ALIGNMENT_CENTER; metric.add_theme_constant_override("separation", -2)
	metric.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cnt_l: Label = MapRunInfoRenderer.lbl(str(relics.size() + items.size()), FontStyles.sz(18, 19, 21), GOLD_SEL)
	cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub_l: Label = MapRunInfoRenderer.lbl("饰品", FontStyles.sz(14, 18, 18), Color(0.98, 0.95, 0.86))
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	metric.add_child(cnt_l); metric.add_child(sub_l); inner.add_child(metric)

	var strip: HBoxContainer = HBoxContainer.new()
	strip.name = "RelicIconStrip"; strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER; strip.add_theme_constant_override("separation", 5)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE; inner.add_child(strip)

	var entries: Array[Dictionary] = MapRunInfoRenderer.collect_entries(relics, items)
	if entries.is_empty():
		var empty_l: Label = MapRunInfoRenderer.lbl("暂无饰品", FontStyles.sz(14, 18, 18), Color(0.94, 0.90, 0.80, 0.98))
		empty_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; strip.add_child(empty_l)
		return btn

	var shown: int = mini(MAX_VISIBLE_ICONS, entries.size())
	for i: int in range(shown):
		strip.add_child(_make_relic_tile(entries[i], host))
	if entries.size() > shown:
		var more: Panel = MapRunInfoRenderer.make_icon_frame(Vector2(38.0, 36.0), Color(0.18, 0.14, 0.09, 0.94), Color(0.62, 0.48, 0.24, 0.88), 5)
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ml: Label = MapRunInfoRenderer.lbl("+%d" % (entries.size() - shown), FontStyles.sz(13, 15, 16), GOLD_SEL)
		ml.set_anchors_preset(Control.PRESET_FULL_RECT)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		more.add_child(ml); strip.add_child(more)
	return btn


static func _build_synergy_slot(host: Node) -> Button:
	var syn_deck: Array[Dictionary] = RunData.get_battle_deck()
	if syn_deck.is_empty():
		syn_deck = RunData.deck
	var syn_labels: Array = StatPipeline.get_tag_synergy_bonuses(syn_deck, RunData.owned_items).get("labels", []) as Array
	var btn: Button = _make_slot_button("SynergySquadSlot", Vector2(188.0, 56.0), host, "plants")
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.tooltip_text = ""

	var inner: HBoxContainer = _make_inner(btn, 8.0, 8.0, 8, BoxContainer.ALIGNMENT_BEGIN)
	var metric: VBoxContainer = VBoxContainer.new()
	metric.custom_minimum_size = Vector2(52.0, 50.0); metric.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	metric.alignment = BoxContainer.ALIGNMENT_CENTER; metric.add_theme_constant_override("separation", -2)
	metric.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cnt_l: Label = MapRunInfoRenderer.lbl(str(syn_labels.size()), FontStyles.sz(18, 19, 21), Color(0.68, 1.0, 0.56) if not syn_labels.is_empty() else Color(0.86, 0.82, 0.72))
	cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub_l: Label = MapRunInfoRenderer.lbl("羁绊", FontStyles.sz(14, 18, 18), Color(0.98, 0.95, 0.86))
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	metric.add_child(cnt_l); metric.add_child(sub_l); inner.add_child(metric)

	var tags: Array[String] = []
	for lv: Variant in syn_labels:
		var s: String = str(lv)
		var sep_i: int = s.find("：")
		if sep_i < 0: sep_i = s.find(":")
		tags.append(s.substr(0, sep_i) if sep_i > 0 else s)
	var txt: String = " · ".join(tags) if not tags.is_empty() else "暂无羁绊"
	var summary_l: Label = MapRunInfoRenderer.lbl(txt, FontStyles.sz(14, 18, 18), Color(0.76, 1.0, 0.68) if not tags.is_empty() else Color(0.94, 0.90, 0.80, 0.92), true, false)
	summary_l.name = "SynergySummaryLabel"
	summary_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(summary_l)
	return btn


static func _build_plants_slot(host: Node) -> Button:
	var deck: Array[Dictionary] = RunData.deck
	var battle_cnt: int = RunData.get_battle_deck().size()
	var card_slots: int = RunData.card_slots
	var btn: Button = _make_slot_button("PlantsSquadSlot", Vector2(216.0, 56.0), host, "plants")
	btn.tooltip_text = ""

	var inner: HBoxContainer = _make_inner(btn, 8.0, 10.0, 8, BoxContainer.ALIGNMENT_CENTER)
	var left_vb: VBoxContainer = VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(64.0, 50.0); left_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	left_vb.add_theme_constant_override("separation", -2); left_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_cnt: Label = MapRunInfoRenderer.lbl(str(deck.size()), FontStyles.sz(18, 19, 21), Color.WHITE)
	p_cnt.name = "PlantCountLabel"
	p_cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p_sub: Label = MapRunInfoRenderer.lbl("植物", FontStyles.sz(14, 18, 18), Color(0.76, 1.0, 0.68))
	p_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(p_cnt); left_vb.add_child(p_sub)
	inner.add_child(left_vb)
	inner.add_child(_make_divider(34.0))

	var right_vb: VBoxContainer = VBoxContainer.new()
	right_vb.custom_minimum_size = Vector2(114.0, 50.0); right_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	right_vb.add_theme_constant_override("separation", 2); right_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_vb.add_child(MapRunInfoRenderer.lbl("编成 %d/%d" % [mini(battle_cnt, card_slots), card_slots], FontStyles.sz(14, 18, 18), Color(0.98, 0.95, 0.86)))

	var pips: GridContainer = GridContainer.new()
	pips.columns = 6; pips.add_theme_constant_override("h_separation", 4); pips.add_theme_constant_override("v_separation", 3)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i: int in range(MAX_PIP_SLOTS):
		var bg: Color = Color(0.14, 0.12, 0.09, 0.45); var rim: Color = Color(0.34, 0.28, 0.18, 0.35)
		if i < battle_cnt and i < card_slots:
			bg = Color(0.54, 0.96, 0.44, 0.95); rim = Color(0.95, 0.98, 0.65)
		elif i < card_slots:
			bg = Color(0.32, 0.27, 0.18, 0.72); rim = Color(0.72, 0.60, 0.34, 0.75)
		var pip: Panel = MapRunInfoRenderer.make_icon_frame(Vector2(14.0, 8.0), bg, rim, 2)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE; pips.add_child(pip)
	right_vb.add_child(pips); inner.add_child(right_vb)
	return btn


static func _make_relic_tile(entry: Dictionary, host: Node) -> Panel:
	var tile: Panel = MapRunInfoRenderer.make_icon_frame(Vector2(36.0, 36.0), Color(0.14, 0.11, 0.08, 0.95), entry["rim"] as Color, 5)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS; tile.tooltip_text = ""
	tile.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("ui_click", 0.04); MapRunInspectorOverlay.open(host, "items")
	)
	var ico: TextureRect = TextureRect.new()
	ico.position = Vector2(3.0, 3.0); ico.size = Vector2(30.0, 30.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_texture(str(entry["icon_path"]))
	tile.add_child(ico)
	var b_txt: String = str(entry["badge"])
	if b_txt != "":
		var bl: Label = MapRunInfoRenderer.lbl(b_txt, FontStyles.sz(11, 13, 14), GOLD_SEL if b_txt == "★" else Color.WHITE)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bl.position = Vector2(6.0, 18.0); bl.size = Vector2(28.0, 16.0)
		bl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.98))
		bl.add_theme_constant_override("outline_size", 2); tile.add_child(bl)
	return tile


static func _make_inner(btn: Button, pad_l: float, pad_r: float, sep: int, align: int) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = pad_l; h.offset_right = -pad_r
	h.add_theme_constant_override("separation", sep)
	h.alignment = align; h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(h); return h


static func _make_slot_button(btn_name: String, min_sz: Vector2, host: Node, tab_key: String) -> Button:
	var btn: Button = Button.new(); btn.name = btn_name; btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	var norm: StyleBoxFlat = StyleBoxFlat.new(); norm.bg_color = Color(0.0, 0.0, 0.0, 0.0); norm.set_corner_radius_all(4)
	var hov: StyleBoxFlat = StyleBoxFlat.new(); hov.bg_color = Color(0.95, 0.80, 0.42, 0.12); hov.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", norm); btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov); btn.add_theme_stylebox_override("focus", norm)
	btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); MapRunInspectorOverlay.open(host, tab_key))
	return btn


static func _make_divider(h: float) -> ColorRect:
	var d: ColorRect = ColorRect.new(); d.custom_minimum_size = Vector2(1.0, h)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; d.color = DIV_COLOR; d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d
