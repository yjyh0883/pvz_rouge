extends RefCounted
class_name MapRunInfoRenderer

## 路线图底部栏与详览弹层共用的饰品/圣物聚合与三页签 PvZ1 羊皮纸渲染器

const GOLD_SEL: Color = Color(1.0, 0.86, 0.28, 1.0)
const STAT_META: Array = [
	["damage_pct", "伤害加成", true, Pvz1UiStyle.INK_RED],
	["attack_speed_pct", "攻速加成", true, Pvz1UiStyle.INK_BLUE],
	["crit_chance", "暴击几率", true, Color(0.58, 0.34, 0.02)],
	["plant_hp_pct", "生命加成", true, Pvz1UiStyle.INK_GREEN],
	["sun_efficiency", "产阳效率", true, Color(0.54, 0.32, 0.02)],
	["harvesting", "脑币收益", false, Color(0.38, 0.16, 0.50)],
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
		var rim: Color = Color(0.58, 0.20, 0.72) if is_c else (Color(0.76, 0.50, 0.08) if it.rarity == "legend" else (Color(0.68, 0.42, 0.10) if it.rarity == "epic" else (Color(0.20, 0.50, 0.72) if it.rarity == "rare" else Color(0.24, 0.56, 0.26))))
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
	var d_name: String = BrainTraitCatalog.resolve_display_name(bid, hid, DataRegistry)
	var diff_name: String = DifficultyConfig.get_tier_name(RunData.difficulty_id)
	var asc: int = AscensionConfig.get_level(RunData)

	var hdr := _make_paper_box(Color(0.68, 0.52, 0.30), 14, 12, Color(0.99, 0.96, 0.89, 0.98))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); hdr.add_child(row)
	var ico := TextureRect.new(); ico.custom_minimum_size = Vector2(64.0, 64.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = RunHistoryDetailHelper.get_brain_icon(bid, "main"); row.add_child(ico)
	var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	info.add_child(Pvz1UiStyle.make_ink_label(d_name, 22, 24, Pvz1UiStyle.INK_DARK, true))
	var sub_txt := "%s%s · Lv.%d" % [diff_name, (" A%d" % asc) if asc > 0 else "", RunData.player_level]
	info.add_child(Pvz1UiStyle.make_ink_label(sub_txt, 16, 18, Pvz1UiStyle.INK_MUTED))
	row.add_child(info)
	if RunData.run_seed > 0:
		var seed_str: String = RunRngService.format_seed(RunData.run_seed)
		var cp := Button.new(); cp.text = "种子 %s" % seed_str
		cp.custom_minimum_size = Vector2(184.0, 44.0); cp.focus_mode = Control.FOCUS_NONE
		cp.add_theme_font_size_override("font_size", FontStyles.sz(15, 17, 19))
		VisualAssets.apply_stone_button_style(cp)
		cp.pressed.connect(func() -> void: DisplayServer.clipboard_set(seed_str); cp.text = "已复制")
		row.add_child(cp)
	body.add_child(hdr)

	var mech_list: Array = BrainTraitUiCatalog.get_ui_meta(bid).get("mechanics", []) as Array
	var stacks: String = MapBrainBanner._format_persistent_stacks(bid, RunData.brain_state).strip_edges()
	if not mech_list.is_empty() or stacks != "":
		var m_box := _make_paper_box(Pvz1UiStyle.CARD_RIM, 14, 10)
		var dvb := VBoxContainer.new(); dvb.add_theme_constant_override("separation", 6)
		for mv: Variant in mech_list:
			var md := mv as Dictionary
			var body_clean := str(md.get("body", "")).replace("[b]", "").replace("[/b]", "")
			dvb.add_child(Pvz1UiStyle.make_ink_label("● %s：%s" % [str(md.get("lead", "")), body_clean], 16, 19, Pvz1UiStyle.INK_DARK, false, true))
		if stacks != "":
			dvb.add_child(Pvz1UiStyle.make_ink_label("当前累积：%s" % stacks, 16, 19, Color(0.56, 0.30, 0.02), true, true))
		m_box.add_child(dvb); body.add_child(m_box)
	elif not t.is_empty():
		var fb_box := _make_paper_box(Pvz1UiStyle.CARD_RIM, 14, 10)
		var fvb := VBoxContainer.new(); fvb.add_theme_constant_override("separation", 6)
		fvb.add_child(Pvz1UiStyle.make_ink_label("＋ %s" % str(t.get("pros", "")), 16, 19, Pvz1UiStyle.INK_GREEN, false, true))
		fvb.add_child(Pvz1UiStyle.make_ink_label("－ %s" % str(t.get("cons", "")), 16, 19, Pvz1UiStyle.INK_RED, false, true))
		fb_box.add_child(fvb); body.add_child(fb_box)

	body.add_child(Pvz1UiStyle.make_ink_label("属性加成", 17, 20, Pvz1UiStyle.INK_DARK, true))
	var totals: Dictionary = StatPipeline.get_total_stats()
	var sgrid := GridContainer.new(); sgrid.columns = 3
	sgrid.add_theme_constant_override("h_separation", 10); sgrid.add_theme_constant_override("v_separation", 10)
	for sm: Variant in STAT_META:
		var m: Array = sm as Array
		var val: float = float(totals.get(str(m[0]), 0.0))
		var val_txt: String = ("%+.0f%%" % (val * 100.0)) if bool(m[2]) else ("%+.0f" % val)
		var cell := _make_paper_box(Pvz1UiStyle.CARD_RIM, 14, 10, Color(0.99, 0.96, 0.89, 0.98))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hrow := HBoxContainer.new()
		var k_lbl := Pvz1UiStyle.make_ink_label(str(m[1]), 16, 18, Pvz1UiStyle.INK_MUTED)
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v_lbl := Pvz1UiStyle.make_ink_label(val_txt, 20, 22, m[3] as Color, true, false, HORIZONTAL_ALIGNMENT_RIGHT)
		hrow.add_child(k_lbl); hrow.add_child(v_lbl); cell.add_child(hrow); sgrid.add_child(cell)
	body.add_child(sgrid)

	var syn_deck: Array[Dictionary] = RunData.get_battle_deck()
	if syn_deck.is_empty(): syn_deck = RunData.deck
	var syn_labels: Array = StatPipeline.get_tag_synergy_bonuses(syn_deck, RunData.owned_items).get("labels", []) as Array
	if not syn_labels.is_empty():
		body.add_child(Pvz1UiStyle.make_ink_label("激活羁绊", 17, 20, Pvz1UiStyle.INK_GREEN, true))
		var sbox := _make_paper_box(Color(0.32, 0.58, 0.24), 14, 10, Color(0.86, 0.94, 0.80, 0.98))
		sbox.add_child(Pvz1UiStyle.make_ink_label("\n".join(PackedStringArray(syn_labels)), 16, 19, Pvz1UiStyle.INK_GREEN, false, true))
		body.add_child(sbox)


static func render_items_tab(body: VBoxContainer) -> void:
	var entries: Array[Dictionary] = collect_entries(RunData.boss_relics, RunData.owned_items)
	if entries.is_empty():
		var empty := Pvz1UiStyle.make_ink_label("暂无圣物或饰品", 18, 21, Pvz1UiStyle.INK_MUTED, false, false, HORIZONTAL_ALIGNMENT_CENTER)
		empty.custom_minimum_size = Vector2(980.0, 220.0); body.add_child(empty); return
	var relics_e: Array[Dictionary] = []
	var items_e: Array[Dictionary] = []
	for e: Dictionary in entries:
		if str(e["kind"]) == "relic": relics_e.append(e)
		else: items_e.append(e)
	if not relics_e.is_empty():
		_add_entry_grid(body, "首领圣物 (%d)" % relics_e.size(), Color(0.58, 0.34, 0.02), relics_e)
	if not items_e.is_empty():
		_add_entry_grid(body, "饰品 (%d)" % RunData.owned_items.size(), Pvz1UiStyle.INK_BLUE, items_e)


static func _add_entry_grid(body: VBoxContainer, heading: String, col: Color, list: Array[Dictionary]) -> void:
	body.add_child(Pvz1UiStyle.make_ink_label(heading, 17, 20, col, true))
	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 10)
	for e: Dictionary in list:
		var rim: Color = e["rim"] as Color
		var pc := _make_paper_box(rim, 12, 10, Color(0.99, 0.96, 0.89, 0.98))
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.custom_minimum_size = Vector2(490.0, 82.0)
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); pc.add_child(row)
		var ico := TextureRect.new(); ico.custom_minimum_size = Vector2(52.0, 52.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.texture = VisualAssets.get_texture(str(e["icon_path"])); row.add_child(ico)
		var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_theme_constant_override("separation", 3)
		vb.add_child(Pvz1UiStyle.make_ink_label("%s  [%s]" % [str(e["title"]), str(e["tag"])], 17, 20, Pvz1UiStyle.INK_DARK, true))
		vb.add_child(Pvz1UiStyle.make_ink_label(str(e["desc"]), 15, 18, Pvz1UiStyle.INK_MUTED, false, true))
		row.add_child(vb); grid.add_child(pc)
	body.add_child(grid)


static func render_plants_tab(body: VBoxContainer) -> void:
	var battle_deck: Array[Dictionary] = RunData.get_battle_deck()
	var battle_ids: Dictionary = {}
	for bs: Dictionary in battle_deck: battle_ids[str(bs.get("plant_id", ""))] = true
	body.add_child(Pvz1UiStyle.make_ink_label("植物库 %d 株 · 出战 %d/%d" % [RunData.deck.size(), battle_deck.size(), RunData.card_slots], 17, 20, Pvz1UiStyle.INK_GREEN, true))
	var syn_labels: Array = StatPipeline.get_tag_synergy_bonuses(battle_deck if not battle_deck.is_empty() else RunData.deck, RunData.owned_items).get("labels", []) as Array
	if not syn_labels.is_empty():
		var sbox := _make_paper_box(Color(0.32, 0.58, 0.24), 14, 10, Color(0.86, 0.94, 0.80, 0.98))
		sbox.add_child(Pvz1UiStyle.make_ink_label("激活羁绊：\n" + "\n".join(PackedStringArray(syn_labels)), 16, 19, Pvz1UiStyle.INK_GREEN, false, true))
		body.add_child(sbox)
	else:
		body.add_child(Pvz1UiStyle.make_ink_label("当前未激活羁绊", 16, 18, Pvz1UiStyle.INK_MUTED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10); flow.add_theme_constant_override("v_separation", 10)
	for slot_v: Variant in RunData.deck:
		if not (slot_v is Dictionary): continue
		var slot: Dictionary = slot_v as Dictionary; var pid: String = str(slot.get("plant_id", ""))
		var star: int = clampi(int(slot.get("star", 1)), 1, PlantGrowthService.MAX_TIER)
		var exp: int = maxi(0, int(slot.get("exp", 0)))
		var is_im: bool = (pid == "imitater") or bool(slot.get("is_imitater", false))
		var pd: PlantData = DataRegistry.get_plant(pid)
		if pd == null: continue
		var pname: String = ("仿·" if bool(slot.get("is_imitater", false)) or str(slot.get("mimic_id", "")) != "" else "") + pd.plant_name
		var in_b := battle_ids.has(pid)
		var rim: Color = Color(0.24, 0.62, 0.20) if in_b else (StatPipeline.get_star_color(star).darkened(0.18) if star >= 2 else Pvz1UiStyle.CARD_RIM)
		var card := Panel.new(); card.custom_minimum_size = Vector2(136.0, 156.0); card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(rim, 0, 0, Color(0.99, 0.96, 0.89, 0.99)))
		card.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(8.0, 8.0), Vector2(120.0, 90.0)))
		var ico := TextureRect.new(); ico.position = Vector2(24.0, 12.0); ico.size = Vector2(88.0, 82.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid); card.add_child(ico)
		if in_b:
			var bp := Panel.new(); bp.position = Vector2(6.0, 6.0); bp.size = Vector2(56.0, 26.0) if PlatformProfile.is_mobile() else Vector2(44.0, 20.0); bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bp.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.16, 0.56, 0.18, 0.96), Color(0.68, 1.0, 0.58), 5, 0, 0))
			var bl := Pvz1UiStyle.make_wood_label("出战", 12, 18, Color.WHITE, true, false, HORIZONTAL_ALIGNMENT_CENTER)
			bl.set_anchors_preset(Control.PRESET_FULL_RECT); bp.add_child(bl); card.add_child(bp)
		PlantTierInfoHelper.ensure_tier_crest(card, Vector2(104.0, 6.0), Vector2(26.0, 27.0), star, is_im, star)
		var nl := Pvz1UiStyle.make_ink_label(pname, 15, 17, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		nl.position = Vector2(4.0, 102.0); nl.size = Vector2(128.0, 26.0); nl.clip_text = true; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(nl)
		var exp_lbl := Pvz1UiStyle.make_ink_label(PlantGrowthService.format_exp_text(star, exp, pid), 12, 18, Pvz1UiStyle.INK_MUTED, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		exp_lbl.position = Vector2(4.0, 128.0); exp_lbl.size = Vector2(128.0, 22.0)
		card.add_child(exp_lbl); flow.add_child(card)
	body.add_child(flow)


static func _make_paper_box(rim: Color, pad_x: int = 12, pad_y: int = 10, bg: Color = Pvz1UiStyle.CARD_BG) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(rim, pad_x, pad_y, bg))
	return pc


static func make_icon_frame(sz: Vector2, bg: Color, rim: Color, rad: int) -> Panel:
	var p := Panel.new(); p.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = rim
	sb.set_border_width_all(1); sb.set_corner_radius_all(rad)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func lbl(txt: String, fsz: int, col: Color, clip: bool = false, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz); l.add_theme_color_override("font_color", col)
	if clip: l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
