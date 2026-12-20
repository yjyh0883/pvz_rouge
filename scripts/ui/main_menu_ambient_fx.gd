extends Control
class_name MainMenuAmbientFx

## 主菜单庭院动态氛围层：漂浮白云、暖金斜射阳光束、飘浮花粉微尘与可选前景摇曳草簇

var is_foreground: bool = false
var _time: float = 0.0
var _clouds: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _tuft_positions: Array[Vector2] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_foreground:
		_tuft_positions = [
			Vector2(532, 636), Vector2(564, 642), Vector2(612, 640), Vector2(648, 638),
			Vector2(692, 646), Vector2(738, 650), Vector2(772, 648), Vector2(822, 666),
			Vector2(906, 668), Vector2(952, 668), Vector2(1014, 672), Vector2(1062, 674),
			Vector2(1118, 672), Vector2(1168, 672), Vector2(1214, 670), Vector2(142, 656),
			Vector2(204, 660), Vector2(248, 654),
		]
	else:
		_clouds = [
			{"x": 140.0, "y": 82.0, "s": 1.05, "spd": 8.5, "a": 0.24},
			{"x": 580.0, "y": 116.0, "s": 0.88, "spd": 6.2, "a": 0.20},
			{"x": 1060.0, "y": 68.0, "s": 1.15, "spd": 7.4, "a": 0.22},
		]
		for i in range(16):
			_motes.append({
				"x": fmod(float(i * 97 + 43), 1240.0) + 20.0,
				"y": fmod(float(i * 61 + 29), 620.0) + 30.0,
				"r": 1.6 + float(i % 3) * 1.1,
				"spd_x": randf_range(5.0, 12.0),
				"spd_y": randf_range(-4.0, 4.0),
				"ph": float(i) * 0.72,
			})
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	if not is_foreground:
		for cl in _clouds:
			cl["x"] = float(cl["x"]) + float(cl["spd"]) * delta
			if float(cl["x"]) > 1420.0:
				cl["x"] = -180.0
		for mt in _motes:
			mt["x"] = float(mt["x"]) + float(mt["spd_x"]) * delta
			mt["y"] = float(mt["y"]) + (float(mt["spd_y"]) + sin(_time * 1.4 + float(mt["ph"])) * 6.0) * delta
			if float(mt["x"]) > 1300.0:
				mt["x"] = -20.0
			if float(mt["y"]) < 10.0:
				mt["y"] = 660.0
			elif float(mt["y"]) > 680.0:
				mt["y"] = 20.0
	queue_redraw()


func _draw() -> void:
	if is_foreground:
		_draw_grass_tufts()
	else:
		_draw_sky_and_motes()


func _draw_sky_and_motes() -> void:
	# 左上暖金斜射阳光束（原版背景已自带云层，不再叠加程序化圆形云团）
	var ray_a := 0.045 + 0.02 * sin(_time * 0.9)
	draw_colored_polygon(
		PackedVector2Array([Vector2(-40, -20), Vector2(210, -20), Vector2(690, 720), Vector2(280, 720)]),
		Color(1.0, 0.94, 0.68, ray_a)
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(180, -20), Vector2(360, -20), Vector2(880, 720), Vector2(620, 720)]),
		Color(1.0, 0.96, 0.78, ray_a * 0.62)
	)

	# 暖金阳光微尘 / 花粉
	for mt in _motes:
		var pulse := 0.5 + 0.5 * sin(_time * 2.2 + float(mt["ph"]))
		var p := Vector2(float(mt["x"]), float(mt["y"]))
		var r := float(mt["r"])
		draw_circle(p, r * 1.9, Color(1.0, 0.94, 0.56, 0.10 * pulse))
		draw_circle(p, r, Color(1.0, 0.98, 0.78, 0.26 + 0.22 * pulse))


func _draw_grass_tufts() -> void:
	for i in range(_tuft_positions.size()):
		var base := _tuft_positions[i]
		var sway := sin(_time * 1.9 + float(i) * 0.85) * 2.6
		var col_dark := Color(0.14, 0.30, 0.08, 0.92)
		var col_light := Color(0.32, 0.62, 0.18, 0.95)
		var col_tip := Color(0.48, 0.78, 0.24, 0.96)
		for b in range(-1, 2):
			var h := (16.0 if b == 0 else 11.5) + float(i % 3) * 2.0
			var bx := base.x + float(b) * 6.5
			var tip := Vector2(bx + float(b) * 3.5 + sway, base.y - h)
			var pts := PackedVector2Array([Vector2(bx - 4.0, base.y + 2.0), tip, Vector2(bx + 4.0, base.y + 2.0)])
			draw_colored_polygon(pts, col_dark)
			var inner := PackedVector2Array([Vector2(bx - 2.3, base.y + 1.0), tip + Vector2(0.0, 2.0), Vector2(bx + 2.3, base.y + 1.0)])
			draw_colored_polygon(inner, col_tip if b == 0 else col_light)
