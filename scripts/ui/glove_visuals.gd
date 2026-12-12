extends RefCounted
class_name GloveVisuals

## 禅境花园白布园艺手套（张开 / 抓握双态）程序化贴图与跟随精灵驱动

static var _open_tex: Texture2D = null
static var _grab_tex: Texture2D = null


static func get_open_texture() -> Texture2D:
	if _open_tex == null:
		_open_tex = _build_glove_texture(false)
	return _open_tex


static func get_grab_texture() -> Texture2D:
	if _grab_tex == null:
		_grab_tex = _build_glove_texture(true)
	return _grab_tex


static func _build_glove_texture(grabbing: bool) -> Texture2D:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	fill.fill(Color(0, 0, 0, 0))

	var cloth := Color(0.96, 0.96, 0.93, 1.0)
	var shade := Color(0.79, 0.84, 0.87, 1.0)
	var cuff := Color(0.28, 0.66, 0.56, 1.0)
	var cuff_hi := Color(0.45, 0.84, 0.72, 1.0)
	var outline := Color(0.20, 0.14, 0.08, 1.0)

	if not grabbing:
		_draw_capsule(fill, Vector2(24, 24), Vector2(23, 7), 4.2, cloth)
		_draw_capsule(fill, Vector2(31, 22), Vector2(31, 5), 4.4, cloth)
		_draw_capsule(fill, Vector2(38, 24), Vector2(40, 8), 4.2, cloth)
		_draw_capsule(fill, Vector2(44, 29), Vector2(49, 16), 3.6, cloth)
		_draw_capsule(fill, Vector2(20, 35), Vector2(10, 23), 4.3, cloth)
		_draw_ellipse(fill, Vector2(32, 34), Vector2(14.5, 13.0), cloth, shade)
		_draw_rect_grad(fill, 19, 44, 44, 57, cuff, cuff_hi)
	else:
		_draw_ellipse(fill, Vector2(32, 28), Vector2(15.5, 11.5), cloth, shade)
		for cx in [21.0, 28.0, 35.5, 42.5]:
			_draw_capsule(fill, Vector2(cx, 20), Vector2(cx, 29), 4.3, cloth)
			_draw_capsule(fill, Vector2(cx, 27), Vector2(cx, 31), 3.5, shade)
		_draw_capsule(fill, Vector2(18, 30), Vector2(29, 34), 4.2, cloth)
		_draw_rect_grad(fill, 19, 39, 44, 53, cuff, cuff_hi)

	for y in range(sz):
		for x in range(sz):
			var c := fill.get_pixel(x, y)
			if c.a > 0.5:
				img.set_pixel(x, y, c)
			else:
				var near := false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						if dx * dx + dy * dy <= 4:
							var nx := x + dx
							var ny := y + dy
							if nx >= 0 and nx < sz and ny >= 0 and ny < sz and fill.get_pixel(nx, ny).a > 0.5:
								near = true
								break
					if near:
						break
				if near:
					img.set_pixel(x, y, outline)
	return ImageTexture.create_from_image(img)


static func _draw_capsule(img: Image, a: Vector2, b: Vector2, r: float, col: Color) -> void:
	var ab := b - a
	var ab2 := maxf(0.001, ab.length_squared())
	var min_x := maxi(0, int(floor(minf(a.x, b.x) - r - 1.0)))
	var max_x := mini(img.get_width() - 1, int(ceil(maxf(a.x, b.x) + r + 1.0)))
	var min_y := maxi(0, int(floor(minf(a.y, b.y) - r - 1.0)))
	var max_y := mini(img.get_height() - 1, int(ceil(maxf(a.y, b.y) + r + 1.0)))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var t := clampf((p - a).dot(ab) / ab2, 0.0, 1.0)
			if (p - (a + ab * t)).length() <= r:
				img.set_pixel(x, y, col)


static func _draw_ellipse(img: Image, c: Vector2, rad: Vector2, hi: Color, lo: Color) -> void:
	var min_x := maxi(0, int(floor(c.x - rad.x - 1.0)))
	var max_x := mini(img.get_width() - 1, int(ceil(c.x + rad.x + 1.0)))
	var min_y := maxi(0, int(floor(c.y - rad.y - 1.0)))
	var max_y := mini(img.get_height() - 1, int(ceil(c.y + rad.y + 1.0)))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var dx := (float(x) + 0.5 - c.x) / rad.x
			var dy := (float(y) + 0.5 - c.y) / rad.y
			if dx * dx + dy * dy <= 1.0:
				var mix_t := clampf((dy + 0.4) * 0.55, 0.0, 1.0)
				img.set_pixel(x, y, hi.lerp(lo, mix_t * 0.55))


static func _draw_rect_grad(img: Image, x0: int, y0: int, x1: int, y1: int, lo: Color, hi: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y1)):
		var t := clampf(float(y - y0) / float(maxi(1, y1 - y0)), 0.0, 1.0)
		var col := hi.lerp(lo, t) if y < y0 + 4 else lo
		for x in range(maxi(0, x0), mini(img.get_width(), x1)):
			img.set_pixel(x, y, col)


static func update_glove_sprites(glove_sp: Sprite2D, carried_sp: Sprite2D, ghost_sp: Sprite2D, tac: TacticalController, mouse_pos: Vector2, hover_in_grid: bool, hover_world: Vector2, hover_valid: bool, sway_angle: float, pulse_t: float) -> void:
	if glove_sp == null or carried_sp == null or ghost_sp == null or tac == null:
		return
	var picking := tac.picked_plant != null and is_instance_valid(tac.picked_plant) and tac.picked_plant.plant_data != null
	if picking:
		var pd := tac.picked_plant.plant_data
		carried_sp.texture = VisualAssets.get_plant_portrait(pd.plant_id)
		carried_sp.position = mouse_pos + Vector2(0.0, 10.0)
		carried_sp.rotation = sway_angle
		carried_sp.scale = Vector2(1.06, 1.06)
		carried_sp.modulate = Color(1.0, 1.0, 1.0, 0.96)
		carried_sp.visible = true

		glove_sp.texture = get_grab_texture()
		glove_sp.position = mouse_pos + Vector2(8.0, -24.0)
		glove_sp.rotation = sway_angle * 0.45
		glove_sp.scale = Vector2(1.04, 1.04)
		glove_sp.modulate = Color(1.0, 1.0, 1.0, 0.98)
		glove_sp.visible = true

		if hover_in_grid:
			ghost_sp.texture = VisualAssets.get_plant_portrait(pd.plant_id)
			ghost_sp.position = hover_world + (Vector2(0, 16) if pd.plant_type == "trap" else Vector2.ZERO)
			ghost_sp.rotation = 0.0
			ghost_sp.scale = Vector2(0.98, 0.98)
			ghost_sp.modulate = Color(0.55, 1.0, 0.95, 0.48) if hover_valid else Color(1.0, 0.40, 0.40, 0.45)
			ghost_sp.visible = true
		else:
			ghost_sp.visible = false
	else:
		carried_sp.visible = false
		ghost_sp.visible = false
		glove_sp.texture = get_open_texture()
		glove_sp.position = mouse_pos + Vector2(14.0, 14.0)
		var bob := 1.08 + 0.04 * sin(pulse_t * 6.0) if hover_valid else 0.96
		glove_sp.scale = Vector2(bob, bob)
		glove_sp.rotation = -0.18 if hover_valid else -0.05
		glove_sp.modulate = Color(1.0, 1.0, 1.0, 0.98) if hover_valid else Color(0.92, 0.94, 0.96, 0.88)
		glove_sp.visible = true
