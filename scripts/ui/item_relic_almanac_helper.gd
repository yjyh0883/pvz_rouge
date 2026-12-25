extends RefCounted
class_name ItemRelicAlmanacHelper




static func get_relic_cat(relic: Dictionary) -> String:
	if str(relic.get("category", "")) == "drawback":
		return "drawback"
	if BossRelicChoiceService.ROUTES.has(str(relic.get("id", ""))):
		return "archetype"
	return "general"


static func get_relic_cat_label(relic: Dictionary) -> String:
	var cat: = get_relic_cat(relic)
	return "代价型圣物" if cat == "drawback" else ("流派核心圣物" if cat == "archetype" else "通用传奇圣物")


static func is_relic_id(id: String) -> bool:
	return not TowerActConfig.get_boss_relic(id).is_empty()


static func count_unlocked_relics() -> int:
	var unl: = 0
	for rv in TowerActConfig.BOSS_RELICS:
		if UnlockService.is_relic_unlocked(str((rv as Dictionary).get("id", ""))):
			unl += 1
	return unl


static func collect_filtered_relic_ids(filter_id: String) -> Array[String]:
	var out: Array[String] = []
	if not (filter_id in ["all", "relic", "unlocked", "locked"]):
		return out
	for rv in TowerActConfig.BOSS_RELICS:
		var rid: = str((rv as Dictionary).get("id", ""))
		var unl: = UnlockService.is_relic_unlocked(rid)
		if filter_id == "unlocked" and not unl:
			continue
		if filter_id == "locked" and unl:
			continue
		out.append(rid)
	return out


static func make_relic_card_btn(rid: String, on_select: Callable) -> Button:
	var r: = TowerActConfig.get_boss_relic(rid)
	var st: = UnlockService.get_entry_state("relic", rid)
	var cat: = get_relic_cat(r)
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(98, 108)
	btn.flat = false
	btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);on_select.call(rid))
	var tex: = TextureRect.new()
	tex.position = Vector2(17, 10);tex.size = Vector2(64, 64)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.texture = VisualAssets.get_texture(str(r.get("icon_path", "res://assets/ui/icon_trophy.png")))
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tex)
	AlmanacNavBar.apply_state_badge(btn, tex, st)
	var lbl: = Label.new()
	lbl.position = Vector2(3, 78);lbl.size = Vector2(92, 26)
	lbl.text = "???" if st == "locked" else str(r.get("name", rid))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 16));lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_col: = Color(0.68, 0.66, 0.62) if st == "locked" else (Color(1.0, 0.56, 0.42) if cat == "drawback" else (r.get("accent", Color(1.0, 0.88, 0.4)) as Color))
	lbl.add_theme_color_override("font_color", name_col)
	btn.add_child(lbl)
	return btn


static func render_relic_detail(rid: String, icon: TextureRect, name_l: Label, tags_l: Label, stats_l: Label, body_l: RichTextLabel) -> void :
	var r: = TowerActConfig.get_boss_relic(rid)
	if r.is_empty():
		return
	var st: = UnlockService.get_entry_state("relic", rid)
	icon.texture = VisualAssets.get_texture(str(r.get("icon_path", "res://assets/ui/icon_trophy.png")))
	icon.self_modulate = Color(0.1, 0.1, 0.12, 0.92) if st == "locked" else Color.WHITE
	UiLockIconHelper.set_node_lock_icon(icon, st == "locked", Vector2(26, 26), 36.0)
	name_l.text = "???" if st == "locked" else str(r.get("name", rid))
	tags_l.text = "[%s]  Boss三选一" % get_relic_cat_label(r)
	stats_l.text = "阶段首领圣物"
	var body: = AlmanacNavBar.format_state_bbcode("relic", rid, "累计持有")
	if st != "locked":
		body += "[color=#8CE8FF]【圣物效果】[/color]\n%s\n\n" % str(r.get("desc", ""))
	body_l.text = body
