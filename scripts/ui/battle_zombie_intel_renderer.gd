extends RefCounted
class_name BattleZombieIntelRenderer

## 本关敌情速览卡、独立全屏敌情档案右侧面板与当前卡组克制评估（零 Autoload 静态引用）

const SIDEBAR_PREVIEW_LIMIT := 6
const INTEL_BTN_NAME := "ZombieIntelBtn"
const METRIC_GRID_NAME := "IntelMetricGrid"
const METAL_IDS := ["bucket", "duck_bucket", "frost_bucket", "screendoor", "football", "ladder", "pogo", "digger", "canal_sailor", "lightning_rod", "cleanser_monk", "frontyard_bucket_breaker", "frontyard_tackle_captain"]
const SHIELD_IDS := ["screendoor", "mirror_magician", "pansidong_guard", "garden_face_changer", "garden_lantern"]
const VEHICLE_IDS := ["zomboni", "bobsled", "catapult", "frost_ice_roller"]
const FAST_JUMP_IDS := ["polevault", "pogo", "dolphin_rider", "garden_stilt_walker", "night_sprinter", "imp", "pansidong_scout", "pansidong_spiderling"]
const HEAVY_IDS := ["gargantuar", "giga_gargantuar", "disco_dancing", "frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard", "frost_ice_roller", "pansidong_queen", "baiguling_lord", "red_eye_tyrant", "dr_zomboss"]


static func _get_autoload(name_str: String) -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null(name_str) if (ml != null and ml.root != null) else null


static func get_zombie_data(zid: String) -> ZombieData:
	var dr := _get_autoload("DataRegistry")
	return dr.call("get_zombie", zid) as ZombieData if dr != null else null


static func get_plant_display_name(pid: String) -> String:
	var dr := _get_autoload("DataRegistry")
	var pd := dr.call("get_plant", pid) as PlantData if dr != null else null
	return pd.plant_name if pd != null else pid


static func classify_filter_bucket(z_entry: Dictionary, zd: ZombieData) -> String:
	var rk_lbl := str(z_entry.get("rank_label", ""))
	if bool(z_entry.get("is_boss", false)) or ("Boss" in rk_lbl) or ("精英" in rk_lbl):
		return "elite_boss"
	var rk := int(ZombieSpawnRanks.classify(zd, false))
	if rk >= int(ZombieSpawnRanks.Rank.T3):
		return "elite_boss"
	var zid := str(z_entry.get("id", ""))
	if zid == "yeti_treasure":
		return "special"
	if zd != null and (zd.is_armored or zd.armor_health > 0.0 or zd.trait_id != "" or rk == int(ZombieSpawnRanks.Rank.T2)):
		return "special"
	return "regular"


static func get_tier_badge(z_entry: Dictionary, zd: ZombieData) -> Dictionary:
	var zid := str(z_entry.get("id", ""))
	if bool(z_entry.get("is_boss", false)):
		return {"text": "首领", "bg": Color(0.76, 0.16, 0.14, 0.96), "border": Color(1.0, 0.62, 0.48, 0.98)}
	if zid == "yeti_treasure":
		return {"text": "奖励", "bg": Color(0.78, 0.56, 0.10, 0.96), "border": Color(1.0, 0.88, 0.46, 0.98)}
	var rk_lbl := str(z_entry.get("rank_label", ""))
	if ("精英" in rk_lbl) or int(ZombieSpawnRanks.classify(zd, false)) >= int(ZombieSpawnRanks.Rank.T3):
		return {"text": "精英", "bg": Color(0.80, 0.38, 0.10, 0.96), "border": Color(1.0, 0.78, 0.42, 0.96)}
	return {"text": "", "bg": Color.TRANSPARENT, "border": Color.TRANSPARENT}


