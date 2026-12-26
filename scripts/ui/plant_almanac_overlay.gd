extends CanvasLayer
class_name PlantAlmanacOverlay

## 植物图鉴（PvZ1 双页木框 + 羊皮纸详情 + 亮底植物格）

const FILTERS := [
	{"id": "all", "label": "全部"},
	{"id": "attacker", "label": "攻击"},
	{"id": "producer", "label": "产阳"},
	{"id": "defender", "label": "防御"},
	{"id": "bomber", "label": "爆破"},
	{"id": "eco", "label": "生态"},
	{"id": "locked", "label": ""},
]

var _filter_id: String = "all"
var _selected_id: String = "lily_pad"
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _right_bg: Panel = null
var _detail_portrait: TextureRect = null
var _detail_card: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_eco: RichTextLabel = null


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_refresh_grid()
	var ids := _get_filtered_ids()
	if not ids.is_empty():
		select_plant(ids[0])
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void:
	_filter_id = fid
	for k: Variant in _filter_btns:
		var b := _filter_btns[k] as Button
		b.modulate = Color(1.0, 0.94, 0.56) if str(k) == fid else Color(0.88, 0.90, 0.88)
	_refresh_grid()
	var ids := _get_filtered_ids()
	if not ids.is_empty() and not (_selected_id in ids):
		select_plant(ids[0])


func select_plant(pid: String) -> void:
	_selected_id = pid
	for k: Variant in _card_btns:
		var b := _card_btns[k] as Button
		var sel := (str(k) == pid)
		var sb := AlmanacBookHelper.make_card_box_style(sel, Color(0.38, 0.28, 0.12, 0.98) if sel else Color(0.27, 0.18, 0.09, 0.96), Color(0.56, 0.42, 0.20, 0.9))
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(pid)


func _build_ui() -> void:
	var shell := AlmanacBookHelper.build_book_shell(self, 0.43)
	var win := shell["win"] as Panel
	var scroll := shell["scroll"] as ScrollContainer
	_right_bg = shell["right_bg"] as Panel
	var fbar_rect := shell["fbar_rect"] as Rect2

	var all_pids := DataRegistry.get_all_plant_ids()
	var unl_cnt := 0
	for pid_v: Variant in all_pids:
		if UnlockService.is_plant_unlocked(str(pid_v)):
			unl_cnt += 1
	AlmanacNavBar.attach(win, self, "plant", "res://assets/ui/ui_almanac.png", "植物图鉴 · %d/%d" % [unl_cnt, all_pids.size()])

	var fbar := HBoxContainer.new()
	fbar.position = fbar_rect.position
	fbar.size = fbar_rect.size
	fbar.add_theme_constant_override("separation", 6)
	win.add_child(fbar)
	for f_v: Variant in FILTERS:
		var f := f_v as Dictionary
		var fid := str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(46.0 if fid == "locked" else 78.0, fbar_rect.size.y)
		if fid == "locked":
			UiLockIconHelper.apply_button_lock_icon(btn, 20, "筛选未解锁")
		else:
			btn.text = str(f["label"])
			btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		AlmanacBookHelper.apply_disabled_stone_contrast(btn)
		UiLockIconHelper.tighten_button_margins(btn, 6, 4)
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn)
		_filter_btns[fid] = btn

	_grid = GridContainer.new()
	_grid.columns = 4 if PlatformProfile.is_mobile() else 5
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	var rw := _right_bg.size.x
	AlmanacBookHelper.make_backdrop_panel(_right_bg, Vector2(18, 16), Vector2(96, 96), Color(0.82, 0.92, 0.72), Color(0.46, 0.60, 0.28), 10)
	_detail_portrait = TextureRect.new()
	_detail_portrait.position = Vector2(22, 20); _detail_portrait.size = Vector2(88, 88)
	_detail_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_right_bg.add_child(_detail_portrait)

	_detail_card = TextureRect.new()
	_detail_card.position = Vector2(rw - 86.0, 12.0); _detail_card.size = Vector2(68, 96)
	_detail_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_right_bg.add_child(_detail_card)

	_detail_name = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(126, 20), Vector2(rw - 224.0, 34), "", 24, AlmanacBookHelper.INK_PAPER, true)
	_detail_tags = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(126, 56), Vector2(rw - 224.0, 50), "", 14, Color(0.18, 0.44, 0.14), false, true)
	_detail_eco = AlmanacBookHelper.make_paper_richtext(_right_bg, Vector2(18, 224), Vector2(rw - 36.0, _right_bg.size.y - 240.0), 16, 17)


func _get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	for pid in BrainTraitCatalog.PLANT_POOL_ORDER:
		var pd := DataRegistry.get_plant(pid)
		if pd != null and _matches_filter(pd):
			out.append(pid)
	for pid in DataRegistry.get_all_plant_ids():
		if pid in out:
			continue
		var pd := DataRegistry.get_plant(pid)
		if pd != null and _matches_filter(pd):
			out.append(pid)
	return out


func _matches_filter(pd: PlantData) -> bool:
	match _filter_id:
		"eco":
			return pd.plant_type == "carrier" or ("aquatic" in pd.tags) or ("support" in pd.tags) or ("carrier" in pd.tags) or pd.plant_id in ["torchwood", "snow_pea", "ice_shroom"]
		"locked":
			return not UnlockService.is_plant_unlocked(pd.plant_id)
		"all":
			return true
		_:
			return pd.plant_type == _filter_id


