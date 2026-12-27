extends RefCounted
class_name MapRunInfoRenderer

## 路线图底部栏与详览弹层共用的饰品/圣物聚合与三页签渲染器

const GOLD_SEL: Color = Color(1.0, 0.86, 0.28, 1.0)
const STAT_META: Array = [
	["damage_pct", "伤害加成", true, Color(1.0, 0.62, 0.44)],
	["attack_speed_pct", "攻速加成", true, Color(0.46, 0.88, 1.0)],
	["crit_chance", "暴击几率", true, Color(1.0, 0.84, 0.34)],
	["plant_hp_pct", "生命加成", true, Color(0.56, 0.96, 0.54)],
	["sun_efficiency", "产阳效率", true, Color(1.0, 0.92, 0.42)],
	["harvesting", "脑币收益", false, Color(0.88, 0.68, 1.0)],
]


static func collect_entries(relics: Array, items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rv: Variant in relics:
		var rid: String = str(rv)
		var r: Dictionary = TowerActConfig.get_boss_relic(rid)
		if r.is_empty(): continue
		var nm: String = str(r.get("name", rid))
		var ds: String = str(r.get("desc", ""))
		out.append({
			"kind": "relic", "tag": "圣物", "title": nm, "desc": ds,
			"icon_path": str(r.get("icon_path", "")), "rim": r.get("accent", GOLD_SEL) as Color,
			"badge": "★", "tip": "【圣物】%s\n%s" % [nm, ds],
		})
	var counts: Dictionary = {}
	var order: Array[String] = []
	for iv: Variant in items:
		var iid: String = str(iv)
		if not counts.has(iid): order.append(iid)
		counts[iid] = int(counts.get(iid, 0)) + 1
	for iid: String in order:
		var it: ItemData = DataRegistry.get_item(iid)
		if it == null: continue
		var qty: int = int(counts[iid])
		var is_c: bool = PowerCurseItemEffects.is_curse_item(it)
		var is_e: bool = EndingRouteService.is_ending_item(it)
		var rim: Color = Color(0.78, 0.34, 0.96) if is_c else (GOLD_SEL if it.rarity == "legend" else (Color(0.95, 0.72, 0.25) if it.rarity == "epic" else (Color(0.45, 0.82, 1.0) if it.rarity == "rare" else Color(0.55, 0.90, 0.55))))
		var tag: String = "诅咒" if is_c else ("印记" if is_e else "饰品")
		var nm: String = it.item_name + (" ×%d" % qty if qty > 1 else "")
		out.append({
			"kind": "item", "tag": tag, "title": nm, "desc": it.description,
			"icon_path": it.icon_path if it.icon_path != "" else "res://assets/ui/icon_gift.png", "rim": rim,
			"badge": ("×%d" % qty) if qty > 1 else "", "tip": "【%s】%s\n%s" % [tag, nm, it.description],
		})
	return out


static func render_brain_tab(body: VBoxContainer) -> void:
	var bid: String = RunData.selected_brain_id
	var hid: String = RunData.selected_hero_id
	var t: Dictionary = BrainTraitCatalog.get_trait(bid)
	var accent: Color = t.get("accent", Color(0.84, 0.56, 0.88)) as Color
	var d_name: String = BrainTraitCatalog.resolve_display_name(bid, hid, DataRegistry)
	var diff_name: String = DifficultyConfig.get_tier_name(RunData.difficulty_id)
	var asc: int = AscensionConfig.get_level(RunData)

	var hdr: PanelContainer = make_box(Color(0.16, 0.12, 0.07, 0.96), accent)
	var row: HBoxContainer = HBoxContainer.new(); row.add_theme_constant_override("separation", 14); hdr.add_child(row)
	var ico: TextureRect = TextureRect.new(); ico.custom_minimum_size = Vector2(58.0, 58.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = RunHistoryDetailHelper.get_brain_icon(bid, "main"); row.add_child(ico)
	var info: VBoxContainer = VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.add_theme_constant_override("separation", 3)
	info.add_child(lbl("%s%s" % [d_name, (" · [%s]" % str(t.get("tag", ""))) if not t.is_empty() else ""], 19, accent.lightened(0.14)))
	info.add_child(lbl("难度：%s%s  ·  等级 Lv.%d" % [diff_name, (" · A%d" % asc) if asc > 0 else "", RunData.player_level], 13, Color(0.92, 0.88, 0.74)))
	row.add_child(info)
	if RunData.run_seed > 0:
		var seed_str: String = RunRngService.format_seed(RunData.run_seed)
		var cp: Button = Button.new(); cp.text = "复制种子 %s" % seed_str
		cp.custom_minimum_size = Vector2(180.0, 36.0); cp.focus_mode = Control.FOCUS_NONE
		VisualAssets.apply_stone_button_style(cp)
		cp.pressed.connect(func() -> void: DisplayServer.clipboard_set(seed_str); cp.text = "已复制 %s" % seed_str)
		row.add_child(cp)
	body.add_child(hdr)

	if not t.is_empty():
		var desc_box: PanelContainer = make_box(Color(0.13, 0.10, 0.06, 0.94), Color(0.48, 0.36, 0.18, 0.88))
		var dvb: VBoxContainer = VBoxContainer.new(); dvb.add_theme_constant_override("separation", 4)
		dvb.add_child(lbl("＋ 优势：%s" % str(t.get("pros", "")), 13, Color(0.58, 0.96, 0.56), false, true))
		dvb.add_child(lbl("－ 代价：%s" % str(t.get("cons", "")), 13, Color(1.0, 0.58, 0.48), false, true))
		var stacks: String = MapBrainBanner._format_persistent_stacks(bid, RunData.brain_state)
		if stacks != "": dvb.add_child(lbl("局内累积：%s" % stacks.strip_edges(), 13, GOLD_SEL))
		desc_box.add_child(dvb); body.add_child(desc_box)

	if not RunData.brain_traits.is_empty():
		body.add_child(lbl("已激活脑域特性 (%d)" % RunData.brain_traits.size(), 14, Color(0.88, 0.72, 1.0)))
		var tf: HFlowContainer = HFlowContainer.new()
		tf.add_theme_constant_override("h_separation", 8); tf.add_theme_constant_override("v_separation", 6)
		for tid: String in RunData.brain_traits:
			var chip: PanelContainer = make_box(Color(0.18, 0.13, 0.24, 0.94), Color(0.76, 0.56, 0.94))
			chip.add_child(lbl(tid, 12, Color(0.95, 0.88, 1.0))); tf.add_child(chip)
		body.add_child(tf)

	body.add_child(lbl("当前六维总属性", 14, GOLD_SEL))
	var totals: Dictionary = StatPipeline.get_total_stats()
	var sgrid: GridContainer = GridContainer.new(); sgrid.columns = 3
	sgrid.add_theme_constant_override("h_separation", 10); sgrid.add_theme_constant_override("v_separation", 8)
	for sm: Variant in STAT_META:
		var m: Array = sm as Array; var val: float = float(totals.get(str(m[0]), 0.0))
		var val_txt: String = ("%+.0f%%" % (val * 100.0)) if bool(m[2]) else ("%+.0f" % val)
		var cell: PanelContainer = make_box(Color(0.10, 0.08, 0.05, 0.94), Color(0.42, 0.32, 0.16, 0.85))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cvb: VBoxContainer = VBoxContainer.new(); cvb.add_theme_constant_override("separation", 2)
		cvb.add_child(lbl(str(m[1]), 11, Color(0.80, 0.76, 0.64))); cvb.add_child(lbl(val_txt, 17, m[3] as Color))
		cell.add_child(cvb); sgrid.add_child(cell)
	body.add_child(sgrid)

	var syn_labels: Array = StatPipeline.get_tag_synergy_bonuses(RunData.deck, RunData.owned_items).get("labels", []) as Array
	if not syn_labels.is_empty():
		body.add_child(lbl("已触发标签羁绊", 14, Color(0.56, 0.96, 0.62)))
		var sbox: PanelContainer = make_box(Color(0.10, 0.13, 0.08, 0.94), Color(0.42, 0.72, 0.38, 0.85))
		sbox.add_child(lbl("\n".join(PackedStringArray(syn_labels)), 12, Color(0.88, 0.98, 0.84), false, true)); body.add_child(sbox)


static func render_items_tab(body: VBoxContainer) -> void:
	var entries: Array[Dictionary] = collect_entries(RunData.boss_relics, RunData.owned_items)
	if entries.is_empty():
		var empty: Label = lbl("当前尚未获得首领圣物或饰品", 15, Color(0.76, 0.72, 0.62))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(960.0, 220.0); body.add_child(empty); return
	var relics_e: Array[Dictionary] = []
	var items_e: Array[Dictionary] = []
	for e: Dictionary in entries:
		if str(e["kind"]) == "relic": relics_e.append(e)
		else: items_e.append(e)
	if not relics_e.is_empty():
		_add_entry_grid(body, "首领圣物 (%d)" % relics_e.size(), GOLD_SEL, relics_e)
	if not items_e.is_empty():
		_add_entry_grid(body, "已拥有饰品 (%d)" % RunData.owned_items.size(), Color(0.56, 0.88, 1.0), items_e)


static func _add_entry_grid(body: VBoxContainer, heading: String, col: Color, list: Array[Dictionary]) -> void:
	body.add_child(lbl(heading, 15, col))
	var grid: GridContainer = GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8)
	for e: Dictionary in list:
		var rim: Color = e["rim"] as Color
		var pc: PanelContainer = make_box(Color(0.14, 0.11, 0.08, 0.95), rim)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.custom_minimum_size = Vector2(480.0, 74.0)
		var row: HBoxContainer = HBoxContainer.new(); row.add_theme_constant_override("separation", 10); pc.add_child(row)
		var ico: TextureRect = TextureRect.new(); ico.custom_minimum_size = Vector2(46.0, 46.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_texture(str(e["icon_path"])); row.add_child(ico)
		var vb: VBoxContainer = VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_theme_constant_override("separation", 2)
		vb.add_child(lbl("%s  [%s]" % [str(e["title"]), str(e["tag"])], 13, rim.lightened(0.2)))
		vb.add_child(lbl(str(e["desc"]), 11, Color(0.90, 0.88, 0.80), false, true))
		row.add_child(vb); grid.add_child(pc)
	body.add_child(grid)


static func render_plants_tab(body: VBoxContainer) -> void:
	var battle_deck: Array[Dictionary] = RunData.get_battle_deck()
	var battle_ids: Dictionary = {}
	for bs: Dictionary in battle_deck: battle_ids[str(bs.get("plant_id", ""))] = true
	body.add_child(lbl("植物库 %d 株  ·  当前出战 %d / %d 槽（上限 %d）" % [RunData.deck.size(), battle_deck.size(), RunData.card_slots, RunMetaHelper.get_card_slot_cap(RunData)], 14, Color(0.62, 0.96, 0.58)))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8); flow.add_theme_constant_override("v_separation", 8)
	for slot_v: Variant in RunData.deck:
		if not (slot_v is Dictionary): continue
		var slot: Dictionary = slot_v as Dictionary; var pid: String = str(slot.get("plant_id", ""))
		var star: int = int(slot.get("star", 1)); var pd: PlantData = DataRegistry.get_plant(pid)
		if pd == null: continue
		var pname: String = ("仿·" if bool(slot.get("is_imitater", false)) or str(slot.get("mimic_id", "")) != "" else "") + pd.plant_name
		var rim: Color = StatPipeline.get_star_color(star)
		var cost: int = int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star)))
		var card: Panel = Panel.new(); card.custom_minimum_size = Vector2(132.0, 118.0); card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.tooltip_text = ""
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.13, 0.14, 0.09, 0.96), rim))
		var ico: TextureRect = TextureRect.new(); ico.position = Vector2(36.0, 8.0); ico.size = Vector2(60.0, 56.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid); card.add_child(ico)
		if battle_ids.has(pid):
			var b_lbl: Label = lbl("出战", 10, Color(0.56, 1.0, 0.56))
			b_lbl.position = Vector2(6.0, 4.0); b_lbl.size = Vector2(36.0, 16.0); card.add_child(b_lbl)
		var c_lbl: Label = lbl("%d☀" % cost, 10, GOLD_SEL); c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c_lbl.position = Vector2(82.0, 4.0); c_lbl.size = Vector2(44.0, 16.0); card.add_child(c_lbl)
		var n_lbl: Label = lbl(pname, 12, Color(0.96, 0.96, 0.90), true); n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.position = Vector2(6.0, 68.0); n_lbl.size = Vector2(120.0, 20.0); card.add_child(n_lbl)
		var st_lbl: Label = lbl(StatPipeline.get_star_text(star), 11, rim); st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.position = Vector2(6.0, 90.0); st_lbl.size = Vector2(120.0, 18.0); card.add_child(st_lbl)
		flow.add_child(card)
	body.add_child(flow)


static func make_box(bg: Color, rim: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = VisualAssets.make_wood_panel_style(bg, rim)
	sb.content_margin_left = 10.0; sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0; sb.content_margin_bottom = 8.0
	pc.add_theme_stylebox_override("panel", sb)
	return pc


static func make_icon_frame(sz: Vector2, bg: Color, rim: Color, rad: int) -> Panel:
	var p: Panel = Panel.new(); p.custom_minimum_size = sz
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = rim
	sb.set_border_width_all(1); sb.set_corner_radius_all(rad)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func lbl(txt: String, fsz: int, col: Color, clip: bool = false, wrap: bool = false) -> Label:
	var l: Label = Label.new(); l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz); l.add_theme_color_override("font_color", col)
	if clip: l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