static func get_rank_tag(z_entry: Dictionary, zd: ZombieData) -> Dictionary:
	var zid := str(z_entry.get("id", ""))
	if bool(z_entry.get("is_boss", false)): return {"short": "首领", "text": "T4 首领", "bg": Color(0.68, 0.16, 0.14, 0.95), "border": Color(1.0, 0.58, 0.44, 0.96), "fg": Color(1.0, 0.95, 0.88)}
	if zid == "yeti_treasure": return {"short": "奖励", "text": "奖励", "bg": Color(0.66, 0.46, 0.08, 0.95), "border": Color(1.0, 0.84, 0.42, 0.96), "fg": Color(1.0, 0.97, 0.86)}
	var rk_lbl := str(z_entry.get("rank_label", ""))
	var rk := int(ZombieSpawnRanks.classify(zd, false))
	if ("精英" in rk_lbl) or rk >= int(ZombieSpawnRanks.Rank.T3): return {"short": "精英", "text": "T3 精英", "bg": Color(0.72, 0.34, 0.08, 0.95), "border": Color(1.0, 0.74, 0.36, 0.96), "fg": Color(1.0, 0.96, 0.88)}
	if rk == int(ZombieSpawnRanks.Rank.T2): return {"short": "T2", "text": "T2 强化", "bg": Color(0.18, 0.38, 0.62, 0.93), "border": Color(0.56, 0.80, 1.0, 0.92), "fg": Color(0.92, 0.97, 1.0)}
	if rk == int(ZombieSpawnRanks.Rank.T1): return {"short": "T1", "text": "T1 常规", "bg": Color(0.18, 0.42, 0.28, 0.92), "border": Color(0.52, 0.84, 0.60, 0.88), "fg": Color(0.90, 1.0, 0.92)}
	return {"short": "T0", "text": "T0 基础", "bg": Color(0.32, 0.28, 0.24, 0.90), "border": Color(0.66, 0.60, 0.52, 0.82), "fg": Color(0.94, 0.91, 0.86)}


static func make_corner_pill(parent: Control, pos: Vector2, sz: Vector2, txt: String, bg: Color, bd: Color, fg: Color = Color(1.0, 0.97, 0.90), fsz: int = 10) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(bg, bd, 1, 5))
	var l := Label.new()
	l.text = txt
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", fg)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	p.add_child(l)
	parent.add_child(p)
	return p


static func get_card_texture(z_entry: Dictionary, use_headshot: bool = true) -> Texture2D:
	var zid := str(z_entry.get("id", "basic"))
	var is_b := bool(z_entry.get("is_boss", false))
	if is_b:
		var p_path := str(z_entry.get("portrait_path", ""))
		if p_path != "":
			var tx := VisualAssets.get_texture(p_path)
			if tx != null:
				return tx
		return VisualAssets.get_boss_portrait(zid)
	return ZombiePortraitCropHelper.get_headshot_texture(zid) if use_headshot else VisualAssets.get_zombie_portrait(zid)


