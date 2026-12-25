extends CanvasLayer
class_name ItemAlmanacOverlay



const FILTERS: = [
	{"id": "all", "label": "全部"}, 
	{"id": "common", "label": "普通"}, 
	{"id": "rare", "label": "稀有"}, 
	{"id": "epic", "label": "史诗"}, 
	{"id": "legend", "label": "传奇"}, 
	{"id": "curse", "label": "诅咒"}, 
	{"id": "relic", "label": "圣物"}, 
	{"id": "unlocked", "label": "已解锁"}, 
	{"id": "locked", "label": ""}, 
]

const RARITY_LABELS: = {"common": "普通", "rare": "稀有", "epic": "史诗", "legend": "传奇"}
const RARITY_COLORS: = {
	"common": Color(0.86, 0.88, 0.86), 
	"rare": Color(0.46, 0.86, 1.0), 
	"epic": Color(0.88, 0.56, 1.0), 
	"legend": Color(1.0, 0.84, 0.3), 
}

var _filter_id: String = "all"
var _selected_id: String = ""
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _detail_icon: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_stats: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60, initial_filter: String = "all") -> ItemAlmanacOverlay:
	if parent == null: return null
	var ov: = ItemAlmanacOverlay.new()
	ov.layer = target_layer;ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._filter_id = initial_filter
	parent.add_child(ov)
	return ov


func _init() -> void :
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void :
	_build_ui()
	set_filter(_filter_id)
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void :
	_filter_id = fid
	for k in _filter_btns:
		var b: = _filter_btns[k] as Button
		b.modulate = Color(1.0, 0.94, 0.56) if str(k) == fid else Color(0.88, 0.9, 0.88)
	_refresh_grid()
	var ids: = get_filtered_ids()
	if not ids.is_empty():
		select_item(_selected_id if (_selected_id in ids) else ids[0])


func get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	if _filter_id != "relic":
		var matched: Array[ItemData] = []
		for it in DataRegistry.get_all_items():
			if it != null and _matches_filter(it):
				matched.append(it)
		var rank: = {"common": 0, "rare": 1, "epic": 2, "legend": 3}
		matched.sort_custom( func(a: ItemData, b: ItemData) -> bool:
			var ra: = int(rank.get(a.rarity, 0)); var rb: = int(rank.get(b.rarity, 0))
			if ra != rb: return ra < rb
			return a.item_id < b.item_id
		)
		for it in matched:
			out.append(it.item_id)
	out.append_array(ItemRelicAlmanacHelper.collect_filtered_relic_ids(_filter_id))
	return out


func _matches_filter(it: ItemData) -> bool:
	match _filter_id:
		"common", "rare", "epic": return not it.is_curse and it.rarity == _filter_id
		"legend": return not it.is_curse and it.rarity == "legend"
		"curse": return it.is_curse
		"relic": return false
		"unlocked": return UnlockService.is_item_unlocked(it.item_id)
		"locked": return not UnlockService.is_item_unlocked(it.item_id)
		_: return true


func select_relic(rid: String) -> void :
	select_item(rid)


func select_item(iid: String) -> void :
	_selected_id = iid
	for k in _card_btns:
		var b: = _card_btns[k] as Button
		var sel: = (str(k) == iid)
		var is_r: = ItemRelicAlmanacHelper.is_relic_id(str(k))
		var base_bd: = Color(0.76, 0.52, 0.16, 0.9) if is_r else Color(0.46, 0.34, 0.16, 0.85)
		var sb: = VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.1, 0.98) if sel else Color(0.14, 0.1, 0.06, 0.92), Color(0.98, 0.84, 0.3, 1.0) if sel else base_bd)
		sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(iid)


func _build_ui() -> void :
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78);add_child(dim)
	var win: = Panel.new();win.position = Vector2(96, 48);win.size = Vector2(1088, 624)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	var all_items: = DataRegistry.get_all_items()
	var unl: = ItemRelicAlmanacHelper.count_unlocked_relics()
	for it in all_items:
		if it != null and UnlockService.is_item_unlocked(it.item_id): unl += 1
	var tot: = all_items.size() + TowerActConfig.BOSS_RELICS.size()
	AlmanacNavBar.attach(win, self, "item", "res://assets/ui/icon_shop.png", "饰品与圣物 · %d/%d" % [unl, tot])

	var fbar: = HBoxContainer.new();fbar.position = Vector2(22, 54);fbar.size = Vector2(560, 34)
	fbar.add_theme_constant_override("separation", 4);win.add_child(fbar)
	for f in FILTERS:
		var fid: = str(f["id"])
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(44 if fid == "locked" else (66 if fid == "unlocked" else 54), 32)
		if fid == "locked":
			UiLockIconHelper.apply_button_lock_icon(btn, 18, "筛选未解锁")
		else:
			btn.text = str(f["label"]);btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 14, 16))
		VisualAssets.apply_stone_button_style(btn)
		UiLockIconHelper.tighten_button_margins(btn, 6, 4)
		btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);set_filter(fid))
		fbar.add_child(btn);_filter_btns[fid] = btn

	var left_bg: = Panel.new();left_bg.position = Vector2(20, 96);left_bg.size = Vector2(560, 502)
	left_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.1, 0.08, 0.04, 0.92), Color(0.45, 0.34, 0.16, 0.9)))
	win.add_child(left_bg)
	var scroll: = ScrollContainer.new();scroll.position = Vector2(10, 10);scroll.size = Vector2(540, 482)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED;left_bg.add_child(scroll)
	_grid = GridContainer.new();_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8);_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	var right_bg: = Panel.new();right_bg.position = Vector2(596, 54);right_bg.size = Vector2(472, 544)
	right_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.95), Color(0.6, 0.45, 0.2, 0.95)))
	win.add_child(right_bg)
	_detail_icon = TextureRect.new();_detail_icon.position = Vector2(20, 18);_detail_icon.size = Vector2(88, 88)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_icon)
	_detail_name = _make_lbl(right_bg, Vector2(120, 18), Vector2(332, 34), 22, Color(1.0, 0.92, 0.42), true)
	_detail_tags = _make_lbl(right_bg, Vector2(120, 54), Vector2(332, 44), 13, Color(0.58, 0.9, 1.0), false)
	_detail_stats = _make_lbl(right_bg, Vector2(20, 110), Vector2(432, 50), 13, Color(0.92, 0.92, 0.86), false)
	_detail_tags.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body = RichTextLabel.new();_detail_body.position = Vector2(20, 170);_detail_body.size = Vector2(432, 356)
	_detail_body.bbcode_enabled = true;FontStyles.apply_richtext(_detail_body, 16, 17)
	_detail_body.add_theme_color_override("default_color", Color(0.95, 0.93, 0.86));right_bg.add_child(_detail_body)


