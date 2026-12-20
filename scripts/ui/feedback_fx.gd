extends RefCounted
class_name FeedbackFX

## 全局战斗与 UI 手感反馈工具
## 提供安全基准点震屏、上浮飘字、波纹扩散环、受击火花与 HUD 脉冲动画


static func shake_node(node: Node2D, intensity: float = 5.0, duration: float = 0.18) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var cam := node.get_tree().get_first_node_in_group("battle_camera") as BattleCamera
	if cam != null and is_instance_valid(cam) and node.is_in_group("game_manager"):
		cam.shake_scalar(intensity, duration)
		return
	var base_pos: Vector2 = node.get_meta("_fx_base_pos") if node.has_meta("_fx_base_pos") else node.position
	node.set_meta("_fx_base_pos", base_pos)

	var tw := node.create_tween()
	var steps: int = 4
	var step_t: float = duration / float(steps)
	for i in range(steps):
		var decay: float = 1.0 - float(i) / float(steps)
		var offset := Vector2(randf_range(-intensity, intensity), randf_range(-intensity * 0.75, intensity * 0.75)) * decay
		tw.tween_property(node, "position", base_pos + offset, step_t)
	tw.tween_property(node, "position", base_pos, step_t * 0.6)


static func spawn_floating_text(parent: Node, pos: Vector2, text: String, col: Color, font_size: int = 16, z: int = 55) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var lbl := Label.new()
	lbl.position = pos + Vector2(-48.0, -14.0)
	lbl.custom_minimum_size = Vector2(96.0, 26.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = text
	lbl.z_index = z
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	FontStyles.apply_title(lbl)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	parent.add_child(lbl)

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 30.0, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.56)
	tw.chain().tween_callback(lbl.queue_free)


static func spawn_ring_burst(parent: Node, pos: Vector2, col: Color, max_radius: float = 48.0, duration: float = 0.28) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ring := _RingBurstNode.new()
	ring.position = pos
	ring.ring_color = col
	ring.max_radius = max_radius
	ring.duration = duration
	ring.z_index = 42
	parent.add_child(ring)


static func spawn_hit_spark(parent: Node, pos: Vector2, col: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var spark := _HitSparkNode.new()
	spark.position = pos
	spark.spark_color = col
	spark.z_index = 44
	parent.add_child(spark)


static func spawn_muzzle_puff(parent: Node, pos: Vector2, dir: Vector2, col: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var puff := _MuzzlePuffNode.new()
	puff.position = pos
	puff.aim_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	puff.puff_color = col
	puff.z_index = 4
	parent.add_child(puff)


static func spawn_solar_bolt(parent: Node, target_pos: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var bolt := _SolarBoltNode.new()
	bolt.target_pos = target_pos; bolt.z_index = 46
	var cur := Vector2(target_pos.x + randf_range(-24.0, 24.0), 0.0)
	var main_pts: Array[Vector2] = [cur]
	for i in range(6):
		var py := lerpf(0.0, target_pos.y, float(i + 1) / 6.0)
		var jitter := 0.0 if i == 5 else randf_range(-30.0, 30.0)
		cur = Vector2(lerpf(cur.x, target_pos.x, 0.45) + jitter, py)
		if i == 5: cur = target_pos
		main_pts.append(cur)
		if i in [2, 4]:
			var b1 := cur + Vector2(randf_range(-46.0, 46.0), 38.0)
			bolt.branches.append([cur, b1, b1 + Vector2(randf_range(-28.0, 28.0), 34.0)])
	bolt.main_pts = main_pts
	parent.add_child(bolt)


static func pulse_control(ctrl: Control, peak: float = 1.12) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := ctrl.create_tween()
	tw.tween_property(ctrl, "scale", Vector2(peak, peak), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.12)


static func spawn_buff_banner(parent: Node, title: String, detail: String, accent: Color = Color(1.0, 0.88, 0.32), icon_tex: Texture2D = null) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var banner := Panel.new()
	banner.position = Vector2(410.0, 76.0); banner.size = Vector2(460.0, 58.0)
	banner.z_index = 90; banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.pivot_offset = banner.size * 0.5
	var sb := VisualAssets.make_wood_panel_style(Color(0.14, 0.10, 0.06, 0.96), accent)
	sb.set_border_width_all(2); sb.set_corner_radius_all(10)
	banner.add_theme_stylebox_override("panel", sb)
	if icon_tex != null:
		var ico := TextureRect.new()
		ico.position = Vector2(12.0, 11.0); ico.size = Vector2(36.0, 36.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = icon_tex
		banner.add_child(ico)
	var tx := 56.0 if icon_tex != null else 16.0
	var t_lbl := Label.new()
	t_lbl.position = Vector2(tx, 6.0); t_lbl.size = Vector2(444.0 - tx, 24.0)
	t_lbl.text = title; t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override("font_size", 16); t_lbl.add_theme_color_override("font_color", accent)
	FontStyles.apply_title(t_lbl)
	banner.add_child(t_lbl)
	var d_lbl := Label.new()
	d_lbl.position = Vector2(tx, 30.0); d_lbl.size = Vector2(444.0 - tx, 22.0)
	d_lbl.text = detail; d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_lbl.add_theme_font_size_override("font_size", 12); d_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.88))
	FontStyles.apply_body(d_lbl)
	banner.add_child(d_lbl)
	parent.add_child(banner)
	banner.scale = Vector2(0.82, 0.82); banner.modulate.a = 0.0
	Sfx.play("relic_gain", 0.04, -4.0)
	var tw := banner.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.14)
	tw.parallel().tween_property(banner, "scale", Vector2(1.03, 1.03), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(1.15)
	tw.tween_property(banner, "position:y", 52.0, 0.28)
	tw.parallel().tween_property(banner, "modulate:a", 0.0, 0.28)
	tw.tween_callback(banner.queue_free)


static func create_toast_label(parent: Node) -> Label:
	var lbl := Label.new()
	lbl.position = Vector2(360, 636)
	lbl.size = Vector2(560, 34)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.visible = false
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	lbl.add_theme_constant_override("outline_size", 4)
	parent.add_child(lbl)
	return lbl


static func create_env_banner(parent: Node) -> Dictionary:
	var panel := Panel.new()
	panel.position = Vector2(310, 86)
	panel.size = Vector2(660, 44)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.14, 0.24, 0.90), Color(0.45, 0.78, 0.98, 0.95)))
	parent.add_child(panel)
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0))
	panel.add_child(lbl)
	return {"panel": panel, "label": lbl}