static func build_sidebar_card(z_entry: Dictionary, node: MapNode, mobile: bool, on_click: Callable) -> Button:
	var zid := str(z_entry.get("id", "basic"))
	var zd := get_zombie_data(zid)
	var is_b := bool(z_entry.get("is_boss", false))
	var badge := get_tier_badge(z_entry, zd)
	var has_badge := str(badge["text"]) != ""
	var count := int(z_entry.get("count", 0))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(166.0, 78.0) if mobile else Vector2(113.0, 78.0)
	btn.focus_mode = Control.FOCUS_NONE
	var bg_col := Color(0.34, 0.14, 0.12, 0.94) if is_b else (Color(0.32, 0.21, 0.10, 0.94) if has_badge else Color(0.28, 0.18, 0.10, 0.94))
	var bd_col := Color(0.94, 0.36, 0.30, 0.95) if is_b else (Color(0.92, 0.58, 0.22, 0.92) if has_badge else Color(0.62, 0.44, 0.24, 0.88))
	var n_sb := AlmanacBookHelper.make_tile_style(bg_col, bd_col, 1, 7)
	var h_sb := AlmanacBookHelper.make_tile_style(bg_col.lightened(0.10), Color(1.0, 0.86, 0.38, 0.98), 2, 7)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	var info: Array[String] = [str(z_entry.get("name", zid))]
	for k: String in ["rank_label", "trait_tag"]:
		var d := str(z_entry.get(k, ""))
		if d != "" and not (d in info): info.append(d)
	btn.tooltip_text = DeckAdvisor.format_zombie_hover_detail(z_entry, node.wave_num, node) if node != null else " · ".join(info)
	if not mobile: VisualAssets.add_hover_pop(btn, 1.03)
	var pal := ZombiePortraitCropHelper.get_biome_backdrop_colors(zd.theme_tags if zd != null else [], zd.lane_affinity if zd != null else "land")
	AlmanacBookHelper.make_backdrop_panel(btn, Vector2(4.0, 12.0) if mobile else Vector2(6.0, 5.0), Vector2(54.0, 54.0) if mobile else Vector2(101.0, 46.0), pal["bg"] as Color, pal["bd"] as Color, 6)
	var icon := TextureRect.new()
	icon.position = Vector2(5.0, 13.0) if mobile else Vector2(34.0, 6.0)
	icon.size = Vector2(52.0, 52.0) if mobile else Vector2(44.0, 44.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = get_card_texture(z_entry, true)
	icon.modulate = Color.WHITE if is_b else ZombieTraits.get_base_tint(zid, false, false)
	btn.add_child(icon)
	var rank_tag := get_rank_tag(z_entry, zd)
	var rp := make_corner_pill(btn, Vector2(64.0, 46.0) if mobile else Vector2(4.0, 4.0), Vector2(94.0, 26.0) if mobile else Vector2(32.0 if has_badge else 28.0, 16.0), str(rank_tag["text"] if mobile else rank_tag["short"]), rank_tag["bg"] as Color, rank_tag["border"] as Color, rank_tag["fg"] as Color, FontStyles.sz(10, 18, 18) if mobile else 10)
	rp.name = "RankPill"
	var lbl := Label.new()
	lbl.name = "NameLabel"
	lbl.text = str(z_entry.get("name", zid))
	lbl.position = Vector2(60.0, 4.0) if mobile else Vector2(4.0, 53.0)
	lbl.size = Vector2(102.0, 38.0) if mobile else Vector2(105.0, 22.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.clip_text = true
	if mobile:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lbl.max_lines_visible = 2
		var bf := FontStyles.get_body_font()
		if bf != null: lbl.add_theme_font_override("font", bf)
	else:
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19) if mobile else FontStyles.sz(13, 14, 15))
	lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.92))
	lbl.add_theme_constant_override("outline_size", 2)
	btn.add_child(lbl)
	if on_click.is_valid(): btn.pressed.connect(on_click.bind(zid))
	return btn


static func ensure_intel_button(parent: Control, on_press: Callable) -> Button:
	var old := parent.get_node_or_null(INTEL_BTN_NAME) as Button
	if old != null:
		return old
	var btn := Button.new()
	btn.name = INTEL_BTN_NAME
	btn.position = Vector2(14.0, 188.0)
	btn.size = Vector2(356.0, 42.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.visible = false
	btn.clip_text = true
	btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 17))
	PauseMenu.apply_pvz_stone_button(btn, Color(0.96, 0.90, 0.68), Color(1.0, 0.97, 0.78), true)
	VisualAssets.add_hover_pop(btn, 1.02)
	btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if on_press.is_valid(): on_press.call("")
	)
	parent.add_child(btn)
	return btn


