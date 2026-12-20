extends RefCounted
class_name YetiDeathFX

## 宝藏雪人专属死亡动画助手：保留雪人毛绒外形 + 原版断头弹跳 + 朝向倒地（不回退普通僵尸）


class _YetiFallBody extends Sprite2D:
	var dir_x: float = -1.0
	var is_flip_h: bool = false
	var _phase: int = 0
	var _timer: float = 0.0

	func _ready() -> void:
		z_index = 4
		flip_h = is_flip_h

	func _process(delta: float) -> void:
		_timer += delta
		if _phase == 0:
			position.x += dir_x * 26.0 * delta
			var pr := clampf(_timer / 0.34, 0.0, 1.0)
			# 面朝左(dir_x=-1)时向后/左倾倒(rotation减小); 逃跑面朝右(flip_h=true, dir_x=1)时向右倒地(rotation增大)
			rotation = lerpf(0.0, 1.48 * dir_x, pr * pr)
			position.y += 28.0 * delta * pr
			if pr >= 1.0:
				_phase = 1
				_timer = 0.0
		elif _phase == 1:
			if _timer >= 0.32:
				var ft := (_timer - 0.32) / 0.35
				modulate.a = clampf(1.0 - ft, 0.0, 1.0)
				if ft >= 1.0:
					queue_free()


static func spawn_yeti_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, tint: Color, z_scale: Vector2, sprite_pos: Vector2, sprite_scale: Vector2, flip_h: bool, head_tex: Texture2D) -> void:
	if parent == null:
		return
	var use_tex := frame_tex
	if use_tex == null:
		var sf := ZombieVisualAssets.get_zombie_frames("yeti_treasure")
		if sf != null and sf.has_animation("walk") and sf.get_frame_count("walk") > 0:
			use_tex = sf.get_frame_texture("walk", 0)
	var eff_scale := sprite_scale * z_scale
	var dir_x := 1.0 if flip_h else -1.0

	var body := _YetiFallBody.new()
	body.texture = use_tex
	body.is_flip_h = flip_h
	body.dir_x = dir_x
	body.modulate = tint
	body.scale = eff_scale
	body.position = world_pos + Vector2(sprite_pos.x * (-dir_x), sprite_pos.y) * z_scale
	parent.add_child(body)

	if head_tex != null:
		var head := Sprite2D.new()
		head.texture = head_tex
		head.flip_h = flip_h
		head.modulate = tint
		head.scale = z_scale * 0.78
		head.position = world_pos + Vector2(-6.0 * (-dir_x), -46.0) * z_scale
		head.z_index = 6
		parent.add_child(head)
		var tw := head.create_tween()
		tw.tween_property(head, "position", head.position + Vector2(46.0 * dir_x, 76.0), 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(head, "rotation", 4.5 * dir_x, 0.50)
		tw.tween_interval(0.25)
		tw.tween_property(head, "modulate:a", 0.0, 0.28)
		tw.tween_callback(head.queue_free)
