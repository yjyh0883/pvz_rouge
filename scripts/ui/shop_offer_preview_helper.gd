extends RefCounted
class_name ShopOfferPreviewHelper

## 商店商品分层说明与羁绊净收益预览助手（零 Autoload 静态引用）


static func format_layered_item_desc(it: ItemData) -> Dictionary:
	if it == null:
		return {"unique_tag": "", "summary": "", "detail": "", "tradeoff": ""}
	var u_tag: String = "结局印记" if EndingRouteService.is_ending_item(it) else ("唯一机制" if PostBattleLootHelper.is_unique_item(it.item_id) else "可叠2件")
	var raw_desc: String = it.description.strip_edges()
	var summary: String = raw_desc
	for sep: String in ["\n", "；", "。"]:
		var idx: int = summary.find(sep)
		if idx > 0:
			summary = summary.substr(0, idx)
	if summary.length() > 26:
		summary = summary.substr(0, 25) + "…"
	var neg_parts: Array[String] = []
	var pos_parts: Array[String] = []
	for k_v in it.stat_mods:
		var k: String = str(k_v)
		var v: float = float(it.stat_mods[k])
		if absf(v) <= 0.0001:
			continue
		var label: String = str(StatPipeline.STAT_NAMES.get(k, k))
		var fmt: String = StatPipeline.format_stat_value(k, v)
		if v < 0.0:
			neg_parts.append("%s %s" % [label, fmt])
		else:
			pos_parts.append("%s %s" % [label, fmt])
	var tradeoff: String = ("代价: " + " · ".join(neg_parts)) if not neg_parts.is_empty() else ""
	var detail: String = raw_desc
	if not pos_parts.is_empty():
		detail += "\n属性: " + " · ".join(pos_parts)
	if tradeoff != "":
		detail += "\n" + tradeoff
	return {"unique_tag": u_tag, "summary": summary, "detail": detail, "tradeoff": tradeoff}


