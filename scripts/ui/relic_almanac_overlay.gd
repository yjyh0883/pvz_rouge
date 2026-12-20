extends CanvasLayer
class_name RelicAlmanacOverlay

## Boss 圣物图鉴浮层（17 件）：常规 / 流派核心 / 代价型圣物分类展示与解锁进度

const FILTERS := [
	{"id": "all", "label": "全部"},
	{"id": "general", "label": "通用"},
	{"id": "archetype", "label": "流派核心"},
	{"id": "drawback", "label": "代价型"},
	{"id": "locked", "label": "未解锁"},
]

var _filter_id: String = "all"
var _selected_id: String = ""
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _detail_icon: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60) -> RelicAlmanacOverlay:
	if parent == null: return null
	var ov := RelicAlmanacOverlay.new()
	ov.layer = target_layer; ov.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(ov)
	return ov


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	set_filter("all")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void:
	_filter_id = fid
	for k in _filter_btns:
		var b := _filter_btns[k] as Button
		b.modulate = Color(1.0, 0.94, 0.56) if str(k) == fid else Color(0.88, 0.90, 0.88)
	_refresh_grid()
	var ids := get_filtered_ids()
	if not ids.is_empty():
		select_relic(_selected_id if (_selected_id in ids) else ids[0])


func _get_relic_cat(relic: Dictionary) -> String:
	if str(relic.get("category", "")) == "drawback": return "drawback"
	if BossRelicChoiceService.ROUTES.has(str(relic.get("id", ""))): return "archetype"
	return "general"


func get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	for rv in TowerActConfig.BOSS_RELICS:
		var r := rv as Dictionary
		var rid := str(r.get("id", ""))
		var cat := _get_relic_cat(r)
		var ok := (_filter_id == "all") or (_filter_id == "locked" and not UnlockService.is_relic_unlocked(rid)) or (_filter_id == cat)
		if ok: out.append(rid)
	return out


func select_relic(rid: String) -> void:
	_selected_id = rid
	for k in _card_btns:
		var b := _card_btns[k] as Button
		var sel := (str(k) == rid)
		var sb := VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.10, 0.98) if sel else Color(0.14, 0.10, 0.06, 0.92), Color(0.98, 0.84, 0.30, 1.0) if sel else Color(0.46, 0.34, 0.16, 0.85))
		sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(rid)


func _build_ui() -> void:
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78); add_child(dim)
	var win := Panel.new(); win.position = Vector2(96, 48); win.size = Vector2(1088, 624)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	var unl := 0
	for rv in TowerActConfig.BOSS_RELICS:
		if UnlockService.is_relic_unlocked(str((rv as Dictionary).get("id", ""))): unl += 1
	AlmanacNavBar.attach(win, self, "relic", "res://assets/ui/icon_trophy.png", "圣物图鉴 · %d/%d" % [unl, TowerActConfig.BOSS_RELICS.size()])

	var fbar := HBoxContainer.new(); fbar.position = Vector2(22, 54); fbar.size = Vector2(560, 34)
	fbar.add_theme_constant_override("separation", 6); win.add_child(fbar)
	for f in FILTERS:
		var fid := str(f["id"])
		var btn := Button.new(); btn.custom_minimum_size = Vector2(92, 32)
		btn.text = str(f["label"]); btn.add_theme_font_size_override("font_size", 13)
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn); _filter_btns[fid] = btn

	var left_bg := Panel.new(); left_bg.position = Vector2(20, 96); left_bg.size = Vector2(560, 502)
	left_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.10, 0.08, 0.04, 0.92), Color(0.45, 0.34, 0.16, 0.9)))
	win.add_child(left_bg)
	var scroll := ScrollContainer.new(); scroll.position = Vector2(10, 10); scroll.size = Vector2(540, 482)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; left_bg.add_child(scroll)
	_grid = GridContainer.new(); _grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10); _grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	var right_bg := Panel.new(); right_bg.position = Vector2(596, 54); right_bg.size = Vector2(472, 544)
	right_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.95), Color(0.60, 0.45, 0.20, 0.95)))
	win.add_child(right_bg)
	_detail_icon = TextureRect.new(); _detail_icon.position = Vector2(20, 18); _detail_icon.size = Vector2(88, 88)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_icon)
	_detail_name = Label.new(); _detail_name.position = Vector2(120, 22); _detail_name.size = Vector2(332, 34)
	_detail_name.add_theme_font_size_override("font_size", 22); _detail_name.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	FontStyles.apply_title(_detail_name); right_bg.add_child(_detail_name)
	_detail_tags = Label.new(); _detail_tags.position = Vector2(120, 62); _detail_tags.size = Vector2(332, 26)
	_detail_tags.add_theme_font_size_override("font_size", 13); _detail_tags.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42))
	FontStyles.apply_body(_detail_tags); right_bg.add_child(_detail_tags)
	_detail_body = RichTextLabel.new(); _detail_body.position = Vector2(20, 134); _detail_body.size = Vector2(432, 392)
	_detail_body.bbcode_enabled = true; FontStyles.apply_richtext(_detail_body, 14, 15)
	_detail_body.add_theme_color_override("default_color", Color(0.95, 0.93, 0.86)); right_bg.add_child(_detail_body)


