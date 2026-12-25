extends RefCounted
class_name CherryBombFX

## 樱桃炸弹原版手感爆炸特效：焦痕、加色闪光与 13 帧「嘭!!」云团

const BOOM_FRAMES_PATH: String = "res://assets/pvz/plants/cherry_bomb/boom/frames.tres"

static var _boom_frames_cache: SpriteFrames = null
static var _add_mat_cache: CanvasItemMaterial = null


static func spawn_explosion(host: Node, pos: Vector2, explosion_range: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var base_scale: float = maxf(1.18, explosion_range / 118.0)

	# Ground scorch mark fading gently beneath the blast
	var scorch := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in range(20):
		var ang: float = TAU * float(i) / 20.0
		spts.append(Vector2(cos(ang) * explosion_range * 0.62, sin(ang) * explosion_range * 0.34))
	scorch.polygon = spts
	scorch.position = pos + Vector2(0.0, 12.0)
	scorch.color = Color(0.08, 0.05, 0.03, 0.42)
	scorch.z_index = -2
	host.add_child(scorch)
	var stw := scorch.create_tween()
	stw.tween_interval(1.2)
	stw.tween_property(scorch, "modulate:a", 0.0, 1.3)
	stw.tween_callback(scorch.queue_free)

	# Brief additive blast flash
	if _add_mat_cache == null:
		_add_mat_cache = CanvasItemMaterial.new()
		_add_mat_cache.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var flash := Polygon2D.new()
	var fpts := PackedVector2Array()
	for i in range(18):
		var ang: float = TAU * float(i) / 18.0
		fpts.append(Vector2(cos(ang) * explosion_range * 0.85, sin(ang) * explosion_range * 0.68))
	flash.polygon = fpts
	flash.position = pos
	flash.color = Color(1.0, 0.94, 0.66, 0.68)
	flash.scale = Vector2(0.45, 0.45)
	flash.z_index = 17
	flash.material = _add_mat_cache
	host.add_child(flash)
	var ftw := flash.create_tween()
	ftw.tween_property(flash, "scale", Vector2(1.08, 1.08), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ftw.parallel().tween_property(flash, "modulate:a", 0.0, 0.26)
	ftw.tween_callback(flash.queue_free)

	# Authentic PvZ1 13-frame animated "嘭!!" cloud played at relaxed ~11 fps (~1.18s)
	if _boom_frames_cache == null and ResourceLoader.exists(BOOM_FRAMES_PATH):
		_boom_frames_cache = load(BOOM_FRAMES_PATH) as SpriteFrames
	if _boom_frames_cache != null and _boom_frames_cache.has_animation("boom"):
		var boom := AnimatedSprite2D.new()
		boom.sprite_frames = _boom_frames_cache
		boom.animation = &"boom"
		boom.speed_scale = 0.55
		boom.position = pos
		boom.z_index = 18
		boom.scale = Vector2(base_scale * 0.78, base_scale * 0.78)
		host.add_child(boom)
		boom.play(&"boom")
		var btw := boom.create_tween()
		btw.tween_property(boom, "scale", Vector2(base_scale * 1.08, base_scale * 1.08), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		btw.tween_property(boom, "scale", Vector2(base_scale * 1.18, base_scale * 1.18), 1.04)
		btw.parallel().tween_property(boom, "position", pos + Vector2(0.0, -14.0), 1.04)
		boom.animation_finished.connect(boom.queue_free)
		return

	var fallback := Sprite2D.new()
	fallback.texture = VisualAssets.get_texture("res://assets/effects/boom.png")
	fallback.position = pos
	fallback.z_index = 18
	fallback.scale = Vector2(base_scale * 0.45, base_scale * 0.45)
	host.add_child(fallback)
	var tw := fallback.create_tween()
	tw.tween_property(fallback, "scale", Vector2(base_scale * 1.25, base_scale * 1.25), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.28)
	tw.tween_property(fallback, "modulate:a", 0.0, 0.55)
	tw.tween_callback(fallback.queue_free)
