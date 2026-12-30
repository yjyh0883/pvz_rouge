extends CanvasLayer
class_name ZombieAlmanacOverlay

## 僵尸图鉴（大头半身裁切 + 亮色生态底框 + 实景草坪微缩舞台窗 + 威胁星级与玩家化属性）

const EXTRA_HINTS := ZombiePortraitCropHelper.EXTRA_HINTS
const FILTERS := [
	{"id": "all", "label": "全部"}, {"id": "common", "label": "主线"}, {"id": "night_frost", "label": "夜/冰"},
	{"id": "aquatic", "label": "水路"}, {"id": "pansidong", "label": "盘丝洞"}, {"id": "other_dlc", "label": "其他DLC"},
]

var _filter_id: String = "all"
var _selected_id: String = "basic"
var _preview_eat: bool = false
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _scroll: ScrollContainer = null
var _card_btns: Dictionary = {}
var _right_bg: Panel = null
var _stage_host: Control = null
var _detail_portrait: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60) -> ZombieAlmanacOverlay:
	if parent == null:
		return null
	var ov := ZombieAlmanacOverlay.new()
	ov.layer = target_layer; ov.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(ov)
	return ov


static func is_zombie_unlocked(zid: String) -> bool:
	return (zid in LeftHintToast.SKIP_AUTO_ZOMBIES) or SaveService.has_seen_hint("zombie_" + zid)


func _init() -> void: layer = 60; process_mode = Node.PROCESS_MODE_ALWAYS
func _ready() -> void:
	_build_ui()
	set_filter("all")
	AlmanacLayoutHelper.attach_resize_listener(self, _rebuild_preserve_state)


func on_display_adapt_changed() -> void:
	_rebuild_preserve_state()


func _rebuild_preserve_state() -> void:
	var saved_scroll := _scroll.scroll_vertical if (_scroll != null and is_instance_valid(_scroll)) else 0
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	_filter_btns.clear()
	_card_btns.clear()
	_build_ui()
	set_filter(_filter_id)
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = saved_scroll
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled(); queue_free()


func set_filter(fid: String) -> void:
	_filter_id = fid
	for k: Variant in _filter_btns:
		AlmanacStyleHelper.apply_filter_btn_style(_filter_btns[k] as Button, str(k) == fid, false)
	_refresh_grid()
	var ids := get_filtered_ids()
	if not ids.is_empty():
		select_zombie(_selected_id if (_selected_id in ids) else ids[0])


func select_zombie(zid: String) -> void:
	_selected_id = zid; _preview_eat = false
	for k: Variant in _card_btns:
		var b := _card_btns[k] as Button
		var sel := (str(k) == zid)
		var sb := AlmanacBookHelper.make_card_box_style(sel, Color(0.38, 0.28, 0.12, 0.98) if sel else Color(0.24, 0.18, 0.11, 0.96), Color(0.56, 0.42, 0.20, 0.90))
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(zid)


func get_filtered_ids() -> Array[String]:
	var matched: Array[ZombieData] = []
	for zd_v: Variant in DataRegistry.get_all_zombies():
		var zd := zd_v as ZombieData
		if zd != null and _matches_filter(zd):
			matched.append(zd)
	matched.sort_custom(func(a: ZombieData, b: ZombieData) -> bool:
		return (a.threat_cost < b.threat_cost) if a.threat_cost != b.threat_cost else (a.zombie_id < b.zombie_id)
	)
	var out: Array[String] = []
	for zd in matched:
		out.append(zd.zombie_id)
	return out


func _matches_filter(zd: ZombieData) -> bool:
	match _filter_id:
		"common": return "common" in zd.theme_tags
		"night_frost": return ("mist_night" in zd.theme_tags) or ("frostbite_cave" in zd.theme_tags)
		"aquatic": return ("aquatic" in zd.theme_tags) or (zd.lane_affinity in ["water", "both"])
		"pansidong": return "pansidong" in zd.theme_tags
		"other_dlc":
			for t: String in ["rainforest", "chinese_garden", "baiguling", "special"]:
				if t in zd.theme_tags: return true
			return false
		_: return true