func _refresh_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_card_btns.clear()
	var mob := PlatformProfile.is_mobile()
	var cw := 146.0 if mob else 112.0
	var ch := 148.0 if mob else 124.0
	for pid in _get_filtered_ids():
		var pd := DataRegistry.get_plant(pid)
		if pd == null:
			continue
		var st := UnlockService.get_entry_state("plant", pid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(cw, ch)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_plant(pid))
		AlmanacBookHelper.make_backdrop_panel(btn, Vector2(8, 7), Vector2(cw - 16.0, 92.0 if mob else 80.0), Color(0.84, 0.93, 0.78) if st != "locked" else Color(0.76, 0.79, 0.80), Color(0.42, 0.58, 0.28), 7)
		var tex := TextureRect.new()
		tex.position = Vector2(14, 10)
		tex.size = Vector2(cw - 28.0, 86.0 if mob else 74.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_plant_card_texture(pid)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tex)
		AlmanacNavBar.apply_state_badge(btn, tex, st)
		var lbl := Label.new()
		lbl.position = Vector2(4, 101 if mob else 90)
		lbl.size = Vector2(cw - 8.0, 42 if mob else 30)
		lbl.text = "???" if st == "locked" else pd.plant_name
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19) if mob else FontStyles.sz(13, 14, 16))
		lbl.add_theme_color_override("font_color", Color(0.80, 0.82, 0.78) if st == "locked" else Color(1.0, 0.98, 0.90))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.max_lines_visible = 2
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		FontStyles.apply_body(lbl)
		btn.add_child(lbl)
		_grid.add_child(btn)
		_card_btns[pid] = btn


func _render_detail(pid: String) -> void:
	var pd := DataRegistry.get_plant(pid)
	if pd == null:
		return
	var st := UnlockService.get_entry_state("plant", pid)
	_detail_portrait.texture = VisualAssets.get_plant_portrait(pid)
	_detail_card.texture = VisualAssets.get_plant_card_texture(pid)
	var mod := Color(0.32, 0.34, 0.38, 0.90) if st == "locked" else Color.WHITE
	_detail_portrait.self_modulate = mod
	_detail_card.self_modulate = mod
	UiLockIconHelper.set_node_lock_icon(_detail_portrait, st == "locked", Vector2(26, 26), 34.0)
	_detail_name.text = "???" if st == "locked" else pd.plant_name
	var tag_strs: Array[String] = []
	for t in pd.tags:
		tag_strs.append("[%s]" % str(StatPipeline.TAG_NAMES.get(t, t)))
	_detail_tags.text = " ".join(tag_strs) if not tag_strs.is_empty() else "[常规]"

	var r_meta := StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
	var atk_str := ("产阳 %d/%.1fs" % [pd.sun_production, pd.sun_production_interval]) if pd.sun_production > 0 else ("伤害 %d/%.2fs" % [int(pd.attack_damage), pd.attack_cooldown] if pd.attack_damage > 0 else ("爆伤 %d" % int(pd.explosion_damage) if pd.explosion_damage > 0 else "辅助/承载"))
	AlmanacBookHelper.make_metric_grid(_right_bg, Vector2(18, 120), Vector2(_right_bg.size.x - 36.0, 96), [
		{"label": "阳光 / 军费", "value": "☀%d · %dG" % [pd.sun_cost, StarterShopService.get_plant_starter_price(pd)], "color": Color(0.62, 0.34, 0.02)},
		{"label": "品质 / 生命", "value": "%s · ♥%d" % [str(r_meta["label"]), int(pd.max_health)], "color": Color(0.16, 0.44, 0.16)},
		{"label": "种植冷却", "value": "%.1f 秒" % pd.cooldown_time, "color": AlmanacBookHelper.INK_PAPER},
		{"label": "核心效能", "value": atk_str, "color": Color(0.56, 0.20, 0.14)},
	])

	var txt := AlmanacNavBar.format_state_bbcode("plant", pid, "累计获取")
	if st != "locked":
		var t2 := PlantGrowthService.get_tier_trait(pid, 2)
		var t3 := PlantGrowthService.get_tier_trait(pid, 3)
		var t4 := PlantGrowthService.get_tier_trait(pid, 4)
		txt += "[color=#7A3F00]【基础能力】[/color]\n%s\n\n[color=#1B5E7A]【生态适应与天气交互】[/color]\n%s\n\n" % [pd.description, EcoAuraHelper.get_almanac_eco_summary(pid)]
		if not t2.is_empty():
			txt += "[color=#1A5894]【2阶特性 · %s】[/color]\n%s\n\n" % [str(t2["title"]), str(t2["desc"])]
		if not t3.is_empty():
			txt += "[color=#6A2696]【3阶特性 · %s】[/color]\n%s\n\n" % [str(t3["title"]), str(t3["desc"])]
		if not t4.is_empty():
			txt += "[color=#9A5200]【4阶特性 · %s】[/color]\n%s" % [str(t4["title"]), str(t4["desc"])]
		var s_clue := SecretSeedCatalog.get_almanac_clue(pid)
		if s_clue != "":
			txt += "\n\n[i][color=#7A5B32]%s[/color][/i]" % s_clue
	_detail_eco.text = txt
