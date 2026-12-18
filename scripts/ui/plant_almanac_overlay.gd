extends CanvasLayer
class_name PlantAlmanacOverlay

## 植物生态图鉴浮层：分类筛选、卡片网格展示、基础属性/生态适应性/3阶4阶进化特性详览

const FILTERS := [
	{"id": "all", "label": "全部"},
	{"id": "attacker", "label": "攻击"},
	{"id": "producer", "label": "产阳"},
	{"id": "defender", "label": "防御"},
	{"id": "bomber", "label": "爆破"},
	{"id": "eco", "label": "生态/承载"},
]

var _filter_id: String = "all"
var _selected_id: String = "lily_pad"
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _title_lbl: Label = null
var _detail_portrait: TextureRect = null
var _detail_card: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_stats: Label = null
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void:
	_filter_id = fid
	for k in _filter_btns:
		var b: Button = _filter_btns[k]
		b.modulate = Color(1.0, 0.94, 0.56) if k == fid else Color(0.88, 0.90, 0.88)
	_refresh_grid()
	var ids := _get_filtered_ids()
	if not ids.is_empty() and not (_selected_id in ids):
		select_plant(ids[0])


func select_plant(pid: String) -> void:
	_selected_id = pid
	for k in _card_btns:
		var b: Button = _card_btns[k]
		var sel: bool = (k == pid)
		var sb := VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.10, 0.98) if sel else Color(0.14, 0.10, 0.06, 0.92), Color(0.98, 0.84, 0.30, 1.0) if sel else Color(0.46, 0.34, 0.16, 0.85))
		sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(pid)


func _build_ui() -> void:
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78); add_child(dim)
	var win := Panel.new(); win.position = Vector2(96, 48); win.size = Vector2(1088, 624)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	_title_lbl = Label.new(); _title_lbl.position = Vector2(22, 14); _title_lbl.size = Vector2(460, 34)
	_title_lbl.text = "📖 植物图鉴 · 生态档案（共 %d 株）" % DataRegistry.get_all_plant_ids().size()
	_title_lbl.add_theme_font_size_override("font_size", 22)
	FontStyles.apply_title(_title_lbl)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45)); win.add_child(_title_lbl)

	var zombie_btn := Button.new(); zombie_btn.position = Vector2(656, 12); zombie_btn.size = Vector2(140, 36)
	zombie_btn.text = "🧟 僵尸图鉴"; zombie_btn.add_theme_font_size_override("font_size", 14)
	VisualAssets.apply_stone_button_style(zombie_btn)
	zombie_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		ZombieAlmanacOverlay.open(get_parent(), layer)
		queue_free()
	)
	win.add_child(zombie_btn)

	var guide_btn := Button.new(); guide_btn.position = Vector2(804, 12); guide_btn.size = Vector2(138, 36)
	guide_btn.text = "❓ 玩法速查"; guide_btn.add_theme_font_size_override("font_size", 14)
	VisualAssets.apply_stone_button_style(guide_btn)
	guide_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); CoreGuideOverlay.open(get_parent(), maxi(layer + 2, 122)))
	win.add_child(guide_btn)

	var close_btn := Button.new(); close_btn.position = Vector2(950, 12); close_btn.size = Vector2(118, 36)
	close_btn.text = "关闭 [ESC]"; VisualAssets.apply_stone_button_style(close_btn)
	close_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); queue_free())
	win.add_child(close_btn)

	var fbar := HBoxContainer.new(); fbar.position = Vector2(22, 54); fbar.size = Vector2(560, 34)
	fbar.add_theme_constant_override("separation", 8); win.add_child(fbar)
	for f in FILTERS:
		var fid := str(f["id"])
		var btn := Button.new(); btn.custom_minimum_size = Vector2(84, 32)
		btn.text = str(f["label"]); btn.add_theme_font_size_override("font_size", 14)
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn); _filter_btns[fid] = btn

	var left_bg := Panel.new(); left_bg.position = Vector2(20, 96); left_bg.size = Vector2(560, 506)
	left_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.10, 0.08, 0.04, 0.92), Color(0.45, 0.34, 0.16, 0.9)))
	win.add_child(left_bg)
	var scroll := ScrollContainer.new(); scroll.position = Vector2(10, 10); scroll.size = Vector2(540, 486)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; left_bg.add_child(scroll)
	_grid = GridContainer.new(); _grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8); _grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	var right_bg := Panel.new(); right_bg.position = Vector2(596, 54); right_bg.size = Vector2(472, 548)
	right_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.95), Color(0.60, 0.45, 0.20, 0.95)))
	win.add_child(right_bg)
	_detail_portrait = TextureRect.new(); _detail_portrait.position = Vector2(18, 16); _detail_portrait.size = Vector2(88, 88)
	_detail_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_portrait)
	_detail_card = TextureRect.new(); _detail_card.position = Vector2(368, 14); _detail_card.size = Vector2(86, 120)
	_detail_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _detail_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_card)
	_detail_name = Label.new(); _detail_name.position = Vector2(118, 16); _detail_name.size = Vector2(244, 34)
	_detail_name.add_theme_font_size_override("font_size", 22); _detail_name.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	FontStyles.apply_title(_detail_name)
	right_bg.add_child(_detail_name)
	_detail_tags = Label.new(); _detail_tags.position = Vector2(118, 50); _detail_tags.size = Vector2(244, 24)
	_detail_tags.add_theme_font_size_override("font_size", 13); _detail_tags.add_theme_color_override("font_color", Color(0.65, 0.94, 0.72))
	FontStyles.apply_body(_detail_tags)
	right_bg.add_child(_detail_tags)
	_detail_stats = Label.new(); _detail_stats.position = Vector2(118, 78); _detail_stats.size = Vector2(244, 56)
	_detail_stats.add_theme_font_size_override("font_size", 13); _detail_stats.add_theme_color_override("font_color", Color(0.92, 0.92, 0.86))
	FontStyles.apply_body(_detail_stats)
	right_bg.add_child(_detail_stats)
	_detail_eco = RichTextLabel.new(); _detail_eco.position = Vector2(18, 146); _detail_eco.size = Vector2(436, 386)
	_detail_eco.bbcode_enabled = true; FontStyles.apply_richtext(_detail_eco, 14, 15)
	_detail_eco.add_theme_color_override("default_color", Color(0.95, 0.93, 0.86)); right_bg.add_child(_detail_eco)