static func sync_intel_button(btn: Button, node: MapNode, show_flag: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var can_show := show_flag and node != null and node.is_combat_node() and not node.zombie_preview.is_empty()
	btn.visible = can_show
	if not can_show:
		return
	btn.text = "查看本关僵尸详情"


static func render_stat_grid_2x3(parent: Control, pos: Vector2, sz: Vector2, entries: Array) -> GridContainer:
	var old := parent.get_node_or_null(METRIC_GRID_NAME)
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var g := GridContainer.new()
	g.name = METRIC_GRID_NAME
	g.columns = 2
	g.position = pos
	g.size = sz
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 6)
	var cw := floorf((sz.x - 8.0) * 0.5)
	var ch := floorf((sz.y - 12.0) / 3.0)
	for ev: Variant in entries:
		var e := ev as Dictionary
		var card := Panel.new()
		card.custom_minimum_size = Vector2(cw, ch)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", AlmanacBookHelper.make_parchment_card_style(AlmanacBookHelper.PAPER_CARD_BG, AlmanacBookHelper.PAPER_CARD_BD, 1))
		var t := PvzSeedPacketHelper.make_ink_lbl(str(e.get("label", "")), FontStyles.sz(14, 16, 18), AlmanacBookHelper.INK_PAPER_MUTED, HORIZONTAL_ALIGNMENT_LEFT, false, false)
		t.position = Vector2(10.0, 0.0); t.size = Vector2(48.0, ch); card.add_child(t)
		var v := PvzSeedPacketHelper.make_ink_lbl(str(e.get("value", "")), FontStyles.sz(16, 18, 20), e.get("color", AlmanacBookHelper.INK_PAPER) as Color, HORIZONTAL_ALIGNMENT_RIGHT, false, true)
		v.clip_text = true; v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.position = Vector2(56.0, 0.0); v.size = Vector2(cw - 66.0, ch); card.add_child(v)
		g.add_child(card)
	parent.add_child(g)
	return g


static func evaluate_deck_counters(zid: String, zd: ZombieData, deck_ids: Array[String], owned_items: Array) -> Dictionary:
	var recs: Array[String] = []
	var lane := zd.lane_affinity if zd != null else "land"
	if zid in METAL_IDS: recs.append_array(["magnet_shroom", "gold_magnet", "cherry_bomb", "jalapeno"])
	if zid == "balloon": recs.append_array(["blover", "cattail", "cactus", "starfruit"])
	if lane == "water": recs.append_array(["cattail", "tangle_kelp", "sea_shroom", "lily_pad"])
	if zid in SHIELD_IDS: recs.append_array(["fume_shroom", "gloom_shroom", "melon_pult", "winter_melon", "cabbage_pult"])
	if zid in VEHICLE_IDS: recs.append_array(["spikeweed", "spikerock", "jalapeno", "umbrella_leaf"])
	if zid == "digger": recs.append_array(["split_pea", "magnet_shroom", "gloom_shroom", "potato_mine"])
	if zid in FAST_JUMP_IDS: recs.append_array(["tall_nut", "wallnut", "snow_pea", "winter_melon"])
	if zid in HEAVY_IDS: recs.append_array(["cherry_bomb", "jalapeno", "doom_shroom", "winter_melon", "squash", "cob_cannon"])
	var uniq: Array[String] = []
	for pid in recs:
		if not (pid in uniq): uniq.append(pid)
	var matched: Array[String] = []; var missing: Array[String] = []
	for pid in uniq:
		if pid in deck_ids: matched.append(get_plant_display_name(pid))
		else: missing.append(get_plant_display_name(pid))
	if zid == "balloon" and ("newton_gravity_apple" in owned_items): matched.append("牛顿苹果(饰品)")
	var lines: Array[String] = []
	if uniq.is_empty():
		lines.append("[color=#216B32]✓ 常规防线即可处理[/color]")
	else:
		if not matched.is_empty(): lines.append("[color=#216B32]✓ 已带克制：%s[/color]" % " / ".join(matched.slice(0, 4)))
		else: lines.append("[color=#9E5200]⚠ 当前卡组暂无直克植物[/color]")
		if not missing.is_empty(): lines.append("[color=#7A4B10]· 可补充：%s[/color]" % " / ".join(missing.slice(0, 4)))
	return {"matched": matched, "missing": missing, "bbcode": "\n".join(lines)}


