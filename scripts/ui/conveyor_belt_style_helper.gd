extends RefCounted
class_name ConveyorBeltStyleHelper

## 传送带竖排轨道与植物卡包样式/几何构建器（零 Autoload 静态引用）

const PACKET_GREEN: String = "res://assets/ui/conveyor/packet_green.png"
const PACKET_PURPLE: String = "res://assets/ui/conveyor/packet_purple.png"


static func build_vert_rail(rail_w: float, rail_h: float) -> Panel:
	var rail: Panel = Panel.new()
	rail.name = "VertRail"
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	rail.size = Vector2(rail_w, rail_h)
	return rail


static func build_packet_button(star: int, is_upgrade: bool, icon_tex: Texture2D, card_w: float, card_h: float, mobile_vertical: bool) -> Button:
	var btn: Button = Button.new()
	btn.size = Vector2(card_w, card_h)
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = ""
	var esb: StyleBoxEmpty = StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, esb)

	var frame: TextureRect = TextureRect.new()
	frame.name = "PacketFrame"
	frame.position = Vector2.ZERO
	frame.size = Vector2(54.0, 60.0)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = VisualAssets.get_texture(PACKET_PURPLE if is_upgrade else PACKET_GREEN)
	btn.add_child(frame)

	var ico: TextureRect = TextureRect.new()
	ico.name = "PlantIcon"
	ico.position = Vector2(6.0, 11.0)
	ico.size = Vector2(42.0, 41.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = icon_tex
	btn.add_child(ico)

	var sel_ring: Panel = Panel.new()
	sel_ring.name = "SelectRing"
	sel_ring.position = Vector2.ZERO
	sel_ring.size = Vector2(54.0, 60.0)
	sel_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel_ring.visible = false
	var rsb: StyleBoxFlat = StyleBoxFlat.new()
	rsb.bg_color = Color(1.0, 0.96, 0.55, 0.08)
	rsb.border_color = Color(1.0, 0.91, 0.22, 1.0)
	rsb.set_border_width_all(3)
	rsb.set_corner_radius_all(4)
	sel_ring.add_theme_stylebox_override("panel", rsb)
	btn.add_child(sel_ring)

	if star >= 2:
		var sl: Label = Label.new()
		sl.name = "StarLabel"
		sl.position = Vector2(2.0, 39.0)
		sl.size = Vector2(50.0, 20.0)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.text = "%d阶" % star
		sl.add_theme_font_size_override("font_size", FontStyles.sz(13, 20, 23) if mobile_vertical else FontStyles.sz(13, 16, 18))
		FontStyles.apply_title(sl)
		sl.add_theme_constant_override("outline_size", 3)
		sl.add_theme_constant_override("shadow_offset_x", 0)
		sl.add_theme_constant_override("shadow_offset_y", 0)
		sl.add_theme_color_override("font_color", StatPipeline.get_star_color(star))
		btn.add_child(sl)

	apply_packet_geometry(btn, card_w, card_h, mobile_vertical)
	return btn


static func apply_packet_geometry(btn: Button, card_w: float, card_h: float, mobile_vertical: bool) -> void:
	btn.size = Vector2(card_w, card_h)
	var fr: Control = btn.get_node_or_null("PacketFrame") as Control
	if fr != null:
		fr.size = btn.size
	var ico: Control = btn.get_node_or_null("PlantIcon") as Control
	if ico != null:
		var id: float = minf(card_w, card_h) - (6.0 if mobile_vertical else 12.0)
		ico.position = Vector2((card_w - id) * 0.5, (card_h - id) * 0.5)
		ico.size = Vector2(id, id)
	var ring: Control = btn.get_node_or_null("SelectRing") as Control
	if ring != null:
		ring.size = btn.size
	var star: Label = btn.get_node_or_null("StarLabel") as Label
	if star != null:
		star.position = Vector2(2.0, card_h - 26.0) if mobile_vertical else Vector2(2.0, 39.0)
		star.size = Vector2(card_w - 6.0, 25.0) if mobile_vertical else Vector2(50.0, 20.0)
		star.add_theme_font_size_override("font_size", FontStyles.sz(15, 20, 23) if mobile_vertical else FontStyles.sz(13, 16, 18))