class _RingBurstNode extends Node2D:
	var ring_color: Color = Color(0.65, 1.0, 0.45, 0.9)
	var max_radius: float = 48.0
	var duration: float = 0.28
	var elapsed: float = 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 2.0)
		var r: float = lerpf(10.0, max_radius, eased)
		var c := ring_color
		c.a = ring_color.a * (1.0 - t)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, c, maxf(1.5, 4.0 * (1.0 - t)))


class _HitSparkNode extends Node2D:
	var spark_color: Color = Color(0.55, 1.0, 0.45, 1.0)
	var elapsed: float = 0.0
	var duration: float = 0.16

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var c := spark_color
		c.a = 1.0 - t
		var r: float = lerpf(4.0, 16.0, t)
		for i in range(6):
			var ang: float = float(i) * TAU / 6.0 + 0.3
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(dir * (r * 0.3), dir * r, c, 2.2)
		draw_circle(Vector2.ZERO, lerpf(6.0, 1.5, t), Color(1.0, 1.0, 1.0, 1.0 - t))


class _MuzzlePuffNode extends Node2D:
	var aim_dir: Vector2 = Vector2.RIGHT
	var puff_color: Color = Color(0.55, 1.0, 0.45, 1.0)
	var elapsed: float = 0.0
	var duration: float = 0.14

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var alpha: float = (1.0 - t) * 0.85
		var ring_c := Color(puff_color.r, puff_color.g, puff_color.b, alpha * 0.65)
		var ring_r: float = lerpf(3.0, 11.0, t)
		draw_arc(aim_dir * (3.0 + t * 5.0), ring_r, 0.0, TAU, 16, ring_c, maxf(1.0, 2.2 * (1.0 - t)))
		var perp := Vector2(-aim_dir.y, aim_dir.x)
		for offset_y in [-0.28, 0.0, 0.28]:
			var shot_v: Vector2 = (aim_dir + perp * offset_y).normalized()
			var p: Vector2 = shot_v * lerpf(2.0, 16.0 if offset_y == 0.0 else 12.0, t)
			var dot_c := Color(1.0, 1.0, 1.0, alpha) if offset_y == 0.0 else Color(puff_color.r, puff_color.g, puff_color.b, alpha)
			draw_circle(p, lerpf(3.2, 1.0, t), dot_c)


class _SolarBoltNode extends Node2D:
	var main_pts: Array[Vector2] = []
	var branches: Array = []
	var target_pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	const DUR := 0.34

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= DUR: queue_free(); return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(elapsed / DUR, 0.0, 1.0)
		var flick := (0.65 + 0.35 * sin(elapsed * 70.0)) * (1.0 - t)
		if flick <= 0.01 or main_pts.size() < 2: return
		draw_circle(target_pos, lerpf(46.0, 14.0, t), Color(1.0, 0.92, 0.38, flick * 0.42))
		for i in range(main_pts.size() - 1):
			draw_line(main_pts[i], main_pts[i + 1], Color(1.0, 0.78, 0.16, flick * 0.45), 13.0)
			draw_line(main_pts[i], main_pts[i + 1], Color(1.0, 0.92, 0.42, flick * 0.85), 6.2)
			draw_line(main_pts[i], main_pts[i + 1], Color(1.0, 0.99, 0.92, flick), 2.6)
		for b_v in branches:
			var arr: Array = b_v as Array
			for j in range(arr.size() - 1):
				draw_line(arr[j], arr[j + 1], Color(1.0, 0.86, 0.28, flick * 0.55), 3.6)
				draw_line(arr[j], arr[j + 1], Color(1.0, 0.98, 0.82, flick * 0.85), 1.5)
