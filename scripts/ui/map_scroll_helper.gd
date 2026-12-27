extends RefCounted
class_name MapScrollHelper

## 路线图横向滚动容器与鼠标拖拽/滚轮/自动聚焦助手（保持 map_container 尺寸与图层引用不变）

const WHEEL_STEP := 112.0


static func setup(container: Control, path_layer: Control, nodes_layer: Control, on_bg_click: Callable = Callable()) -> ScrollContainer:
	if container == null or path_layer == null or nodes_layer == null:
		return null
	var existing := container.get_node_or_null("MapScroll") as ScrollContainer
	if existing != null:
		return existing
	var scroll := ScrollContainer.new()
	scroll.name = "MapScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = false
	container.add_child(scroll)

	var canvas := Control.new()
	canvas.name = "MapCanvas"
	canvas.custom_minimum_size = container.size if container.size.x > 0.0 else Vector2(828.0, 568.0)
	canvas.size = canvas.custom_minimum_size
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(canvas)

	container.remove_child(path_layer)
	container.remove_child(nodes_layer)
	canvas.add_child(path_layer)
	canvas.add_child(nodes_layer)
	path_layer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	nodes_layer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	canvas.gui_input.connect(_on_canvas_gui_input.bind(scroll, canvas, on_bg_click))
	return scroll


static func resize_canvas(container: Control, canvas_size: Vector2) -> void:
	var canvas := get_canvas(container)
	if canvas == null:
		return
	canvas.custom_minimum_size = canvas_size
	canvas.size = canvas_size
	for ch in canvas.get_children():
		if ch is Control:
			(ch as Control).size = canvas_size


static func get_scroll(container: Control) -> ScrollContainer:
	return container.get_node_or_null("MapScroll") as ScrollContainer if container != null else null


static func get_canvas(container: Control) -> Control:
	var sc := get_scroll(container)
	return sc.get_node_or_null("MapCanvas") as Control if sc != null else null


static func focus_on_x(container: Control, target_x: float) -> void:
	var sc := get_scroll(container)
	var canvas := get_canvas(container)
	if sc == null or canvas == null:
		return
	var view_w := sc.size.x if sc.size.x > 0.0 else (container.size.x if container.size.x > 0.0 else 828.0)
	var max_sx := maxi(0, int(ceilf(canvas.size.x - view_w)))
	sc.scroll_horizontal = clampi(int(round(target_x - view_w * 0.28)), 0, max_sx)


static func _on_canvas_gui_input(event: InputEvent, scroll: ScrollContainer, canvas: Control = null, on_bg_click: Callable = Callable()) -> void:
	if scroll == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - int(WHEEL_STEP))
			scroll.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll.scroll_horizontal += int(WHEEL_STEP)
			scroll.accept_event()
		elif canvas != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				canvas.set_meta("_press_pos", mb.global_position)
			elif canvas.has_meta("_press_pos"):
				var start_p: Vector2 = canvas.get_meta("_press_pos") as Vector2
				canvas.remove_meta("_press_pos")
				if mb.global_position.distance_to(start_p) < 10.0 and on_bg_click.is_valid():
					on_bg_click.call()
	elif canvas != null and event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			canvas.set_meta("_touch_pos", st.position)
		elif canvas.has_meta("_touch_pos"):
			var start_t: Vector2 = canvas.get_meta("_touch_pos") as Vector2
			canvas.remove_meta("_touch_pos")
			if st.position.distance_to(start_t) < 12.0 and on_bg_click.is_valid():
				on_bg_click.call()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - int(round(drag.relative.x)))
		scroll.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - int(round(mm.relative.x)))
			scroll.accept_event()