func _get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	for pid in BrainTraitCatalog.PLANT_POOL_ORDER:
		var pd := DataRegistry.get_plant(pid)
		if pd == null:
			continue
		if _matches_filter(pd):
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
		"eco": return pd.plant_type == "carrier" or ("aquatic" in pd.tags) or ("support" in pd.tags) or ("carrier" in pd.tags) or pd.plant_id in ["torchwood", "snow_pea", "ice_shroom"]
		"all": return true
		_: return pd.plant_type == _filter_id


func _refresh_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_card_btns.clear()
	for pid in _get_filtered_ids():
		var pd := DataRegistry.get_plant(pid)
		if pd == null: continue
		var btn := Button.new(); btn.custom_minimum_size = Vector2(98, 118); btn.flat = false
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_plant(pid))
		var tex := TextureRect.new(); tex.position = Vector2(14, 6); tex.size = Vector2(70, 82)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_plant_card_texture(pid); tex.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(tex)
		var lbl := Label.new(); lbl.position = Vector2(2, 92); lbl.size = Vector2(94, 22)
		lbl.text = "%s %d☀" % [pd.plant_name, pd.sun_cost]; lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(lbl)
		_grid.add_child(btn); _card_btns[pid] = btn


func _render_detail(pid: String) -> void:
	var pd := DataRegistry.get_plant(pid)
	if pd == null: return
	_detail_portrait.texture = VisualAssets.get_plant_portrait(pid)
	_detail_card.texture = VisualAssets.get_plant_card_texture(pid)
	_detail_name.text = pd.plant_name
	var tag_strs: Array[String] = []
	for t in pd.tags:
		tag_strs.append("[%s]" % str(StatPipeline.TAG_NAMES.get(t, t)))
	_detail_tags.text = " ".join(tag_strs) if not tag_strs.is_empty() else "[常规]"
	var r_meta := StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
	var atk_str := ("产阳:%d/%.1fs" % [pd.sun_production, pd.sun_production_interval]) if pd.sun_production > 0 else ("伤:%d / %.2fs" % [int(pd.attack_damage), pd.attack_cooldown] if pd.attack_damage > 0 else ("爆伤:%d" % int(pd.explosion_damage) if pd.explosion_damage > 0 else "辅助/承载"))
	_detail_stats.text = "%s · 💰%dG | 消耗:%d☀ · 血:%d · 冷:%.1fs\n%s" % [str(r_meta["label"]), StarterShopService.get_plant_starter_price(pd), pd.sun_cost, int(pd.max_health), pd.cooldown_time, atk_str]
	var t3 := PlantGrowthService.get_tier_trait(pid, 3)
	var t4 := PlantGrowthService.get_tier_trait(pid, 4)
	var txt := "[color=#FFE484]【基础能力】[/color]\n%s\n\n[color=#8CE8FF]【生态适应与天气交互】[/color]\n%s\n\n" % [pd.description, EcoAuraHelper.get_almanac_eco_summary(pid)]
	if not t3.is_empty(): txt += "[color=#D88CFF]【3阶特性 · %s】[/color]\n%s\n\n" % [str(t3["title"]), str(t3["desc"])]
	if not t4.is_empty(): txt += "[color=#FFD24A]【4阶特性 · %s】[/color]\n%s" % [str(t4["title"]), str(t4["desc"])]
	_detail_eco.text = txt
