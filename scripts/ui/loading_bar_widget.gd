extends Control
class_name LoadingBarWidget

## 原版/杂交版风格卷草皮泥土加载条（贴图回退程序绘制 + 5 节点弹性小花 + 草皮卷旋转弹出 + 就绪呼吸光）

const DIRT_TEX_PATH := "res://assets/ui/loadbar_dirt.png"
const GRASS_TEX_PATH := "res://assets/ui/loadbar_grass.png"
const SODROLL_TEX_PATH := "res://assets/ui/loadbar_sodroll.png"
const FLOWER_ANCHORS := [0.18, 0.36, 0.54, 0.72, 0.90]
const DIRT_RECT_TOP := 40.0
const DIRT_RECT_HEIGHT := 66.0
const GRASS_TOP := 4.0
const GRASS_HEIGHT := 48.0
const BAR_PAD_X := 8.0
const GRASS_LEFT_RATIO := 0.0
const GRASS_RIGHT_RATIO := 0.958

var _dirt_tex: Texture2D = null
var _grass_tex: Texture2D = null
var _sodroll_tex: Texture2D = null
var _progress: float = 0.0
var _completed: bool = false
var _hovered: bool = false
var _time: float = 0.0
var _flower_anim: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _roll_exit_t: float = 0.0
var _particles: Array[Dictionary] = []
var _last_particle_p: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dirt_tex = VisualAssets.get_texture(DIRT_TEX_PATH)
	_grass_tex = VisualAssets.get_texture(GRASS_TEX_PATH)
	_sodroll_tex = VisualAssets.get_texture(SODROLL_TEX_PATH)
	pivot_offset = size * 0.5
	set_process(true)


func set_progress(p: float) -> void:
	var clamped := clampf(p, 0.0, 1.0)
	if clamped > _last_particle_p + 0.035 and not _completed:
		_last_particle_p = clamped
		_spawn_dirt_crumbs(clamped)
	_progress = clamped
	queue_redraw()


func set_completed() -> void:
	if _completed:
		return
	_completed = true
	_progress = 1.0
	_roll_exit_t = 0.0
	_spawn_dirt_crumbs(1.0)
	queue_redraw()