static func render_detail_pane(right_bg: Panel, stage_host: Control, portrait: TextureRect, name_lbl: Label, tags_lbl: Label, body_rtl: RichTextLabel, z_entry: Dictionary, node: MapNode, deck_ids: Array[String], owned_items: Array) -> void:
	var zid := str(z_entry.get("id", "basic"))
	var zd := get_zombie_data(zid)
	var is_b := bool(z_entry.get("is_boss", false))
	var theme_tags: Array = zd.theme_tags if zd != null else []
	var lane := zd.lane_affinity if zd != null else "land"
	for c in stage_host.get_children(): c.queue_free()
	ZombiePortraitCropHelper.make_lawn_stage_window(stage_host, Vector2.ZERO, stage_host.size, theme_tags, lane)
	portrait.texture = get_card_texture(z_entry, false)
	portrait.modulate = Color.WHITE if is_b else ZombieTraits.get_base_tint(zid, false, false)
	name_lbl.text = str(z_entry.get("name", zd.zombie_name if zd != null else zid))
	var trait_lbl := str(z_entry.get("trait_tag", MapEncounterTextHelper.get_zombie_trait_label(zid, is_b)))
	var lane_lbl := "水路限定" if lane == "water" else ("水陆两栖" if lane == "both" else "陆路")
	var rk_lbl := str(z_entry.get("rank_label", ZombieSpawnRanks.label(ZombieSpawnRanks.classify(zd, is_b))))
	var p_cnt: int = int(z_entry.get("promoted_elite_count", 0))
	var p_txt: String = (" · 含%d只精英变体" % p_cnt) if (p_cnt > 0 and not ("含" in rk_lbl)) else ""
	var seen := ZombieAlmanacOverlay.is_zombie_unlocked(zid) or UnlockService.get_zombie_kills(zid) > 0
	tags_lbl.text = "[%s]%s · %s%s" % [rk_lbl, p_txt, lane_lbl, ("" if seen else " · 新威胁")]
	var hp_mult := DeckAdvisor.estimate_zombie_hp_mult(zid, is_b, node.wave_num if node != null else 1, node)
	var hp_val := int(round((zd.max_health if zd != null else 100.0) * hp_mult))
	var has_armor := zd != null and (zd.is_armored or zd.armor_health > 0.0)
	var armor_val := int(round(zd.armor_health * hp_mult)) if has_armor else 0
	var spd_str := "%s(%d)" % [ZombiePortraitCropHelper.format_speed_label(zd.speed if zd != null else 30.0), int(round(zd.speed if zd != null else 30.0))]
	var dmg_str := ("%d/%.1fs" % [int(zd.attack_damage), zd.attack_cooldown]) if zd != null else "-"
	render_stat_grid_2x3(right_bg, Vector2(18.0, 142.0), Vector2(right_bg.size.x - 36.0, 144.0), [
		{"label": "生命", "value": "%d" % hp_val, "color": Color(0.66, 0.14, 0.12)},
		{"label": "护甲", "value": ("%d" % armor_val) if armor_val > 0 else "无", "color": Color(0.32, 0.36, 0.46)},
		{"label": "移速", "value": spd_str, "color": Color(0.14, 0.38, 0.58)},
		{"label": "啃咬", "value": dmg_str, "color": Color(0.50, 0.24, 0.06)},
		{"label": "威胁", "value": ZombiePortraitCropHelper.format_threat_stars(zd.threat_cost if zd != null else 10), "color": Color(0.56, 0.34, 0.02)},
		{"label": "定位", "value": trait_lbl, "color": Color(0.28, 0.22, 0.46)},
	])
	var hint := DeckAdvisor.get_weakness_hint(zid)
	if hint == "基础僵尸" and ZombiePortraitCropHelper.EXTRA_HINTS.has(zid): hint = str(ZombiePortraitCropHelper.EXTRA_HINTS[zid])
	var c_res := evaluate_deck_counters(zid, zd, deck_ids, owned_items)
	var cc_bb := ZombieCCResistanceUi.format_intel_bbcode(zid, is_b)
	body_rtl.text = "%s[color=#7A3F00][b]特性与弱点：[/b][/color]%s\n\n[color=#1B5E7A][b]当前卡组应对评估：[/b][/color]\n%s" % [(cc_bb + "\n\n") if cc_bb != "" else "", hint, str(c_res["bbcode"])]
