extends RefCounted
class_name ItemRelicAlmanacHelper

## 饰品与圣物图鉴共用卡片、品质亮底配色与羊皮纸圣物详情渲染

const RARITY_BACKDROPS := {
	"common": {"bg": Color(0.89, 0.87, 0.80), "bd": Color(0.58, 0.54, 0.45)},
	"rare": {"bg": Color(0.82, 0.90, 0.97), "bd": Color(0.28, 0.54, 0.78)},
	"epic": {"bg": Color(0.91, 0.84, 0.97), "bd": Color(0.58, 0.32, 0.76)},
	"legend": {"bg": Color(0.99, 0.93, 0.76), "bd": Color(0.80, 0.56, 0.08)},
	"curse": {"bg": Color(0.94, 0.83, 0.85), "bd": Color(0.68, 0.24, 0.28)},
	"relic": {"bg": Color(0.99, 0.90, 0.72), "bd": Color(0.76, 0.48, 0.08)},
}


static func get_backdrop(key: String) -> Dictionary:
	return RARITY_BACKDROPS.get(key, RARITY_BACKDROPS["common"]) as Dictionary


static func get_relic_cat(relic: Dictionary) -> String:
	if str(relic.get("category", "")) == "drawback":
		return "drawback"
	if BossRelicChoiceService.ROUTES.has(str(relic.get("id", ""))):
		return "archetype"
	return "general"


static func get_relic_cat_label(relic: Dictionary) -> String:
	var cat := get_relic_cat(relic)
	return "代价型圣物" if cat == "drawback" else ("流派核心圣物" if cat == "archetype" else "通用传奇圣物")


static func is_relic_id(id: String) -> bool:
	return not TowerActConfig.get_boss_relic(id).is_empty()


static func count_unlocked_relics() -> int:
	var unl := 0
	for rv: Variant in TowerActConfig.BOSS_RELICS:
		if UnlockService.is_relic_unlocked(str((rv as Dictionary).get("id", ""))):
			unl += 1
	return unl


static func collect_filtered_relic_ids(filter_id: String) -> Array[String]:
	var out: Array[String] = []
	if not (filter_id in ["all", "relic", "unlocked", "locked"]):
		return out
	for rv: Variant in TowerActConfig.BOSS_RELICS:
		var rid := str((rv as Dictionary).get("id", ""))
		var unl := UnlockService.is_relic_unlocked(rid)
		if filter_id == "unlocked" and not unl:
			continue
		if filter_id == "locked" and unl:
			continue
		out.append(rid)
	return out


static func make_relic_card_btn(rid: String, on_select: Callable, card_w: float = 0.0, card_h: float = 0.0) -> Button:
	var r := TowerActConfig.get_boss_relic(rid)
	var st := UnlockService.get_entry_state("relic", rid)
	var cat := get_relic_cat(r)
	var mob := PlatformProfile.is_mobile()
	var cw := card_w if card_w > 40.0 else (146.0 if mob else 112.0)
	var ch := card_h if card_h > 40.0 else (144.0 if mob else 120.0)
	var art_h := maxf(60.0, ch - (48.0 if mob else 40.0))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(cw, ch)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); on_select.call(rid))
	var pal := get_backdrop("curse" if cat == "drawback" else "relic")
	AlmanacBookHelper.make_backdrop_panel(btn, Vector2(8, 7), Vector2(cw - 16.0, art_h), pal["bg"] as Color, pal["bd"] as Color, 8)
	var tex := TextureRect.new()
	tex.position = Vector2(16, 10)
	tex.size = Vector2(cw - 32.0, art_h - 6.0)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.texture = VisualAssets.get_texture(str(r.get("icon_path", "res://assets/ui/icon_trophy.png")))
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tex)
	AlmanacNavBar.apply_state_badge(btn, tex, st)
	var lbl := Label.new()
	lbl.position = Vector2(4, 9.0 + art_h)
	lbl.size = Vector2(cw - 8.0, ch - art_h - 12.0)
	lbl.text = "???" if st == "locked" else str(r.get("name", rid))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19) if mob else FontStyles.sz(13, 14, 16))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.max_lines_visible = 2
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_col := Color(0.80, 0.80, 0.78) if st == "locked" else (Color(1.0, 0.66, 0.56) if cat == "drawback" else Color(1.0, 0.90, 0.46))
	lbl.add_theme_color_override("font_color", name_col)
	FontStyles.apply_body(lbl)
	btn.add_child(lbl)
	return btn


static func format_translated_stat_mods(stat_mods: Dictionary) -> String:
	if stat_mods.is_empty():
		return ""
	var lines: Array[String] = []
	for mk_v: Variant in stat_mods:
		var mk := str(mk_v)
		var val := float(stat_mods[mk_v])
		var zh := str(StatPipeline.STAT_NAMES.get(mk, mk))
		var fmt := StatPipeline.format_stat_value(mk, val)
		if val >= 0.0:
			lines.append("[color=#1B6E22]▲ %s %s[/color]" % [zh, fmt])
		else:
			lines.append("[color=#A6241C]▼ %s %s[/color]" % [zh, fmt])
	return "\n".join(lines)


static func render_relic_detail(rid: String, icon: TextureRect, name_l: Label, tags_l: Label, stats_l: Label, body_l: RichTextLabel, icon_bg: Panel = null) -> void:
	var r := TowerActConfig.get_boss_relic(rid)
	if r.is_empty():
		return
	var st := UnlockService.get_entry_state("relic", rid)
	var cat := get_relic_cat(r)
	if icon_bg != null:
		var pal := get_backdrop("curse" if cat == "drawback" else "relic")
		icon_bg.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(pal["bg"] as Color, pal["bd"] as Color, 2, 10))
	icon.texture = VisualAssets.get_texture(str(r.get("icon_path", "res://assets/ui/icon_trophy.png")))
	icon.self_modulate = Color(0.32, 0.34, 0.38, 0.90) if st == "locked" else Color.WHITE
	UiLockIconHelper.set_node_lock_icon(icon, st == "locked", Vector2(26, 26), 34.0)
	name_l.text = "???" if st == "locked" else str(r.get("name", rid))
	tags_l.text = "[%s]  Boss三选一" % get_relic_cat_label(r)
	if stats_l != null:
		stats_l.text = "阶段圣物"
	var body := AlmanacNavBar.format_state_bbcode("relic", rid, "累计持有")
	if st != "locked":
		body += "[color=#1B5E7A]【圣物效果】[/color]\n%s\n\n" % str(r.get("desc", ""))
	body_l.text = body