func _refresh_grid() -> void:
	for c in _grid.get_children(): c.queue_free()
	_card_btns.clear()
	for rid in get_filtered_ids():
		var r := TowerActConfig.get_boss_relic(rid)
		if r.is_empty(): continue
		var st := UnlockService.get_entry_state("relic", rid)
		var cat := _get_relic_cat(r)
		var btn := Button.new(); btn.custom_minimum_size = Vector2(122, 114); btn.flat = false
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_relic(rid))
		var tex := TextureRect.new(); tex.position = Vector2(29, 10); tex.size = Vector2(64, 64)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_texture(str(r.get("icon_path", "res://assets/ui/icon_trophy.png")))
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(tex)
		AlmanacNavBar.apply_state_badge(btn, tex, st)
		var lbl := Label.new(); lbl.position = Vector2(4, 80); lbl.size = Vector2(114, 28)
		lbl.text = "???" if st == "locked" else str(r.get("name", rid))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(0.68, 0.66, 0.62) if st == "locked" else (Color(1.0, 0.56, 0.42) if cat == "drawback" else (r.get("accent", Color(1.0, 0.88, 0.40)) as Color)))
		btn.add_child(lbl)
		_grid.add_child(btn); _card_btns[rid] = btn


func _render_detail(rid: String) -> void:
	var r := TowerActConfig.get_boss_relic(rid)
	if r.is_empty(): return
	var st := UnlockService.get_entry_state("relic", rid)
	var cat := _get_relic_cat(r)
	var cat_lbl := "代价型圣物" if cat == "drawback" else ("流派核心圣物" if cat == "archetype" else "通用传奇圣物")
	_detail_icon.texture = VisualAssets.get_texture(str(r.get("icon_path", "res://assets/ui/icon_trophy.png")))
	_detail_icon.modulate = Color(0.10, 0.10, 0.12, 0.92) if st == "locked" else Color.WHITE
	_detail_name.text = "未解锁圣物" if st == "locked" else str(r.get("name", rid))
	_detail_tags.text = "[%s]  ·  Boss 战后三选一获取" % cat_lbl
	var body := AlmanacNavBar.format_state_bbcode("relic", rid, "累计持有")
	if st == "locked":
		body += "[color=#C8C8C0]达成上述解锁条件后，此圣物将加入幕末 Boss 圣物池。[/color]"
	else:
		body += "[color=#8CE8FF]【圣物效果】[/color]\n%s\n\n" % str(r.get("desc", ""))
		if cat == "drawback":
			body += "[color=#FF9078]【高风险警示】[/color]\n代价型圣物收益极强但会永久改变本局规则，搭配得当可显著提高上限！"
	_detail_body.text = body