func _refresh_grid() -> void :
	for c in _grid.get_children(): c.queue_free()
	_card_btns.clear()
	for iid in get_filtered_ids():
		if ItemRelicAlmanacHelper.is_relic_id(iid):
			var rb: = ItemRelicAlmanacHelper.make_relic_card_btn(iid, select_item)
			_grid.add_child(rb);_card_btns[iid] = rb
			continue
		var it: = DataRegistry.get_item(iid)
		if it == null: continue
		var st: = UnlockService.get_entry_state("item", iid)
		var btn: = Button.new();btn.custom_minimum_size = Vector2(98, 108);btn.flat = false
		btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);select_item(iid))
		var tex: = TextureRect.new();tex.position = Vector2(17, 10);tex.size = Vector2(64, 64)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_texture(it.icon_path);tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tex)
		AlmanacNavBar.apply_state_badge(btn, tex, st)
		var lbl: = Label.new();lbl.position = Vector2(3, 78);lbl.size = Vector2(92, 26)
		lbl.text = "???" if st == "locked" else it.item_name
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 16));lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(0.68, 0.66, 0.62) if st == "locked" else (Color(0.84, 0.42, 1.0) if it.is_curse else (RARITY_COLORS.get(it.rarity, Color.WHITE) as Color)))
		btn.add_child(lbl)
		_grid.add_child(btn);_card_btns[iid] = btn


func _render_detail(iid: String) -> void :
	if ItemRelicAlmanacHelper.is_relic_id(iid):
		ItemRelicAlmanacHelper.render_relic_detail(iid, _detail_icon, _detail_name, _detail_tags, _detail_stats, _detail_body)
		return
	var it: = DataRegistry.get_item(iid)
	if it == null: return
	var st: = UnlockService.get_entry_state("item", iid)
	_detail_icon.texture = VisualAssets.get_texture(it.icon_path)
	_detail_icon.self_modulate = Color(0.1, 0.1, 0.12, 0.92) if st == "locked" else Color.WHITE
	UiLockIconHelper.set_node_lock_icon(_detail_icon, st == "locked", Vector2(26, 26), 36.0)
	_detail_name.text = "???" if st == "locked" else it.item_name
	var r_lbl: = str(RARITY_LABELS.get(it.rarity, it.rarity))
	var tag_strs: Array[String] = []
	for t in it.synergy_tags: tag_strs.append(str(StatPipeline.TAG_NAMES.get(t, t)))
	_detail_tags.text = "[%s]  %s" % ["诅咒" if it.is_curse else r_lbl, " ".join(tag_strs) if not tag_strs.is_empty() else ("黑市 / Boss" if it.is_curse else "通用")]
	_detail_stats.text = "净化 %dG" % BossCurseService.SHOP_PURIFY_COST if it.is_curse else ("事件限定" if EndingRouteService.is_ending_item(it) else (("售价 %dG  槽+%d" % [it.price, it.slot_bonus]) if it.slot_bonus > 0 else ("售价 %dG" % it.price)))
	var body: = AlmanacNavBar.format_state_bbcode("item", iid, "累计购入/拾取")
	if st != "locked":
		body += "[color=#8CE8FF]【饰品效果】[/color]\n%s\n\n" % it.description
		if not it.stat_mods.is_empty():
			var mods: Array[String] = []
			for mk in it.stat_mods: mods.append("%s: %s" % [str(mk), str(it.stat_mods[mk])])
			body += "[color=#A8F0A8]【属性词条】[/color]\n%s" % " / ".join(mods)
	_detail_body.text = body


func _make_lbl(parent: Node, pos: Vector2, sz: Vector2, fsz: int, col: Color, is_title: bool) -> Label:
	var l: = Label.new();l.position = pos;l.size = sz
	l.add_theme_font_size_override("font_size", FontStyles.sz(fsz, 15, maxi(18, fsz + 3)));l.add_theme_color_override("font_color", col)
	if is_title: FontStyles.apply_title(l)
	else: FontStyles.apply_body(l)
	parent.add_child(l)
	return l
