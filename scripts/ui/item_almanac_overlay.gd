extends CanvasLayer
class_name ItemAlmanacOverlay

## 饰品与圣物图鉴（品质亮底格 + 羊皮纸详情 + 翻译红绿词条，绝不暴露内部英文键名）

const FILTERS := [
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

const RARITY_LABELS := {"common": "普通", "rare": "稀有", "epic": "史诗", "legend": "传奇"}
const RARITY_TEXT_COLORS := {
	"common": Color(0.96, 0.95, 0.88),
	"rare": Color(0.68, 0.90, 1.0),
	"epic": Color(0.92, 0.72, 1.0),
	"legend": Color(1.0, 0.88, 0.42),
}

var _filter_id: String = "all"
var _selected_id: String = ""
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _scroll: ScrollContainer = null
var _card_btns: Dictionary = {}
var _icon_bg: Panel = null
var _detail_icon: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _price_lbl: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60, initial_filter: String = "all") -> ItemAlmanacOverlay:
	if parent == null:
		return null
	var ov := ItemAlmanacOverlay.new()
	ov.layer = target_layer
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._filter_id = initial_filter
	parent.add_child(ov)
	return ov


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	set_filter(_filter_id)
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
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void:
	var locked_cnt := _count_locked_entries()
	if fid == "locked" and locked_cnt <= 0:
		return
	_filter_id = fid
	for k: Variant in _filter_btns:
		var fk := str(k)
		var b := _filter_btns[k] as Button
		if fk == "locked":
			AlmanacStyleHelper.setup_locked_filter_btn(b, locked_cnt, fk == fid)
		else:
			AlmanacStyleHelper.apply_filter_btn_style(b, fk == fid, false)
	_refresh_grid()
	var ids := get_filtered_ids()
	if not ids.is_empty():
		select_item(_selected_id if (_selected_id in ids) else ids[0])


func _count_locked_entries() -> int:
	var cnt := TowerActConfig.BOSS_RELICS.size() - ItemRelicAlmanacHelper.count_unlocked_relics()
	for it in DataRegistry.get_all_items():
		if it != null and not UnlockService.is_item_unlocked(it.item_id):
			cnt += 1
	return maxi(0, cnt)


func get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	if _filter_id != "relic":
		var matched: Array[ItemData] = []
		for it in DataRegistry.get_all_items():
			if it != null and _matches_filter(it):
				matched.append(it)
		var rank := {"common": 0, "rare": 1, "epic": 2, "legend": 3}
		matched.sort_custom(func(a: ItemData, b: ItemData) -> bool:
			var ra := int(rank.get(a.rarity, 0)); var rb := int(rank.get(b.rarity, 0))
			if ra != rb:
				return ra < rb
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


func select_relic(rid: String) -> void:
	select_item(rid)


func select_item(iid: String) -> void:
	_selected_id = iid
	for k: Variant in _card_btns:
		var b := _card_btns[k] as Button
		var sel := (str(k) == iid)
		var is_r := ItemRelicAlmanacHelper.is_relic_id(str(k))
		var bd := Color(0.76, 0.52, 0.16, 0.92) if is_r else Color(0.56, 0.42, 0.20, 0.90)
		var sb := AlmanacBookHelper.make_card_box_style(sel, Color(0.38, 0.28, 0.12, 0.98) if sel else Color(0.27, 0.18, 0.09, 0.96), bd)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(iid)


func _build_ui() -> void:
	var shell := AlmanacBookHelper.build_book_shell(self, 0.42)
	var win := shell["win"] as Panel
	_scroll = shell["scroll"] as ScrollContainer
	var right_bg := shell["right_bg"] as Panel
	var fbar_rect := shell["fbar_rect"] as Rect2
	AlmanacNavBar.attach(win, self, "item", "res://assets/ui/icon_shop.png", "郊区图鉴")

	var fbar := HBoxContainer.new()
	fbar.position = fbar_rect.position
	fbar.size = fbar_rect.size
	fbar.add_theme_constant_override("separation", 4)
	win.add_child(fbar)
	for f_v: Variant in FILTERS:
		var f := f_v as Dictionary
		var fid := str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(44.0 if fid == "locked" else (78.0 if fid == "unlocked" else 62.0), fbar_rect.size.y)
		if fid == "locked":
			UiLockIconHelper.apply_button_lock_icon(btn, 20, "")
		else:
			btn.text = str(f["label"])
			btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19))
		UiLockIconHelper.tighten_button_margins(btn, 5, 3)
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn)
		_filter_btns[fid] = btn

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)

	var rw := right_bg.size.x
	_icon_bg = AlmanacBookHelper.make_backdrop_panel(right_bg, Vector2(18, 18), Vector2(104, 104), Color(0.89, 0.87, 0.80), Color(0.58, 0.54, 0.45), 10)
	_detail_icon = TextureRect.new()
	_detail_icon.position = Vector2(26, 26); _detail_icon.size = Vector2(88, 88)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_icon)

	var price_pill := AlmanacBookHelper.make_price_pill(right_bg, Vector2(rw - 118.0, 18.0), "售价 0G")
	_price_lbl = price_pill.get_child(0) as Label

	_detail_name = AlmanacBookHelper.make_paper_lbl(right_bg, Vector2(134, 18), Vector2(rw - 258.0, 38), "", 24, AlmanacBookHelper.INK_PAPER, true)
	_detail_tags = AlmanacBookHelper.make_paper_lbl(right_bg, Vector2(134, 62), Vector2(rw - 152.0, 56), "", 14, Color(0.18, 0.40, 0.56), false, true)
	var sep := ColorRect.new()
	sep.position = Vector2(18, 134); sep.size = Vector2(rw - 36.0, 2.0); sep.color = AlmanacBookHelper.PAPER_CARD_BD
	right_bg.add_child(sep)
	_detail_body = AlmanacBookHelper.make_paper_richtext(right_bg, Vector2(18, 146), Vector2(rw - 36.0, right_bg.size.y - 162.0), 16, 17)


