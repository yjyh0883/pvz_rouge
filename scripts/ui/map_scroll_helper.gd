extends RefCounted
class_name MapScrollHelper

## 路线图横向滚动容器、统一手势分离、惯性减速与可打断自动聚焦助手

const WHEEL_STEP: float = 112.0
const AUTO_SCROLL_SEC: float = 0.24


static func setup(
	container: Control,
	path_layer: Control,
	nodes_layer: Control,
	on_bg_click: Callable = Callable(),
	on_scroll_changed: Callable = Callable()
) -> ScrollContainer:
	if container == null or path_layer == null or nodes_layer == null:
		return null
	var existing: ScrollContainer = container.get_node_or_null("MapScroll") as ScrollContainer
	if existing != null:
		return existing
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "MapScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if PlatformProfile.is_touch_ui() else ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = false
	container.add_child(scroll)

	var canvas: Control = Control.new()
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

	var gest: TouchScrollGestureController = TouchScrollGestureController.attach(scroll, "horizontal", false)
	if gest != null:
		gest.on_empty_tap = on_bg_click
		gest.on_user_interact = func() -> void: cancel_auto_scroll(container)
		gest.on_press_visual = func(btn: Control, down: bool) -> void: MapNodeVisualHelper.apply_press_scale(btn, down)

	if on_scroll_changed.is_valid():
		var hbar: ScrollBar = scroll.get_h_scroll_bar()
		if hbar != null:
			hbar.value_changed.connect(func(_v: float) -> void: on_scroll_changed.call())
	return scroll


static func sync_scroll_mode(container: Control) -> void:
	var sc: ScrollContainer = get_scroll(container)
	if sc == null:
		return
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if PlatformProfile.is_touch_ui() else ScrollContainer.SCROLL_MODE_AUTO


static func resize_canvas(container: Control, canvas_size: Vector2) -> void:
	var canvas: Control = get_canvas(container)
	if canvas == null:
		return
	canvas.custom_minimum_size = canvas_size
	canvas.size = canvas_size
	for ch: Node in canvas.get_children():
		if ch is Control:
			(ch as Control).size = canvas_size


static func get_scroll(container: Control) -> ScrollContainer:
	return container.get_node_or_null("MapScroll") as ScrollContainer if container != null else null


static func get_canvas(container: Control) -> Control:
	var sc: ScrollContainer = get_scroll(container)
	return sc.get_node_or_null("MapCanvas") as Control if sc != null else null


static func get_gesture(container: Control) -> TouchScrollGestureController:
	var sc: ScrollContainer = get_scroll(container)
	return sc.get_node_or_null(TouchScrollGestureController.NODE_NAME) as TouchScrollGestureController if sc != null else null


static func get_max_scroll(container: Control) -> int:
	var sc: ScrollContainer = get_scroll(container)
	var canvas: Control = get_canvas(container)
	if sc == null or canvas == null:
		return 0
	var view_w: float = sc.size.x if sc.size.x > 0.0 else (container.size.x if container.size.x > 0.0 else 828.0)
	return maxi(0, int(ceilf(canvas.size.x - view_w)))


static func is_auto_scrolling(container: Control) -> bool:
	var sc: ScrollContainer = get_scroll(container)
	if sc == null or not sc.has_meta("_scroll_tween"):
		return false
	var tw: Variant = sc.get_meta("_scroll_tween")
	return tw is Tween and (tw as Tween).is_valid() and (tw as Tween).is_running()


static func cancel_auto_scroll(container: Control) -> void:
	var sc: ScrollContainer = get_scroll(container)
	if sc == null or not sc.has_meta("_scroll_tween"):
		return
	var tw: Variant = sc.get_meta("_scroll_tween")
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	sc.remove_meta("_scroll_tween")


static func focus_on_x(container: Control, target_x: float, animated: bool = false, ratio: float = 0.28) -> void:
	var sc: ScrollContainer = get_scroll(container)
	var canvas: Control = get_canvas(container)
	if sc == null or canvas == null:
		return
	var view_w: float = sc.size.x if sc.size.x > 0.0 else (container.size.x if container.size.x > 0.0 else 828.0)
	var max_sx: int = maxi(0, int(ceilf(canvas.size.x - view_w)))
	var target_sx: int = clampi(int(round(target_x - view_w * ratio)), 0, max_sx)
	cancel_auto_scroll(container)
	var gest: TouchScrollGestureController = get_gesture(container)
	if gest != null:
		gest.stop_inertia()
	if animated and sc.is_inside_tree() and absi(sc.scroll_horizontal - target_sx) > 2:
		var tw: Tween = sc.create_tween()
		tw.tween_property(sc, "scroll_horizontal", target_sx, AUTO_SCROLL_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.finished.connect(func() -> void:
			if is_instance_valid(sc) and sc.has_meta("_scroll_tween") and sc.get_meta("_scroll_tween") == tw:
				sc.remove_meta("_scroll_tween")
		)
		sc.set_meta("_scroll_tween", tw)
	else:
		sc.scroll_horizontal = target_sx


static func ensure_x_visible(container: Control, target_x: float, animated: bool = true, margin_l: float = 72.0, margin_r: float = 72.0) -> void:
	var sc: ScrollContainer = get_scroll(container)
	if sc == null:
		return
	var view_w: float = sc.size.x if sc.size.x > 0.0 else (container.size.x if container.size.x > 0.0 else 828.0)
	var sx: float = float(sc.scroll_horizontal)
	if target_x >= sx + margin_l and target_x <= sx + view_w - margin_r:
		return
	focus_on_x(container, target_x, animated, 0.28)


static func _on_canvas_gui_input(event: InputEvent, scroll: ScrollContainer, canvas: Control = null, on_bg_click: Callable = Callable()) -> void:
	if scroll == null:
		return
	# 移动端真实运行态统一由 TouchScrollGestureController 接管，避免双滚动冲突。
	# 保留 2 参数直调（canvas == null）以兼容旧单元测试 AM-9。
	if PlatformProfile.is_touch_ui() and canvas != null:
		return
	var host: Control = scroll.get_parent() as Control
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if host != null: cancel_auto_scroll(host)
			scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - int(WHEEL_STEP))
			scroll.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if host != null: cancel_auto_scroll(host)
			scroll.scroll_horizontal += int(WHEEL_STEP)
			scroll.accept_event()
		elif canvas != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if host != null: cancel_auto_scroll(host)
				canvas.set_meta("_press_pos", mb.global_position)
			elif canvas.has_meta("_press_pos"):
				var start_p: Vector2 = canvas.get_meta("_press_pos") as Vector2
				canvas.remove_meta("_press_pos")
				if mb.global_position.distance_to(start_p) < 10.0 and on_bg_click.is_valid():
					on_bg_click.call()
	elif canvas != null and event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if host != null: cancel_auto_scroll(host)
			canvas.set_meta("_touch_pos", st.position)
		elif canvas.has_meta("_touch_pos"):
			var start_t: Vector2 = canvas.get_meta("_touch_pos") as Vector2
			canvas.remove_meta("_touch_pos")
			if st.position.distance_to(start_t) < 12.0 and on_bg_click.is_valid():
				on_bg_click.call()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if host != null: cancel_auto_scroll(host)
		scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - int(round(drag.relative.x)))
		scroll.accept_event()
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			if host != null: cancel_auto_scroll(host)
			scroll.scroll_horizontal = maxi(0, scroll.scroll_horizontal - int(round(mm.relative.x)))
			scroll.accept_event()
