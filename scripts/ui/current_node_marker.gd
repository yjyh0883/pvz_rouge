extends RefCounted

## 路线图"当前节点"标记：脉冲光环 + 顶部浮动箭头
## 从 LevelSelectUI 拆出，既复用得清爽，也让 level_select_ui.gd 守住 300 行约束
## 不注册 class_name：由引用方 preload，避免依赖全局类缓存与潜在的重名冲突


static func add_to(container: Control, center: Vector2, node_size: Vector2) -> void:
	var ring := Panel.new()
	ring.name = "CurrentMarkerRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_size := node_size + Vector2(18, 18)
	ring.position = center - ring_size * 0.5
	ring.size = ring_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.30, 1.0, 0.42, 0.12)
	sb.set_corner_radius_all(int(ring_size.x * 0.5))
	sb.set_border_width_all(3)
	sb.border_color = Color(0.55, 1.0, 0.62, 0.95)
	sb.set_expand_margin_all(2.0)
	ring.add_theme_stylebox_override("panel", sb)
	container.add_child(ring)
	var tw := ring.create_tween().set_loops()
	tw.tween_property(ring, "modulate:a", 0.28, 0.75).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ring, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE)

	var arrow := Label.new()
	arrow.name = "CurrentMarkerArrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.text = "▼"
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.size = Vector2(node_size.x, 20)
	arrow.position = Vector2(center.x - node_size.x * 0.5, center.y - node_size.y * 0.5 - 22)
	arrow.set_meta("_base_y", arrow.position.y)
	arrow.add_theme_font_size_override("font_size", 20)
	arrow.add_theme_color_override("font_color", Color(0.55, 1.0, 0.62, 1.0))
	arrow.add_theme_color_override("font_outline_color", Color(0.04, 0.16, 0.06, 1.0))
	arrow.add_theme_constant_override("outline_size", 5)
	container.add_child(arrow)
	var tw2 := arrow.create_tween().set_loops()
	tw2.tween_property(arrow, "position:y", arrow.position.y - 6.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw2.tween_property(arrow, "position:y", arrow.position.y, 0.7).set_trans(Tween.TRANS_SINE)
	arrow.set_meta("_bob_tw", tw2)


static func reposition(container: Control, center: Vector2, node_size: Vector2) -> void:
	if container == null:
		return
	var ring := container.get_node_or_null("CurrentMarkerRing") as Control
	if ring != null:
		var ring_size := node_size + Vector2(18, 18)
		ring.position = center - ring_size * 0.5
		ring.size = ring_size
	var arrow := container.get_node_or_null("CurrentMarkerArrow") as Control
	if arrow != null:
		arrow.position.x = center.x - node_size.x * 0.5
		var base_y := center.y - node_size.y * 0.5 - 22.0
		var prev_y := float(arrow.get_meta("_base_y", base_y))
		if not is_equal_approx(prev_y, base_y):
			arrow.set_meta("_base_y", base_y)
			if arrow.has_meta("_bob_tw"):
				var old_tw: Variant = arrow.get_meta("_bob_tw")
				if old_tw is Tween and (old_tw as Tween).is_valid():
					(old_tw as Tween).kill()
			arrow.position.y = base_y
			var tw := arrow.create_tween().set_loops()
			tw.tween_property(arrow, "position:y", base_y - 6.0, 0.7).set_trans(Tween.TRANS_SINE)
			tw.tween_property(arrow, "position:y", base_y, 0.7).set_trans(Tween.TRANS_SINE)
			arrow.set_meta("_bob_tw", tw)