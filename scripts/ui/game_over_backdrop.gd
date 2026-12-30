extends Control
class_name GameOverBackdrop

## 终局结算克制氛围暗化层（无旋转放射纹、无飘落花瓣，按结局类型提供柔和暗角与局部柔光）

var _outcome: String = "victory"
var _ending_route: String = ""


func configure(outcome: String, ending_route: String = "") -> void:
	_outcome = outcome
	_ending_route = ending_route
	queue_redraw()


func _ready() -> void:
	name = "Vignette"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()
	call_deferred("queue_redraw")


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	var base_col: Color
	var edge_col: Color
	var glow_col: Color
	var glow_alpha: float = 0.0
	match _outcome:
		"victory":
			if _ending_route == "spider_egg":
				base_col = Color(0.06, 0.04, 0.10, 0.52)
				edge_col = Color(0.04, 0.02, 0.07, 0.72)
				glow_col = Color(0.76, 0.50, 0.98)
				glow_alpha = 0.12
			elif _ending_route == "bone_banner":
				base_col = Color(0.03, 0.07, 0.09, 0.52)
				edge_col = Color(0.02, 0.04, 0.06, 0.72)
				glow_col = Color(0.42, 0.90, 0.94)
				glow_alpha = 0.11
			elif _ending_route == "scorch_tile":
				base_col = Color(0.09, 0.05, 0.02, 0.50)
				edge_col = Color(0.05, 0.03, 0.01, 0.72)
				glow_col = Color(1.0, 0.66, 0.28)
				glow_alpha = 0.14
			else:
				base_col = Color(0.05, 0.05, 0.03, 0.52)
				edge_col = Color(0.03, 0.03, 0.02, 0.72)
				glow_col = Color(1.0, 0.90, 0.54)
				glow_alpha = 0.14
		"survival":
			base_col = Color(0.08, 0.05, 0.02, 0.60)
			edge_col = Color(0.05, 0.03, 0.01, 0.76)
			glow_col = Color(0.96, 0.66, 0.26)
			glow_alpha = 0.09
		"travel_end":
			base_col = Color(0.04, 0.04, 0.10, 0.64)
			edge_col = Color(0.02, 0.02, 0.06, 0.80)
			glow_col = Color(0.48, 0.58, 0.96)
			glow_alpha = 0.08
		_:
			base_col = Color(0.06, 0.02, 0.02, 0.65)
			edge_col = Color(0.03, 0.01, 0.01, 0.82)
			glow_col = Color(0.76, 0.22, 0.18)
			glow_alpha = 0.05

	draw_rect(Rect2(Vector2.ZERO, sz), base_col)

	var v_h: float = sz.y * 0.22
	var e_top: Color = Color(edge_col.r, edge_col.g, edge_col.b, edge_col.a - base_col.a)
	var e_zero: Color = Color(edge_col.r, edge_col.g, edge_col.b, 0.0)
	_draw_vgrad(Rect2(0.0, 0.0, sz.x, v_h), e_top, e_zero)
	_draw_vgrad(Rect2(0.0, sz.y - v_h, sz.x, v_h), e_zero, e_top)
	var v_w: float = sz.x * 0.18
	_draw_hgrad(Rect2(0.0, 0.0, v_w, sz.y), e_top, e_zero)
	_draw_hgrad(Rect2(sz.x - v_w, 0.0, v_w, sz.y), e_zero, e_top)

	if glow_alpha > 0.005:
		var center: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.16)
		var rings: int = 5
		for i: int in range(rings, 0, -1):
			var t: float = float(i) / float(rings)
			var r: float = maxf(sz.x * 0.26, 260.0) * t
			draw_circle(center, r, Color(glow_col.r, glow_col.g, glow_col.b, glow_alpha * (1.0 - t * 0.65) * 0.35))


func _draw_vgrad(rect: Rect2, c_top: Color, c_bot: Color) -> void:
	var pts := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var cols := PackedColorArray([c_top, c_top, c_bot, c_bot])
	draw_polygon(pts, cols)


func _draw_hgrad(rect: Rect2, c_left: Color, c_right: Color) -> void:
	var pts := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var cols := PackedColorArray([c_left, c_right, c_right, c_left])
	draw_polygon(pts, cols)
