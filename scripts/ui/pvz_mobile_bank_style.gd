extends RefCounted
class_name PvzMobileBankStyle

## 移动端左侧一体化原版 PvZ1 雕刻橡木竖卡槽样式（零 Autoload 静态引用）

const OAK_OUTER := Color(0.55, 0.29, 0.11, 1.0)    # #8C4A1D
const OAK_BEVEL := Color(0.36, 0.18, 0.06, 1.0)    # #5C2D0F
const OAK_WELL := Color(0.29, 0.14, 0.05, 0.98)    # #4A230D
const OAK_HI := Color(0.84, 0.56, 0.30, 0.50)
const TAPE_CREAM := Color(0.96, 0.92, 0.71, 0.99)  # #F5EBB4


static func style_sun_header(pill: Panel, plate: Panel, w: float, h: float, fused_below: bool) -> void:
	if pill == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = OAK_WELL
	sb.border_color = OAK_OUTER
	sb.border_width_left = 5
	sb.border_width_top = 5
	sb.border_width_right = 5
	sb.border_width_bottom = 2 if fused_below else 5
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 0 if fused_below else 10
	sb.corner_radius_bottom_right = 8 if fused_below else 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 2.0)
	pill.add_theme_stylebox_override("panel", sb)

	var socket := pill.get_node_or_null("SunSocket") as Panel
	if socket == null:
		socket = Panel.new()
		socket.name = "SunSocket"
		socket.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sock_sb := StyleBoxFlat.new()
		sock_sb.bg_color = Color(0.20, 0.09, 0.03, 0.92)
		sock_sb.border_color = OAK_BEVEL
		sock_sb.set_border_width_all(2)
		sock_sb.set_corner_radius_all(24)
		socket.add_theme_stylebox_override("panel", sock_sb)
		pill.add_child(socket)
		var ico := pill.get_node_or_null("SunIcon")
		if ico != null:
			pill.move_child(socket, ico.get_index())
	var sd := maxf(24.0, h - 10.0)
	socket.position = Vector2(4.0, (h - sd) * 0.5)
	socket.size = Vector2(sd, sd)

	var hi := pill.get_node_or_null("OakTopHi") as ColorRect
	if hi == null:
		hi = ColorRect.new()
		hi.name = "OakTopHi"
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hi.color = OAK_HI
		pill.add_child(hi)
	hi.position = Vector2(10.0, 2.0)
	hi.size = Vector2(maxf(12.0, w - 20.0), 2.0)

	if plate != null:
		var psb := StyleBoxFlat.new()
		psb.bg_color = TAPE_CREAM
		psb.border_color = OAK_BEVEL
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(4)
		plate.add_theme_stylebox_override("panel", psb)


static func style_seed_dock(dock: Panel, has_overflow: bool) -> void:
	if dock == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = OAK_WELL
	sb.border_color = OAK_OUTER
	sb.border_width_left = 5
	sb.border_width_top = 2
	sb.border_width_right = 5
	sb.border_width_bottom = 6
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	dock.add_theme_stylebox_override("panel", sb)

	var fade := dock.get_node_or_null("OverflowFade") as TextureRect
	var lip := dock.get_node_or_null("OverflowLip") as Label
	if has_overflow:
		if fade == null:
			fade = TextureRect.new()
			fade.name = "OverflowFade"
			var grad := Gradient.new()
			grad.set_color(0, Color(0.24, 0.11, 0.04, 0.0))
			grad.set_color(1, Color(0.24, 0.11, 0.04, 0.88))
			var gt := GradientTexture2D.new()
			gt.gradient = grad
			gt.width = 8
			gt.height = 24
			gt.fill_from = Vector2(0.5, 0.0)
			gt.fill_to = Vector2(0.5, 1.0)
			fade.texture = gt
			fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fade.stretch_mode = TextureRect.STRETCH_SCALE
			fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dock.add_child(fade)
		fade.position = Vector2(5.0, dock.size.y - 30.0)
		fade.size = Vector2(maxf(10.0, dock.size.x - 10.0), 24.0)
		fade.visible = true
		if lip == null:
			lip = Label.new()
			lip.name = "OverflowLip"
			lip.text = "▼"
			lip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lip.add_theme_font_size_override("font_size", 18)
			lip.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 0.96))
			lip.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02, 0.98))
			lip.add_theme_constant_override("outline_size", 3)
			dock.add_child(lip)
		lip.position = Vector2(0.0, dock.size.y - 24.0)
		lip.size = Vector2(dock.size.x, 20.0)
		lip.visible = true
	else:
		if fade != null: fade.visible = false
		if lip != null: lip.visible = false


static func sync_overflow_lip(dock: Panel, scroll: ScrollContainer) -> void:
	if dock == null or scroll == null:
		return
	var vb := scroll.get_v_scroll_bar()
	if vb == null or vb.max_value <= 0.0:
		return
	var max_s := maxf(0.0, vb.max_value - vb.page)
	var show := max_s > 2.0 and float(scroll.scroll_vertical) < max_s - 2.0
	var fade := dock.get_node_or_null("OverflowFade") as CanvasItem
	var lip := dock.get_node_or_null("OverflowLip") as CanvasItem
	if fade != null: fade.visible = show
	if lip != null: lip.visible = show