func _build_ui() -> void:
	var shell := AlmanacBookHelper.build_book_shell(self, 0.42)
	var win := shell["win"] as Panel
	_scroll = shell["scroll"] as ScrollContainer
	_right_bg = shell["right_bg"] as Panel
	var fbar_rect := shell["fbar_rect"] as Rect2
	AlmanacNavBar.attach(win, self, "zombie", "", "郊区图鉴")

	var fbar := HBoxContainer.new()
	fbar.position = fbar_rect.position; fbar.size = fbar_rect.size
	fbar.add_theme_constant_override("separation", 6); win.add_child(fbar)
	for f_v: Variant in FILTERS:
		var f := f_v as Dictionary
		var fid := str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(90.0 if fid == "other_dlc" else 82.0, fbar_rect.size.y)
		btn.text = str(f["label"])
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn); _filter_btns[fid] = btn

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8); _grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)

	var rw := _right_bg.size.x
	_stage_host = Control.new(); _stage_host.name = "StageWindowHost"
	_stage_host.position = Vector2(18, 16); _stage_host.size = Vector2(142, 126)
	_right_bg.add_child(_stage_host)
	_detail_portrait = TextureRect.new(); _detail_portrait.name = "DetailPortrait"
	_detail_portrait.position = Vector2(26, 20); _detail_portrait.size = Vector2(126, 114)
	_detail_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_bg.add_child(_detail_portrait)
	var toggle_btn := Button.new()
	toggle_btn.position = Vector2(18, 16); toggle_btn.size = Vector2(142, 126)
	toggle_btn.flat = true; toggle_btn.focus_mode = Control.FOCUS_NONE
	toggle_btn.tooltip_text = ""
	toggle_btn.pressed.connect(_toggle_stage_pose); _right_bg.add_child(toggle_btn)

	_detail_name = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(174, 24), Vector2(rw - 192.0, 36), "", 24, AlmanacBookHelper.INK_PAPER, true)
	_detail_tags = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(174, 64), Vector2(rw - 192.0, 62), "", 14, Color(0.32, 0.22, 0.50), false, true)
	_detail_body = AlmanacBookHelper.make_paper_richtext(_right_bg, Vector2(18, 266), Vector2(rw - 36.0, _right_bg.size.y - 280.0), 16, 17)


func _toggle_stage_pose() -> void:
	var sf := ZombieVisualAssets.get_zombie_frames(_selected_id)
	if sf == null or not sf.has_animation("eat") or sf.get_frame_count("eat") <= 0: return
	_preview_eat = not _preview_eat; Sfx.play("ui_click", 0.04)
	_detail_portrait.texture = sf.get_frame_texture("eat" if _preview_eat else "walk", 0)


func _refresh_grid() -> void:
	for c in _grid.get_children(): c.queue_free()
	_card_btns.clear()
	var mob := PlatformProfile.is_mobile()
	var gm := AlmanacLayoutHelper.compute_grid_metrics(_scroll.size.x, mob, 130.0, 128.0, 8.0, 128.0)
	_grid.columns = int(gm["cols"])
	var cw := float(gm["card_w"])
	var ch := float(gm["card_h"])
	var art_h := maxf(64.0, ch - (44.0 if mob else 42.0))
	for zid in get_filtered_ids():
		var zd := DataRegistry.get_zombie(zid)
		if zd == null: continue
		var unl := is_zombie_unlocked(zid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(cw, ch); btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_zombie(zid))
		var pal := ZombiePortraitCropHelper.get_biome_backdrop_colors(zd.theme_tags, zd.lane_affinity)
		AlmanacBookHelper.make_backdrop_panel(btn, Vector2(8, 7), Vector2(cw - 16.0, art_h), pal["bg"] as Color, pal["bd"] as Color, 8)
		var tex := TextureRect.new()
		tex.position = Vector2(12, 9); tex.size = Vector2(cw - 24.0, art_h - 4.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = ZombiePortraitCropHelper.get_headshot_texture(zid); tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not unl:
			tex.modulate = Color(0.45, 0.48, 0.54, 0.92)
			UiLockIconHelper.set_node_lock_icon(btn, true, Vector2(cw - 32.0, 9.0), 22.0 if mob else 18.0)
		btn.add_child(tex)
		var lbl := Label.new()
		lbl.position = Vector2(4, 9.0 + art_h); lbl.size = Vector2(cw - 8.0, ch - art_h - 12.0)
		lbl.text = zd.zombie_name; lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19) if mob else FontStyles.sz(13, 14, 15))
		lbl.add_theme_constant_override("outline_size", 2); lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.max_lines_visible = 2; lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Color(1.0, 0.88, 0.42) if (zid in ["pansidong_queen", "red_eye_tyrant", "dr_zomboss"]) else (Color(0.92, 0.84, 1.0) if ZombiePortraitCropHelper.is_dlc_exclusive(zd) else (Color(0.98, 0.97, 0.92) if unl else Color(0.84, 0.86, 0.90)))
		lbl.add_theme_color_override("font_color", col); FontStyles.apply_body(lbl)
		btn.add_child(lbl); _grid.add_child(btn); _card_btns[zid] = btn


