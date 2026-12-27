extends RefCounted
class_name DoomShroomFX

## 毁灭菇原版紫色蘑菇云爆破特效（底座烟环 + 升腾菌柄 + 漩涡菇帽 + 「咚！」字样 + 加色闪光）

const FX_DIR: String = "res://assets/effects/doom_shroom/"
const BASE_FRAMES: int = 3

static var _tex_cache: Dictionary = {}
static var _add_mat_cache: CanvasItemMaterial = null


static func _load_tex(file_name: String) -> Texture2D:
	var path: String = FX_DIR + file_name
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	_tex_cache[path] = tex
	return tex


static func spawn_explosion(host: Node, pos: Vector2, explosion_range: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var sc: float = maxf(1.0, explosion_range / 220.0)

	# Full-lawn brief violet-white flash
	var flash_rect := ColorRect.new()
	flash_rect.position = Vector2(-560.0, -360.0)
	flash_rect.size = Vector2(2400.0, 1440.0)
	flash_rect.color = Color(0.92, 0.78, 1.0, 0.72)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.z_index = 22
	host.add_child(flash_rect)
	var fltw := flash_rect.create_tween()
	fltw.tween_property(flash_rect, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fltw.tween_callback(flash_rect.queue_free)

	# Additive purple shock core
	if _add_mat_cache == null:
		_add_mat_cache = CanvasItemMaterial.new()
		_add_mat_cache.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var core := Polygon2D.new()
	var cpts := PackedVector2Array()
	for i: int in range(20):
		var ang: float = TAU * float(i) / 20.0
		cpts.append(Vector2(cos(ang) * explosion_range * 0.72, sin(ang) * explosion_range * 0.56))
	core.polygon = cpts
	core.position = pos
	core.color = Color(0.76, 0.36, 1.0, 0.65)
	core.scale = Vector2(0.35, 0.35)
	core.z_index = 18
	core.material = _add_mat_cache
	host.add_child(core)
	var ctw := core.create_tween()
	ctw.tween_property(core, "scale", Vector2(1.15, 1.15), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ctw.parallel().tween_property(core, "modulate:a", 0.0, 0.38)
	ctw.tween_callback(core.queue_free)

	# Expanding base dust ring (3-frame horizontal strip)
	var base_tex: Texture2D = _load_tex("base.png")
	if base_tex != null:
		var base := Sprite2D.new()
		base.texture = base_tex
		base.hframes = BASE_FRAMES
		base.frame = randi() % BASE_FRAMES
		base.position = pos + Vector2(0.0, 14.0)
		base.scale = Vector2(0.55 * sc, 0.55 * sc)
		base.z_index = 17
		host.add_child(base)
		var btw := base.create_tween()
		btw.tween_property(base, "scale", Vector2(1.85 * sc, 1.32 * sc), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		btw.tween_interval(0.32)
		btw.tween_property(base, "modulate:a", 0.0, 0.52)
		btw.tween_callback(base.queue_free)

	# Rising purple mushroom stem
	var stem_tex: Texture2D = _load_tex("stem.png")
	if stem_tex != null:
		var stem := Sprite2D.new()
		stem.texture = stem_tex
		stem.position = pos + Vector2(0.0, 6.0)
		stem.offset = Vector2(0.0, -stem_tex.get_height() * 0.48)
		stem.scale = Vector2(0.58 * sc, 0.20 * sc)
		stem.z_index = 18
		host.add_child(stem)
		var stw := stem.create_tween()
		stw.tween_property(stem, "scale", Vector2(0.95 * sc, 1.05 * sc), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stw.tween_property(stem, "scale", Vector2(1.08 * sc, 1.18 * sc), 0.72)
		stw.parallel().tween_property(stem, "modulate:a", 0.0, 0.72)
		stw.tween_callback(stem.queue_free)

	# Swirling mushroom cloud top
	var top_tex: Texture2D = _load_tex("top.png")
	if top_tex != null:
		var top := Sprite2D.new()
		top.texture = top_tex
		top.position = pos + Vector2(0.0, -40.0 * sc)
		top.scale = Vector2(0.45 * sc, 0.45 * sc)
		top.z_index = 19
		host.add_child(top)
		var ttw := top.create_tween()
		ttw.tween_property(top, "position", pos + Vector2(0.0, -210.0 * sc), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ttw.parallel().tween_property(top, "scale", Vector2(1.38 * sc, 1.24 * sc), 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ttw.tween_property(top, "position", pos + Vector2(0.0, -238.0 * sc), 0.78)
		ttw.parallel().tween_property(top, "scale", Vector2(1.62 * sc, 1.44 * sc), 0.78)
		ttw.parallel().tween_property(top, "modulate:a", 0.0, 0.78)
		ttw.tween_callback(top.queue_free)

	# Classic PvZ1 "DOOM!" comic word
	var word_tex: Texture2D = _load_tex("boom_word.png")
	if word_tex != null:
		var word := Sprite2D.new()
		word.texture = word_tex
		word.position = pos + Vector2(0.0, -90.0 * sc)
		word.scale = Vector2(0.35 * sc, 0.35 * sc)
		word.z_index = 20
		host.add_child(word)
		var wtw := word.create_tween()
		wtw.tween_property(word, "scale", Vector2(1.12 * sc, 1.12 * sc), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		wtw.tween_interval(0.48)
		wtw.tween_property(word, "modulate:a", 0.0, 0.38)
		wtw.tween_callback(word.queue_free)