func _refresh_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_card_btns.clear()
	var mob := PlatformProfile.is_mobile()
	var gm := AlmanacLayoutHelper.compute_grid_metrics(_scroll.size.x, mob, 134.0, 120.0, 8.0, 124.0)
	_grid.columns = int(gm["cols"])
	var cw := float(gm["card_w"])
	var ch := float(gm["card_h"])
	var art_h := maxf(60.0, ch - (48.0 if mob else 40.0))
	for iid in get_filtered_ids():
		if ItemRelicAlmanacHelper.is_relic_id(iid):
			var rb := ItemRelicAlmanacHelper.make_relic_card_btn(iid, select_item, cw, ch)
			_grid.add_child(rb)
			_card_btns[iid] = rb
			continue
		var it := DataRegistry.get_item(iid)
		if it == null:
			continue
		var st := UnlockService.get_entry_state("item", iid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(cw, ch)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_item(iid))
		var pal := ItemRelicAlmanacHelper.get_backdrop("curse" if it.is_curse else it.rarity)
		AlmanacBookHelper.make_backdrop_panel(btn, Vector2(8, 7), Vector2(cw - 16.0, art_h), pal["bg"] as Color, pal["bd"] as Color, 8)
		var tex := TextureRect.new()
		tex.position = Vector2(16, 10)
		tex.size = Vector2(cw - 32.0, art_h - 6.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_texture(it.icon_path)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tex)
		AlmanacNavBar.apply_state_badge(btn, tex, st)
		var lbl := Label.new()
		lbl.position = Vector2(4, 9.0 + art_h)
		lbl.size = Vector2(cw - 8.0, ch - art_h - 12.0)
		lbl.text = "???" if st == "locked" else it.item_name
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19) if mob else FontStyles.sz(13, 14, 16))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.max_lines_visible = 2
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(0.80, 0.80, 0.78) if st == "locked" else (Color(1.0, 0.66, 0.72) if it.is_curse else (RARITY_TEXT_COLORS.get(it.rarity, Color.WHITE) as Color)))
		FontStyles.apply_body(lbl)
		btn.add_child(lbl)
		_grid.add_child(btn)
		_card_btns[iid] = btn


func _render_detail(iid: String) -> void:
	if ItemRelicAlmanacHelper.is_relic_id(iid):
		ItemRelicAlmanacHelper.render_relic_detail(iid, _detail_icon, _detail_name, _detail_tags, _price_lbl, _detail_body, _icon_bg)
		return
	var it := DataRegistry.get_item(iid)
	if it == null:
		return
	var st := UnlockService.get_entry_state("item", iid)
	var pal := ItemRelicAlmanacHelper.get_backdrop("curse" if it.is_curse else it.rarity)
	_icon_bg.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(pal["bg"] as Color, pal["bd"] as Color, 2, 10))
	_detail_icon.texture = VisualAssets.get_texture(it.icon_path)
	_detail_icon.self_modulate = Color(0.32, 0.34, 0.38, 0.90) if st == "locked" else Color.WHITE
	UiLockIconHelper.set_node_lock_icon(_detail_icon, st == "locked", Vector2(26, 26), 34.0)
	_detail_name.text = "???" if st == "locked" else it.item_name
	var r_lbl := str(RARITY_LABELS.get(it.rarity, it.rarity))
	var tag_strs: Array[String] = []
	for t in it.synergy_tags:
		tag_strs.append(str(StatPipeline.TAG_NAMES.get(t, t)))
	_detail_tags.text = "[%s]  %s" % ["诅咒" if it.is_curse else r_lbl, " ".join(tag_strs) if not tag_strs.is_empty() else ("黑市 / Boss" if it.is_curse else "通用")]
	_price_lbl.text = "净化 %dG" % BossCurseService.SHOP_PURIFY_COST if it.is_curse else ("事件限定" if EndingRouteService.is_ending_item(it) else (("售价 %dG" % it.price) if it.slot_bonus <= 0 else ("%dG / 槽+%d" % [it.price, it.slot_bonus])))

	var body := AlmanacNavBar.format_state_bbcode("item", iid, "累计购入/拾取")
	if st != "locked":
		body += "[color=#1B5E7A]【饰品效果】[/color]\n%s\n\n" % it.description
		var mods_bb := ItemRelicAlmanacHelper.format_translated_stat_mods(it.stat_mods)
		if mods_bb != "":
			body += "[color=#7A3F00]【属性加成】[/color]\n%s" % mods_bb
	_detail_body.text = body
