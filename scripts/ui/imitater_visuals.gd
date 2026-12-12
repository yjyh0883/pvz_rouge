extends RefCounted
class_name ImitaterVisuals

## 模仿者程序化视觉纹理生成与缓存（避免无 .import 文件的散图加载失败）

static var _card_tex: ImageTexture = null
static var _portrait_tex: ImageTexture = null
static var _frames: SpriteFrames = null


static func get_card_texture() -> Texture2D:
	if _card_tex != null:
		return _card_tex
	var img := Image.create(64, 84, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.74, 0.72, 0.84, 1.0))
	_fill_rect(img, 2, 2, 60, 80, Color(0.54, 0.50, 0.66, 1.0))
	_fill_rect(img, 5, 5, 54, 74, Color(0.78, 0.76, 0.88, 1.0))
	_draw_potato(img, 32, 42, 1.0)
	_draw_question_mark(img, 48, 16, Color(0.98, 0.90, 0.35, 1.0))
	_card_tex = ImageTexture.create_from_image(img)
	return _card_tex


static func get_portrait_texture() -> Texture2D:
	if _portrait_tex != null:
		return _portrait_tex
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_draw_potato(img, 48, 52, 1.35)
	_portrait_tex = ImageTexture.create_from_image(img)
	return _portrait_tex


static func get_sprite_frames() -> SpriteFrames:
	if _frames != null:
		return _frames
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 4.0)
	sf.set_animation_loop("idle", true)
	sf.add_frame("idle", get_portrait_texture())
	_frames = sf
	return _frames


static func _draw_potato(img: Image, cx: int, cy: int, sc: float) -> void:
	_draw_ellipse(img, cx, cy, int(round(18.0 * sc)), int(round(21.0 * sc)), Color(0.70, 0.66, 0.76, 1.0))
	_draw_ellipse(img, cx, cy - 1, int(round(15.0 * sc)), int(round(18.0 * sc)), Color(0.84, 0.82, 0.90, 1.0))
	# 贝雷帽
	_draw_ellipse(img, cx + int(round(2.0 * sc)), cy - int(round(18.0 * sc)), int(round(16.0 * sc)), int(round(7.0 * sc)), Color(0.26, 0.24, 0.36, 1.0))
	_fill_rect(img, cx - int(round(2.0 * sc)), cy - int(round(26.0 * sc)), int(round(4.0 * sc)), int(round(4.0 * sc)), Color(0.20, 0.18, 0.28, 1.0))
	# 双眼与微笑
	var eye_y := cy - int(round(4.0 * sc))
	var eye_dx := int(round(6.0 * sc))
	_fill_rect(img, cx - eye_dx - 2, eye_y - 2, 4, 5, Color(0.14, 0.12, 0.18, 1.0))
	_fill_rect(img, cx + eye_dx - 2, eye_y - 2, 4, 5, Color(0.14, 0.12, 0.18, 1.0))
	_fill_rect(img, cx - int(round(5.0 * sc)), cy + int(round(6.0 * sc)), int(round(10.0 * sc)), 3, Color(0.24, 0.20, 0.30, 1.0))


static func _draw_question_mark(img: Image, x: int, y: int, col: Color) -> void:
	_fill_rect(img, x - 3, y - 5, 7, 2, col)
	_fill_rect(img, x + 2, y - 3, 2, 3, col)
	_fill_rect(img, x - 1, y, 4, 2, col)
	_fill_rect(img, x - 1, y + 2, 2, 2, col)
	_fill_rect(img, x - 1, y + 6, 2, 2, col)


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	for yy in range(maxi(0, y0), mini(ih, y0 + h)):
		for xx in range(maxi(0, x0), mini(iw, x0 + w)):
			img.set_pixel(xx, yy, col)


static func _draw_ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, col: Color) -> void:
	if rx <= 0 or ry <= 0:
		return
	var iw := img.get_width()
	var ih := img.get_height()
	for yy in range(maxi(0, cy - ry), mini(ih, cy + ry + 1)):
		for xx in range(maxi(0, cx - rx), mini(iw, cx + rx + 1)):
			var dx := float(xx - cx) / float(rx)
			var dy := float(yy - cy) / float(ry)
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(xx, yy, col)