func set_hovered(v: bool) -> void:
	if _hovered == v:
		return
	_hovered = v
	pivot_offset = size * 0.5
	var target_sc := Vector2(1.035, 1.035) if v else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(self, "scale", target_sc, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	var dirty := false
	for i in range(FLOWER_ANCHORS.size()):
		if _progress >= float(FLOWER_ANCHORS[i]) and _flower_anim[i] < 1.0:
			_flower_anim[i] = minf(1.0, _flower_anim[i] + delta * 3.8)
			dirty = true
	if _completed and _roll_exit_t < 1.0:
		_roll_exit_t = minf(1.0, _roll_exit_t + delta / 0.36)
		dirty = true
	for idx in range(_particles.size() - 1, -1, -1):
		var pt := _particles[idx]
		pt["t"] = float(pt["t"]) + delta
		var pos: Vector2 = pt["pos"]
		var vel: Vector2 = pt["vel"]
		vel.y += 260.0 * delta
		pos += vel * delta
		pt["pos"] = pos
		pt["vel"] = vel
		if float(pt["t"]) >= float(pt["life"]):
			_particles.remove_at(idx)
		dirty = true
	if dirty or _completed or _hovered:
		queue_redraw()


func _spawn_dirt_crumbs(norm_p: float) -> void:
	var bar_w := maxf(10.0, size.x - BAR_PAD_X * 2.0)
	var grass_x := BAR_PAD_X + bar_w * GRASS_LEFT_RATIO
	var grass_w := maxf(10.0, bar_w * (GRASS_RIGHT_RATIO - GRASS_LEFT_RATIO))
	var head_x := grass_x + grass_w * norm_p
	for _i in range(3):
		_particles.append({
			"pos": Vector2(head_x + randf_range(-6.0, 6.0), DIRT_RECT_TOP + randf_range(-4.0, 8.0)),
			"vel": Vector2(randf_range(-48.0, 32.0), randf_range(-95.0, -40.0)),
			"r": randf_range(2.2, 4.2),
			"t": 0.0,
			"life": randf_range(0.32, 0.54),
			"col": Color(0.36, 0.21, 0.09, 0.92) if randf() < 0.65 else Color(0.56, 0.38, 0.18, 0.90),
		})


func _draw() -> void:
	var w := size.x
	var bar_x := BAR_PAD_X
	var bar_w := maxf(10.0, w - BAR_PAD_X * 2.0)

	# 1. 底部柔和椭圆落地阴影
	var shadow_col := Color(0.05, 0.03, 0.01, 0.42)
	draw_set_transform(Vector2(w * 0.5, DIRT_RECT_TOP + DIRT_RECT_HEIGHT - 6.0), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, bar_w * 0.48, shadow_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 泥土底槽
	var dirt_rect := Rect2(bar_x, DIRT_RECT_TOP, bar_w, DIRT_RECT_HEIGHT)
	if _dirt_tex != null:
		var d_mod := Color(1.12, 1.08, 0.98) if _hovered else Color.WHITE
		draw_texture_rect(_dirt_tex, dirt_rect, false, d_mod)
	else:
		draw_rect(dirt_rect.grow(-4.0), Color(0.32, 0.19, 0.08, 0.96), true)
		draw_rect(dirt_rect.grow(-4.0), Color(0.14, 0.08, 0.02, 1.0), false, 3.0)

	# 3. 水平裁切生长草皮（避免锯齿拉伸变形，右端对齐泥土实体边缘而非须根外沿）
	var grass_x := bar_x + bar_w * GRASS_LEFT_RATIO
	var grass_w := maxf(10.0, bar_w * (GRASS_RIGHT_RATIO - GRASS_LEFT_RATIO))
	var fill_w := grass_w * _progress
	if fill_w > 4.0:
		var g_mod := Color(1.12, 1.14, 1.0) if _hovered else Color.WHITE
		var dst := Rect2(grass_x, GRASS_TOP, fill_w, GRASS_HEIGHT)
		if _grass_tex != null:
			var tsz := _grass_tex.get_size()
			var src := Rect2(0.0, 0.0, tsz.x * _progress, tsz.y)
			draw_texture_rect_region(_grass_tex, dst, src, g_mod)
		else:
			draw_rect(dst, Color(0.28, 0.72, 0.16, 1.0), true)

	# 4. 5 朵弹性绽放小花 / 嫩芽
	for i in range(FLOWER_ANCHORS.size()):
		var t_a := _flower_anim[i]
		if t_a <= 0.01:
			continue
		var pop := 1.0 + sin(t_a * PI) * 0.28 if t_a < 1.0 else 1.0
		var s := ease(t_a, 0.35) * pop
		var fx := grass_x + grass_w * float(FLOWER_ANCHORS[i])
		var sway := sin(_time * 2.4 + float(i) * 1.1) * 1.8
		var fy := GRASS_TOP + 22.0
		if i % 2 == 0:
			_draw_daisy(Vector2(fx + sway * 0.5, fy - 4.0 * s), 6.0 * s)
		else:
			_draw_sprout(Vector2(fx, fy + 2.0), s, sway)

	# 5. 土屑粒子
	for pt in _particles:
		var life_r := 1.0 - float(pt["t"]) / float(pt["life"])
		var c: Color = pt["col"]
		c.a *= clampf(life_r, 0.0, 1.0)
		draw_circle(pt["pos"] as Vector2, float(pt["r"]) * (0.5 + 0.5 * life_r), c)

	# 6. 草皮卷滚动与完成弹出
	if _roll_exit_t < 1.0:
		var roll_x := grass_x + fill_w + _roll_exit_t * 48.0
		var roll_y := GRASS_TOP + GRASS_HEIGHT * 0.52 - sin(_roll_exit_t * PI) * 20.0
		var sc := lerpf(1.0, 0.66, _progress) * (1.0 - _roll_exit_t * 0.22)
		var alpha := 1.0 - _roll_exit_t
		var rad := 28.0 * sc
		var rot := _progress * TAU * 2.6 + _roll_exit_t * 2.4
		draw_set_transform(Vector2(roll_x, roll_y), rot, Vector2.ONE)
		if _sodroll_tex != null:
			draw_texture_rect(_sodroll_tex, Rect2(-rad, -rad, rad * 2.0, rad * 2.0), false, Color(1.0, 1.0, 1.0, alpha))
		else:
			draw_circle(Vector2.ZERO, rad * 0.85, Color(0.28, 0.72, 0.16, alpha))
			draw_arc(Vector2.ZERO, rad * 0.85, 0.0, TAU, 16, Color(0.10, 0.24, 0.06, alpha), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_daisy(center: Vector2, r: float) -> void:
	for k in range(6):
		var a := float(k) * TAU / 6.0
		var p := center + Vector2(cos(a), sin(a)) * (r * 0.68)
		draw_circle(p, r * 0.44, Color(0.16, 0.12, 0.06, 0.90))
		draw_circle(p, r * 0.34, Color(1.0, 0.99, 0.93, 1.0))
	draw_circle(center, r * 0.42, Color(0.98, 0.76, 0.16, 1.0))


func _draw_sprout(base: Vector2, s: float, sway: float) -> void:
	var tip := base + Vector2(sway * 0.7, -14.0 * s)
	draw_line(base, tip, Color(0.12, 0.36, 0.06, 0.95), maxf(1.5, 2.4 * s))
	draw_circle(tip + Vector2(-4.0 * s, -1.0 * s), 3.2 * s, Color(0.46, 0.90, 0.26, 1.0))
	draw_circle(tip + Vector2(4.0 * s, -2.0 * s), 3.0 * s, Color(0.58, 0.96, 0.32, 1.0))
