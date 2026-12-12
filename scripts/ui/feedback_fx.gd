extends RefCounted
class_name FeedbackFX

## 全局战斗与 UI 手感反馈工具
## 提供安全基准点震屏、上浮飘字、波纹扩散环、受击火花与 HUD 脉冲动画


static func shake_node(node: Node2D, intensity: float = 5.0, duration: float = 0.18) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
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


static func pulse_control(ctrl: Control, peak: float = 1.12) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := ctrl.create_tween()
	tw.tween_property(ctrl, "scale", Vector2(peak, peak), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.12)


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