static func compute_offer_synergy_preview(offer: Dictionary, rd: Node) -> Dictionary:
	var out: Dictionary = {"activated": [] as Array[String], "progress": [] as Array[String], "net_deltas": {}, "card_badge": "", "preview_text": "", "unique_tag": "", "is_dup_owned": false}
	if rd == null or offer.is_empty():
		return out
	var deck_v: Variant = rd.call("get_battle_deck") if rd.has_method("get_battle_deck") else rd.get("deck")
	var deck: Array = (deck_v as Array).duplicate(true) if deck_v is Array else []
	var owned_v: Variant = rd.get("owned_items")
	var owned: Array = (owned_v as Array).duplicate() if owned_v is Array else []
	var before_cnt: Dictionary = StatPipeline.get_tag_counts(deck, owned)
	var before_syn: Dictionary = StatPipeline.get_tag_synergy_bonuses(deck, owned).get("bonuses", {}) as Dictionary

	var kind: String = str(offer.get("kind", ""))
	var item_mods: Dictionary = {}
	var relevant_tags: Array[String] = []
	var dr_ml := Engine.get_main_loop() as SceneTree
	var dr: Node = dr_ml.root.get_node_or_null("DataRegistry") if dr_ml else null
	if kind == "plant":
		var pid: String = str(offer.get("plant_id", ""))
		var star: int = int(offer.get("star", 1))
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
		if pd != null:
			for tg in pd.tags:
				relevant_tags.append(str(tg))
		var found := false
		for sv in deck:
			if sv is Dictionary and str((sv as Dictionary).get("plant_id", "")) == pid:
				(sv as Dictionary)["star"] = maxi(int((sv as Dictionary).get("star", 1)), star)
				found = true
				break
		if not found and pid != "":
			deck.append({"plant_id": pid, "star": star})
	elif kind == "item":
		var iid: String = str(offer.get("item_id", ""))
		var it: ItemData = dr.call("get_item", iid) as ItemData if dr else null
		if it != null:
			var layer := format_layered_item_desc(it)
			out["unique_tag"] = str(layer["unique_tag"])
			out["is_dup_owned"] = iid in owned
			for tg in it.synergy_tags:
				relevant_tags.append(str(tg))
			item_mods = it.stat_mods
		if iid != "":
			owned.append(iid)

	var after_cnt: Dictionary = StatPipeline.get_tag_counts(deck, owned)
	var after_syn: Dictionary = StatPipeline.get_tag_synergy_bonuses(deck, owned).get("bonuses", {}) as Dictionary
	var activated: Array[String] = []
	var progress: Array[String] = []
	for tg in relevant_tags:
		var bc: int = int(before_cnt.get(tg, 0))
		var ac: int = int(after_cnt.get(tg, 0))
		if ac <= bc:
			continue
		var tname: String = str(StatPipeline.TAG_NAMES.get(tg, tg))
		var steps: Array = ShopWeightHelper.SYNERGY_THRESHOLDS.get(tg, []) as Array
		var hit_step: bool = false
		for st_v in steps:
			var st: int = int(st_v)
			if bc < st and ac >= st:
				activated.append("%s(%d)" % [tname, st])
				hit_step = true
		if not hit_step:
			for st_v in steps:
				var st: int = int(st_v)
				if ac < st:
					progress.append("%s %d/%d" % [tname, ac, st])
					break

	var net_deltas: Dictionary = {}
	var all_keys := {}
	for k in before_syn: all_keys[k] = true
	for k in after_syn: all_keys[k] = true
	for k in item_mods: all_keys[k] = true
	for k in all_keys:
		var diff: float = (float(after_syn.get(k, 0.0)) - float(before_syn.get(k, 0.0))) + float(item_mods.get(k, 0.0))
		if absf(diff) > 0.0001:
			net_deltas[k] = diff

	out["activated"] = activated
	out["progress"] = progress
	out["net_deltas"] = net_deltas
	var badge: String = ""
	if not activated.is_empty():
		badge = "★ 激活 %s" % activated[0]
	elif bool(out["is_dup_owned"]):
		badge = "已持有 · 仅叠属性"
	elif not progress.is_empty():
		badge = progress[0]
	elif str(out["unique_tag"]) != "":
		badge = str(out["unique_tag"])
	out["card_badge"] = badge

	var lines: Array[String] = []
	if not activated.is_empty():
		lines.append("购买后激活羁绊: " + " / ".join(activated))
	elif not progress.is_empty():
		lines.append("羁绊进度: " + " / ".join(progress))
	if not net_deltas.is_empty():
		var parts: Array[String] = []
		for k in net_deltas:
			parts.append("%s %s" % [str(StatPipeline.STAT_NAMES.get(k, k)), StatPipeline.format_stat_value(str(k), float(net_deltas[k]))])
		lines.append("净变化: " + " · ".join(parts))
	out["preview_text"] = "\n".join(lines)
	return out


