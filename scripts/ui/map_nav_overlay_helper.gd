extends RefCounted
class_name MapNavOverlayHelper

## 远征路线图边缘渐隐提示、条件式导航胶囊与单入口可折叠节点筛选助手

const OVERLAY_NAME: String = "MapNavOverlay"
const FADE_W: float = 26.0
const FILTER_ITEMS: Array[Dictionary] = [
	{"type": MapNode.NodeType.SHOP, "label": "商店"},
	{"type": MapNode.NodeType.REST, "label": "营地"},
	{"type": MapNode.NodeType.ELITE, "label": "精英"},
	{"type": MapNode.NodeType.EVENT, "label": "奇遇"},
	{"type": MapNode.NodeType.TREASURE, "label": "宝箱"},
	{"type": -1, "label": "全部"},
]


static func ensure_overlay(
	lsel: LevelSelectUI,
	on_jump_current: Callable,
	on_jump_boss: Callable,
	on_filter_selected: Callable
) -> Control:
	if lsel == null or lsel.map_frame == null:
		return null
	var existing: Control = lsel.map_frame.get_node_or_null(OVERLAY_NAME) as Control
	if existing != null:
		return existing

	var ov: Control = Control.new()
	ov.name = OVERLAY_NAME
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.z_index = 15

	var lf: TextureRect = _make_fade("LeftEdgeFade", true)
	var rf: TextureRect = _make_fade("RightEdgeFade", false)
	ov.add_child(lf)
	ov.add_child(rf)

	var jump_cur: Button = _make_pill_btn("JumpCurBtn", "← 当前位置")
	jump_cur.visible = false
	jump_cur.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if on_jump_current.is_valid(): on_jump_current.call()
	)
	ov.add_child(jump_cur)

	var jump_boss: Button = _make_pill_btn("JumpBossBtn", "首领 →")
	jump_boss.visible = false
	jump_boss.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if on_jump_boss.is_valid(): on_jump_boss.call()
	)
	ov.add_child(jump_boss)

	var filter_btn: Button = _make_pill_btn("FilterToggleBtn", "筛选 ▾")
	filter_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if lsel.active_filter_type != -1:
			close_filter_popover(lsel)
			if on_filter_selected.is_valid(): on_filter_selected.call(-1)
		else:
			var pop: Control = ov.get_node_or_null("MapFilterPopover") as Control
			if pop != null:
				pop.visible = not pop.visible
	)
	ov.add_child(filter_btn)

	var pop: PanelContainer = PanelContainer.new()
	pop.name = "MapFilterPopover"
	pop.visible = false
	pop.z_index = 25
	pop.mouse_filter = Control.MOUSE_FILTER_STOP
	var psb: StyleBoxFlat = Pvz1UiStyle.make_wood_well(Color(0.18, 0.12, 0.07, 0.98), Color(0.84, 0.66, 0.28, 0.95), 8)
	psb.content_margin_left = 10.0; psb.content_margin_right = 10.0
	psb.content_margin_top = 8.0; psb.content_margin_bottom = 8.0
	pop.add_theme_stylebox_override("panel", psb)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for item: Dictionary in FILTER_ITEMS:
		var ft: int = int(item["type"])
		var b: Button = Button.new()
		b.name = "FilterOpt_%d" % ft
		b.text = str(item["label"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(74.0, 40.0)
		b.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		VisualAssets.apply_small_button_style(b)
		b.pressed.connect(func() -> void:
			Sfx.play("ui_click", 0.04)
			pop.visible = false
			if on_filter_selected.is_valid(): on_filter_selected.call(ft)
		)
		grid.add_child(b)
	pop.add_child(grid)
	ov.add_child(pop)

	lsel.map_frame.add_child(ov)
	return ov


static func sync_overlay(lsel: LevelSelectUI) -> void:
	if lsel == null or lsel.map_frame == null:
		return
	var ov: Control = lsel.map_frame.get_node_or_null(OVERLAY_NAME) as Control
	if ov == null:
		return
	var sc: ScrollContainer = MapScrollHelper.get_scroll(lsel.map_container)
	var max_sx: int = MapScrollHelper.get_max_scroll(lsel.map_container)
	var sx: float = float(sc.scroll_horizontal) if sc != null else 0.0
	var mc_pos: Vector2 = lsel.map_container.position
	var mc_sz: Vector2 = lsel.map_container.size
	var view_w: float = sc.size.x if (sc != null and sc.size.x > 0.0) else mc_sz.x

	var lf: TextureRect = ov.get_node_or_null("LeftEdgeFade") as TextureRect
	var rf: TextureRect = ov.get_node_or_null("RightEdgeFade") as TextureRect
	if lf != null:
		lf.position = mc_pos
		lf.size = Vector2(FADE_W, mc_sz.y)
		lf.visible = (max_sx > 4 and sx > 4.0)
	if rf != null:
		rf.position = Vector2(mc_pos.x + mc_sz.x - FADE_W, mc_pos.y)
		rf.size = Vector2(FADE_W, mc_sz.y)
		rf.visible = (max_sx > 4 and sx < float(max_sx) - 4.0)

	var frame_w: float = lsel.map_frame.size.x
	var filter_btn: Button = ov.get_node_or_null("FilterToggleBtn") as Button
	if filter_btn != null:
		var act_ft: int = lsel.active_filter_type
		filter_btn.text = (_get_filter_label(act_ft) + " ×") if act_ft != -1 else "筛选 ▾"
		_style_pill_btn(filter_btn, act_ft != -1)
		var fw: float = maxf(92.0, filter_btn.get_combined_minimum_size().x + 6.0)
		filter_btn.size = Vector2(fw, 36.0)
		filter_btn.position = Vector2(frame_w - fw - 14.0, 10.0)

	var pop: PanelContainer = ov.get_node_or_null("MapFilterPopover") as PanelContainer
	if pop != null and filter_btn != null:
		var pw: float = maxf(256.0, pop.get_combined_minimum_size().x)
		pop.position = Vector2(frame_w - pw - 14.0, filter_btn.position.y + filter_btn.size.y + 6.0)

	var jump_cur: Button = ov.get_node_or_null("JumpCurBtn") as Button
	if jump_cur != null:
		var cur_n: MapNode = RunData.get_current_map_node()
		var show_cur: bool = false
		if max_sx > 4 and cur_n != null and lsel._cached_centers.has(cur_n):
			var cur_x: float = (lsel._cached_centers[cur_n] as Vector2).x
			if cur_x < sx + 28.0:
				jump_cur.text = "← 当前位置"; show_cur = true
			elif cur_x > sx + view_w - 28.0:
				jump_cur.text = "当前位置 →"; show_cur = true
		jump_cur.visible = show_cur
		if show_cur:
			var seal: Control = lsel.map_frame.get_node_or_null("EndingSealStrip") as Control
			var start_x: float = (seal.position.x + seal.size.x + 8.0) if (seal != null and seal.visible) else 14.0
			var jw: float = maxf(118.0, jump_cur.get_combined_minimum_size().x + 6.0)
			jump_cur.size = Vector2(jw, 36.0)
			jump_cur.position = Vector2(start_x, 10.0)

	var jump_boss: Button = ov.get_node_or_null("JumpBossBtn") as Button
	if jump_boss != null:
		var boss_n: MapNode = find_boss_node(lsel.map_data)
		var show_boss: bool = false
		if max_sx > 4 and boss_n != null and lsel._cached_centers.has(boss_n):
			var bx: float = (lsel._cached_centers[boss_n] as Vector2).x
			if bx > sx + view_w - 28.0:
				show_boss = true
		jump_boss.visible = show_boss
		if show_boss and filter_btn != null:
			var bw: float = maxf(90.0, jump_boss.get_combined_minimum_size().x + 6.0)
			jump_boss.size = Vector2(bw, 36.0)
			jump_boss.position = Vector2(filter_btn.position.x - bw - 8.0, 10.0)


static func find_boss_node(map_data: Array) -> MapNode:
	if map_data.is_empty():
		return null
	for i: int in range(map_data.size() - 1, -1, -1):
		for nv in (map_data[i] as Array):
			var n: MapNode = nv as MapNode
			if n != null and n.node_type == MapNode.NodeType.BOSS:
				return n
	return null


static func close_filter_popover(lsel: LevelSelectUI) -> bool:
	if lsel == null or lsel.map_frame == null:
		return false
	var pop: Control = lsel.map_frame.get_node_or_null(OVERLAY_NAME + "/MapFilterPopover") as Control
	if pop == null or not pop.visible:
		return false
	pop.visible = false
	return true


static func _get_filter_label(ftype: int) -> String:
	for item: Dictionary in FILTER_ITEMS:
		if int(item["type"]) == ftype:
			return str(item["label"])
	return "筛选"


static func _make_pill_btn(bname: String, txt: String) -> Button:
	var b: Button = Button.new()
	b.name = bname
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	if PlatformProfile.is_mobile():
		var bf: Font = FontStyles.get_body_font()
		if bf != null: b.add_theme_font_override("font", bf)
	_style_pill_btn(b, false)
	return b


static func _style_pill_btn(b: Button, active: bool) -> void:
	var bg: Color = Color(0.28, 0.20, 0.08, 0.96) if active else Color(0.18, 0.12, 0.07, 0.92)
	var bd: Color = Color(1.0, 0.86, 0.28, 0.98) if active else Color(0.68, 0.50, 0.24, 0.88)
	var fg: Color = Color(1.0, 0.94, 0.56) if active else Color(0.98, 0.95, 0.86)
	var sb: StyleBoxFlat = Pvz1UiStyle.make_wood_well(bg, bd, 16)
	sb.content_margin_left = 10.0; sb.content_margin_right = 10.0
	sb.content_margin_top = 2.0; sb.content_margin_bottom = 2.0
	var hov: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.12)
	for st: String in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)


static func _make_fade(fname: String, is_left: bool) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.name = fname
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.visible = false
	var grad: Gradient = Gradient.new()
	var dark: Color = Color(0.08, 0.06, 0.04, 0.88)
	var clear: Color = Color(0.08, 0.06, 0.04, 0.0)
	grad.set_color(0, dark if is_left else clear)
	grad.set_color(1, clear if is_left else dark)
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 4
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	return tr