func _render_detail(zid: String) -> void:
	var zd := DataRegistry.get_zombie(zid)
	if zd == null: return
	for c in _stage_host.get_children(): c.queue_free()
	ZombiePortraitCropHelper.make_lawn_stage_window(_stage_host, Vector2.ZERO, _stage_host.size, zd.theme_tags, zd.lane_affinity)
	_detail_portrait.texture = ZombieVisualAssets.get_zombie_portrait(zid)
	_detail_name.text = zd.zombie_name
	var trait_lbl := MapEncounterTextHelper.get_zombie_trait_label(zid, zid == "pansidong_queen")
	var lane_lbl := "水路限定" if zd.lane_affinity == "water" else ("水陆两栖" if zd.lane_affinity == "both" else "陆路")
	var z_kills := UnlockService.get_zombie_kills(zid)
	var is_seen := is_zombie_unlocked(zid) or z_kills > 0
	_detail_tags.text = ("[%s] [%s]\n已击杀 %d" % [trait_lbl, lane_lbl, z_kills]) if is_seen else ("[%s] [%s]" % [trait_lbl, lane_lbl])
	UiLockIconHelper.set_node_lock_icon(_detail_portrait, not is_seen, Vector2(96, 84), 24.0)
	var armor_str := (" + 甲%d" % int(zd.armor_health)) if (zd.is_armored or zd.armor_health > 0.0) else ""
	AlmanacBookHelper.make_metric_grid(_right_bg, Vector2(18, 148), Vector2(_right_bg.size.x - 36.0, 108), [
		{"label": "生命 / 护甲", "value": "♥%d%s" % [int(zd.max_health), armor_str], "color": Color(0.64, 0.14, 0.12)},
		{"label": "移动速度", "value": ZombiePortraitCropHelper.format_speed_label(zd.speed), "color": Color(0.16, 0.38, 0.58)},
		{"label": "啃咬伤害", "value": "%d / %.1fs" % [int(zd.attack_damage), zd.attack_cooldown], "color": Color(0.46, 0.24, 0.06)},
		{"label": "威胁 / 登场", "value": "%s / 波%d起" % [ZombiePortraitCropHelper.format_threat_stars(zd.threat_cost), zd.min_difficulty], "color": Color(0.56, 0.34, 0.02)},
	])
	var hint := DeckAdvisor.get_weakness_hint(zid)
	if hint == "基础僵尸" and ZombiePortraitCropHelper.EXTRA_HINTS.has(zid):
		hint = str(ZombiePortraitCropHelper.EXTRA_HINTS[zid])
	var armor_tip := ZombiePortraitCropHelper.format_armor_tip(zid, zd, lane_lbl)
	var cc_bb := ZombieCCResistanceUi.format_intel_bbcode(zid, zid in ["pansidong_queen", "baiguling_lord", "red_eye_tyrant", "dr_zomboss"])
	var flavor := AlmanacFlavorCatalog.get_zombie_flavor(zid) if is_seen else ""
	var flavor_bb := ("\n\n[color=#6E4B28]“%s”[/color]" % flavor) if flavor != "" else ""
	_detail_body.text = "[color=#7A3F00]【机制特性与弱点对策】[/color]\n%s%s\n\n[color=#1B5E7A]【出没世界】[/color]\n%s\n\n[color=#9E2216]【防具与行路提示】[/color]\n%s%s" % [hint, ("\n\n" + cc_bb) if cc_bb != "" else "", ZombiePortraitCropHelper.format_worlds_label(zd.theme_tags), armor_tip, flavor_bb]