static func attach_card_preview(card: Panel, offer: Dictionary, card_w: float) -> void:
	if card == null or offer.is_empty():
		return
	var ml := Engine.get_main_loop() as SceneTree
	var rd: Node = ml.root.get_node_or_null("RunData") if ml else null
	var prev: Dictionary = compute_offer_synergy_preview(offer, rd)
	var is_plant: bool = str(offer.get("kind", "")) == "plant"
	card.tooltip_text = ""

	var badge_txt: String = str(prev["card_badge"])
	if badge_txt == "":
		if is_plant and rd != null:
			var pid_b: String = str(offer.get("plant_id", ""))
			var si: int = int(rd.call("find_plant_slot", pid_b)) if rd.has_method("find_plant_slot") else -1
			if si >= 0:
				var sl: Dictionary = (rd.get("deck") as Array)[si] as Dictionary
				var st_i: int = int(sl.get("star", 1))
				badge_txt = "已满阶" if st_i >= PlantGrowthService.MAX_TIER else ("%d阶 %d/%d" % [st_i, int(sl.get("exp", 0)), maxi(1, PlantGrowthService.get_exp_to_next(st_i, pid_b))])
			else: badge_txt = "新植物"
		else: badge_txt = "饰品"
	var b_col: Color = Color(1.0, 0.90, 0.30) if badge_txt.begins_with("★") else (Color(0.98, 0.78, 0.44) if bool(prev["is_dup_owned"]) else Color(0.76, 0.95, 1.0))
	var b_lbl := Label.new()
	b_lbl.name = "SynergyPreviewBadge"; b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b_lbl.clip_text = true; b_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b_lbl.add_theme_stylebox_override("normal", Pvz1UiStyle.make_wood_pill(Color(0.24, 0.15, 0.08, 0.94), Pvz1UiStyle.WELL_RIM, 6, 4, 0))
	b_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 18))
	b_lbl.add_theme_color_override("font_color", b_col); b_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	b_lbl.add_theme_constant_override("outline_size", 2)
	b_lbl.position = Vector2(8.0, 116.0); b_lbl.size = Vector2(card_w - 16.0, 28.0); b_lbl.text = badge_txt
	card.add_child(b_lbl)


static func build_item_preview_box(it: ItemData, offer: Dictionary) -> Panel:
	var box := Panel.new()
	box.name = "ItemPreviewBox"
	box.clip_contents = true
	box.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.95, 0.92, 0.80, 0.98), Color(0.68, 0.52, 0.24, 0.92), 2, 8))
	var layer := format_layered_item_desc(it)
	var ml := Engine.get_main_loop() as SceneTree
	var rd: Node = ml.root.get_node_or_null("RunData") if ml else null
	var prev := compute_offer_synergy_preview(offer, rd)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT); margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12); margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 6); margin.add_theme_constant_override("margin_bottom", 6)
	box.add_child(margin)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_theme_constant_override("separation", 3)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER; margin.add_child(vb)

	var rows: Array[Dictionary] = []
	var act: Array = prev["activated"] as Array; var prog: Array = prev["progress"] as Array
	if not act.is_empty():
		rows.append({"text": "★ 购买后激活羁绊：" + " / ".join(act), "col": Pvz1UiStyle.INK_GREEN, "bold": true})
	elif bool(prev["is_dup_owned"]):
		rows.append({"text": "已持有同名饰品 · 仅叠加基础属性", "col": Color(0.54, 0.28, 0.04), "bold": true})
	elif not prog.is_empty():
		rows.append({"text": "羁绊进度：" + " / ".join(prog), "col": Pvz1UiStyle.INK_BLUE, "bold": false})

	var net_d: Dictionary = prev["net_deltas"] as Dictionary
	if not net_d.is_empty():
		var parts: Array[String] = []
		for k in net_d:
			var sn: String = str(StatPipeline.STAT_NAMES.get(k, k)).replace("脑细胞收益", "脑收益").replace("攻速加成", "攻速").replace("伤害加成", "伤害").replace("植物生命", "生命")
			parts.append("%s %s" % [sn, StatPipeline.format_stat_value(str(k), float(net_d[k]))])
		rows.append({"text": "净变化：" + " · ".join(parts), "col": FontStyles.INK_PARCHMENT_PRIMARY, "bold": true})
	if rows.is_empty():
		rows.append({"text": "无额外羁绊门槛，购买后立即生效", "col": FontStyles.INK_PARCHMENT_MUTED, "bold": false})

	var fsz: int = FontStyles.sz(14, 18, 18)
	for rd_item: Dictionary in rows:
		var ml_v: int = 2 if str(rd_item["text"]).begins_with("净变化") else 1
		var lbl := PvzSeedPacketHelper.make_ink_lbl(str(rd_item["text"]), fsz, rd_item["col"] as Color, HORIZONTAL_ALIGNMENT_LEFT, true, bool(rd_item["bold"]))
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP; lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = false; lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; lbl.max_lines_visible = ml_v
		vb.add_child(lbl)
	return box
