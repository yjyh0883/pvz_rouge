extends Control
class_name Pvz2CardBackdrop



var is_imitater: bool = false
var star_level: int = 1


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void :
	var w: = size.x
	var h: = size.y
	if w < 16.0 or h < 16.0:
		return
	var gray: = is_imitater
	var ink: = Color(0.22, 0.23, 0.26, 0.98) if gray else Color(0.17, 0.22, 0.13, 0.98)
	var frame_mid: = Color(0.82, 0.84, 0.87, 1.0) if gray else Color(0.89, 0.91, 0.85, 1.0)
	var frame_hi: = Color(0.95, 0.96, 0.98, 0.95) if gray else Color(0.98, 0.99, 0.96, 0.96)
	var frame_lo: = Color(0.56, 0.58, 0.62, 1.0) if gray else Color(0.62, 0.67, 0.57, 1.0)
	var inner_lip: = Color(0.36, 0.38, 0.42, 0.92) if gray else Color(0.34, 0.42, 0.28, 0.92)

	var outer: = Rect2(0.0, 1.0, w, h - 1.0)
	_draw_rrect(outer, ink, 7.0)
	_draw_rrect(outer.grow(-1.2), frame_lo, 6.0)
	_draw_rrect(Rect2(1.4, 2.2, w - 3.6, h - 4.2), frame_mid, 5.5)
	draw_line(Vector2(6.0, 2.6), Vector2(w - 7.0, 2.6), frame_hi, 1.4)
	draw_line(Vector2(2.0, 7.0), Vector2(2.0, h - 7.0), frame_hi, 1.2)

	var inner: = Rect2(4.6, 5.4, w - 9.2, h - 10.2)
	_draw_rrect(inner.grow(1.0), inner_lip, 3.8)

	var sky_top: = Color(0.83, 0.85, 0.88, 1.0) if gray else Color(0.69, 0.95, 0.94, 1.0)
	var sky_bot: = Color(0.93, 0.94, 0.96, 1.0) if gray else Color(0.89, 1.0, 0.96, 1.0)
	draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, inner.size.y * 0.56), sky_top)
	draw_rect(Rect2(inner.position.x, inner.position.y + inner.size.y * 0.56, inner.size.x, inner.size.y * 0.44), sky_bot)

	var ray_col: = Color(1.0, 1.0, 1.0, 0.34) if gray else Color(1.0, 0.98, 0.66, 0.4)
	var bx: = inner.position.x + inner.size.x * 0.08
	var by: = inner.end.y - 2.0
	var ix: = inner.position.x
	var iy: = inner.position.y
	var iw: = inner.size.x
	var ih: = inner.size.y
	draw_colored_polygon(PackedVector2Array([Vector2(bx, by), Vector2(ix + iw * 0.16, iy), Vector2(ix + iw * 0.34, iy), Vector2(bx + 10.0, by)]), ray_col)
	draw_colored_polygon(PackedVector2Array([Vector2(bx + 6.0, by), Vector2(ix + iw * 0.5, iy), Vector2(ix + iw * 0.72, iy), Vector2(bx + 18.0, by)]), ray_col)
	draw_colored_polygon(PackedVector2Array([Vector2(bx + 14.0, by), Vector2(ix + iw * 0.84, iy), Vector2(inner.end.x, iy + ih * 0.28), Vector2(bx + 26.0, by)]), ray_col)

	var bush_back: = Color(0.71, 0.73, 0.76, 1.0) if gray else Color(0.66, 0.82, 0.5, 1.0)
	var bush_front: = Color(0.58, 0.6, 0.64, 1.0) if gray else Color(0.53, 0.74, 0.37, 1.0)
	var bh: = PackedVector2Array([
		Vector2(ix, inner.end.y), 
		Vector2(ix, iy + ih * 0.66), 
		Vector2(ix + iw * 0.18, iy + ih * 0.58), 
		Vector2(ix + iw * 0.36, iy + ih * 0.64), 
		Vector2(ix + iw * 0.56, iy + ih * 0.54), 
		Vector2(ix + iw * 0.76, iy + ih * 0.62), 
		Vector2(ix + iw * 0.9, iy + ih * 0.56), 
		Vector2(inner.end.x, iy + ih * 0.64), 
		Vector2(inner.end.x, inner.end.y), 
	])
	draw_colored_polygon(bh, bush_back)
	var bf: = PackedVector2Array([
		Vector2(ix, inner.end.y), 
		Vector2(ix, iy + ih * 0.76), 
		Vector2(ix + iw * 0.22, iy + ih * 0.7), 
		Vector2(ix + iw * 0.44, iy + ih * 0.78), 
		Vector2(ix + iw * 0.68, iy + ih * 0.69), 
		Vector2(ix + iw * 0.86, iy + ih * 0.75), 
		Vector2(inner.end.x, iy + ih * 0.72), 
		Vector2(inner.end.x, inner.end.y), 
	])
	draw_colored_polygon(bf, bush_front)
	var price_rect: = Rect2(w * 0.47, h * 0.49, w * 0.53 - 4.0, h * 0.51 - 4.0)
	_draw_rrect(price_rect, Color(0.28, 0.19, 0.08, 0.92), 4.0)
	_draw_rrect(price_rect.grow(-1.0), Color(0.97, 0.94, 0.82, 0.98), 3.0)
	if star_level >= 2 and not gray:
		var sc: = StatPipeline.get_star_color(star_level)
		draw_line(Vector2(inner.position.x + 2.0, inner.position.y + 1.0), Vector2(inner.end.x - 2.0, inner.position.y + 1.0), sc, 2.0)


func _draw_rrect(rect: Rect2, col: Color, r: float) -> void :
	var sb: = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(maxi(1, int(round(r))))
	draw_style_box(sb, rect)
