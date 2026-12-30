extends Node
class_name TouchScrollGestureController

## 移动端通用滑动/点击手势分离控制器（零 Autoload 静态引用，<=300 行）
## 滑动浏览与点击选择严格互斥，防止拖动惯性、多指误触与弹窗穿透。

const TAP_SLOP: float = 12.0
const MAX_VELOCITY: float = 1200.0
const FRICTION: float = 11.0
const MAX_INERTIA_SEC: float = 0.45
const INERTIA_TAP_BLOCK_VEL: float = 20.0
const NODE_NAME: String = "TouchScrollGesture"

var scroll: ScrollContainer = null
var axis: String = "vertical"
var forward_ancestor_tap: bool = false
var on_empty_tap: Callable = Callable()
var on_user_interact: Callable = Callable()
var on_press_visual: Callable = Callable()

var _pointer: int = -2
var _ignored_contacts: Dictionary = {}
var _suppress_inertia: bool = false
var _origin: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _candidate_btn: BaseButton = null
var _scrolling: bool = false
var _cancel_tap: bool = false
var _velocity: float = 0.0
var _offset: float = 0.0
var _last_move_ms: int = 0
var _inertia_left: float = 0.0

static func attach(sc: ScrollContainer, scroll_axis: String = "vertical", fwd_ancestor_tap: bool = false) -> TouchScrollGestureController:
	if sc == null: return null
	var existing: TouchScrollGestureController = sc.get_node_or_null(NODE_NAME) as TouchScrollGestureController
	if existing != null: return existing
	sc.follow_focus = false; sc.scroll_deadzone = int(TAP_SLOP)
	var ctrl: TouchScrollGestureController = TouchScrollGestureController.new()
	ctrl.name = NODE_NAME; ctrl.scroll = sc; ctrl.axis = scroll_axis; ctrl.forward_ancestor_tap = fwd_ancestor_tap
	sc.visibility_changed.connect(ctrl.cancel); ctrl.set_process(false); sc.add_child(ctrl)
	return ctrl

func _release_press_visual() -> void:
	if _candidate_btn != null and is_instance_valid(_candidate_btn) and on_press_visual.is_valid():
		on_press_visual.call(_candidate_btn, false)

func stop_inertia() -> void:
	_velocity = 0.0; _inertia_left = 0.0
	set_process(false)

func cancel() -> void:
	_release_press_visual()
	_pointer = -2; _suppress_inertia = false; _candidate_btn = null
	_scrolling = false; _cancel_tap = true; _velocity = 0.0; _inertia_left = 0.0
	set_process(false)

func _active() -> bool:
	return PlatformProfile.is_touch_ui() and is_instance_valid(scroll) and scroll.is_visible_in_tree()

func _max_scroll() -> float:
	if not is_instance_valid(scroll): return 0.0
	var bar: ScrollBar = scroll.get_v_scroll_bar() if axis == "vertical" else scroll.get_h_scroll_bar()
	if bar != null and bar.max_value > 0.0:
		return maxf(0.0, bar.max_value - bar.page)
	if scroll.get_child_count() > 0 and scroll.get_child(0) is Control:
		var ch: Control = scroll.get_child(0) as Control
		var ch_sz: float = ch.size.y if axis == "vertical" else ch.size.x
		var vp_sz: float = scroll.size.y if axis == "vertical" else scroll.size.x
		return maxf(0.0, ch_sz - vp_sz)
	return 0.0

func _get_scroll_pos() -> float:
	return float(scroll.scroll_vertical) if axis == "vertical" else float(scroll.scroll_horizontal)

func _set_scroll_pos(value: float) -> void:
	_offset = clampf(value, 0.0, _max_scroll())
	if axis == "vertical": scroll.scroll_vertical = int(round(_offset))
	else: scroll.scroll_horizontal = int(round(_offset))

func _has_ancestor_touch_scroll() -> bool:
	var p: Node = scroll.get_parent()
	while p != null:
		if p is ScrollContainer and p.get_node_or_null(NODE_NAME) != null: return true
		p = p.get_parent()
	return false

func _has_blocking_control_at(node: Node, pos: Vector2) -> bool:
	if node == null or node.is_queued_for_deletion(): return false
	if node is Control:
		var c: Control = node as Control
		if not c.visible: return false
		var has_pt: bool = c.get_global_rect().has_point(pos)
		if c.clip_contents and not has_pt: return false
		if has_pt and c.mouse_filter == Control.MOUSE_FILTER_STOP: return true
	for ch: Node in node.get_children():
		if _has_blocking_control_at(ch, pos): return true
	return false

func _is_occluded_at(pos: Vector2) -> bool:
	var my_layer: int = 0
	var layer_node: Node = scroll.get_parent()
	while layer_node != null:
		if layer_node is CanvasLayer: my_layer = (layer_node as CanvasLayer).layer; break
		layer_node = layer_node.get_parent()
	var vp: Viewport = scroll.get_viewport()
	var hosts: Array[Node] = []
	if vp != null:
		hosts.append(vp)
		var tree: SceneTree = scroll.get_tree()
		if tree != null and tree.root != null and tree.root != vp: hosts.append(tree.root)
	for host: Node in hosts:
		for ch: Node in host.get_children():
			if ch is CanvasLayer and not ch.is_queued_for_deletion():
				var cl: CanvasLayer = ch as CanvasLayer
				if cl.visible and cl.layer > my_layer and _has_blocking_control_at(cl, pos): return true
	var cur: Node = scroll
	var par: Node = cur.get_parent()
	while par != null and not (par is CanvasLayer) and not (par is Viewport):
		if cur is Control:
			var cc: Control = cur as Control
			var cur_idx: int = cc.get_index()
			for sib: Node in par.get_children():
				if sib == cur or sib.is_queued_for_deletion() or not (sib is Control): continue
				var sc: Control = sib as Control
				if not sc.visible: continue
				if (sc.z_index > cc.z_index or (sc.z_index == cc.z_index and sc.get_index() > cur_idx)) and _has_blocking_control_at(sc, pos): return true
		cur = par; par = cur.get_parent()
	return false

func _find_non_button_interactive_at(node: Node, pos: Vector2) -> bool:
	var children: Array[Node] = node.get_children()
	for i: int in range(children.size() - 1, -1, -1):
		var ch: Node = children[i]
		if ch.is_queued_for_deletion() or not (ch is Control): continue
		var c: Control = ch as Control
		if not c.visible: continue
		var has_pt: bool = c.get_global_rect().has_point(pos)
		if c.clip_contents and not has_pt: continue
		if has_pt and (c is LineEdit or c is TextEdit or (c is Range and not (c is ScrollBar))): return true
		if _find_non_button_interactive_at(c, pos): return true
	return false

func _find_button_in_subtree(node: Node, pos: Vector2) -> BaseButton:
	var children: Array[Node] = node.get_children()
	for i: int in range(children.size() - 1, -1, -1):
		var ch: Node = children[i]
		if ch.is_queued_for_deletion() or not (ch is Control): continue
		var c: Control = ch as Control
		if not c.visible: continue
		var has_pt: bool = c.get_global_rect().has_point(pos)
		if c.clip_contents and not has_pt: continue
		var deep: BaseButton = _find_button_in_subtree(c, pos)
		if deep != null: return deep
		if has_pt and c is BaseButton: return c as BaseButton
	return null

func _find_target_button(pos: Vector2) -> BaseButton:
	var inside: BaseButton = _find_button_in_subtree(scroll, pos)
	if inside != null: return inside
	if forward_ancestor_tap:
		var p: Node = scroll.get_parent()
		while p != null:
			if p is BaseButton and (p as Control).get_global_rect().has_point(pos): return p as BaseButton
			p = p.get_parent()
	return null

func _begin(index: int, pos: Vector2) -> bool:
	if _pointer != -2 or not _ignored_contacts.is_empty():
		if index != _pointer: _ignored_contacts[index] = true
		_release_press_visual()
		_cancel_tap = true; _suppress_inertia = true; _velocity = 0.0
		return true
	if not scroll.get_global_rect().has_point(pos) or _is_occluded_at(pos):
		cancel(); return false
	if forward_ancestor_tap and _max_scroll() <= 1.0 and _has_ancestor_touch_scroll(): return false
	if _find_non_button_interactive_at(scroll, pos): return false
	if on_user_interact.is_valid(): on_user_interact.call()
	var was_moving: bool = _inertia_left > 0.0 and absf(_velocity) > INERTIA_TAP_BLOCK_VEL
	cancel()
	_pointer = index; _origin = pos; _last = pos; _offset = _get_scroll_pos()
	_candidate_btn = _find_target_button(pos); _cancel_tap = was_moving; _last_move_ms = Time.get_ticks_msec()
	if not was_moving and _candidate_btn != null and on_press_visual.is_valid():
		on_press_visual.call(_candidate_btn, true)
	return true

func _move(index: int, pos: Vector2) -> bool:
	if _pointer != index: return _ignored_contacts.has(index) or _pointer != -2
	var total: Vector2 = pos - _origin; var step: Vector2 = pos - _last
	var primary_total: float = total.y if axis == "vertical" else total.x
	var primary_step: float = step.y if axis == "vertical" else step.x
	var now: int = Time.get_ticks_msec()
	var dt: float = clampf(float(now - _last_move_ms) / 1000.0, 0.008, 0.1)
	var prev_cancel: bool = _cancel_tap
	if not _scrolling and absf(primary_total) >= TAP_SLOP:
		_cancel_tap = true
		if _max_scroll() > 0.5: _scrolling = true; primary_step = primary_total
	elif not _scrolling and total.length() >= TAP_SLOP:
		_cancel_tap = true
	if _cancel_tap and not prev_cancel:
		_release_press_visual()
	if _scrolling:
		_set_scroll_pos(_offset - primary_step)
		_velocity = lerpf(_velocity, clampf(-primary_step / dt, -MAX_VELOCITY, MAX_VELOCITY), 0.55)
	_last = pos; _last_move_ms = now
	return true

func _end(index: int, pos: Vector2) -> bool:
	if _ignored_contacts.erase(index): return true
	if _pointer != index: return _ignored_contacts.has(index) or _pointer != -2
	var can_tap: bool = (not _cancel_tap) and (not _scrolling) and pos.distance_to(_origin) < TAP_SLOP
	var btn: BaseButton = _candidate_btn
	_release_press_visual()
	_pointer = -2; _candidate_btn = null
	if _scrolling and not _suppress_inertia and Time.get_ticks_msec() - _last_move_ms < 95 and absf(_velocity) > 25.0:
		_inertia_left = MAX_INERTIA_SEC; set_process(true)
	else:
		_velocity = 0.0; _inertia_left = 0.0
	_scrolling = false
	if can_tap:
		var hit_btn: BaseButton = _find_target_button(pos)
		if btn != null and is_instance_valid(btn) and not btn.disabled and btn == hit_btn:
			if btn.toggle_mode: btn.button_pressed = not btn.button_pressed
			btn.pressed.emit()
		elif btn == null and hit_btn == null and on_empty_tap.is_valid():
			on_empty_tap.call()
	return true

func _input(event: InputEvent) -> void:
	if not _active(): _ignored_contacts.clear(); cancel(); return
	var consumed: bool = false
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event as InputEventScreenTouch
		if e.canceled:
			consumed = _ignored_contacts.erase(e.index) or _pointer == e.index
			if _pointer == e.index: cancel()
		else:
			consumed = _begin(e.index, e.position) if e.pressed else _end(e.index, e.position)
	elif event is InputEventScreenDrag:
		consumed = _move((event as InputEventScreenDrag).index, (event as InputEventScreenDrag).position)
	elif event is InputEventMouseButton:
		var e: InputEventMouseButton = event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_LEFT:
			consumed = (scroll.get_global_rect().has_point(e.position) or _pointer != -2 or not _ignored_contacts.is_empty()) if e.device == -1 else (_begin(-1, e.position) if e.pressed else _end(-1, e.position))
	elif event is InputEventMouseMotion:
		var e: InputEventMouseMotion = event as InputEventMouseMotion
		consumed = (scroll.get_global_rect().has_point(e.position) or _pointer != -2 or not _ignored_contacts.is_empty()) if e.device == -1 else (_move(-1, e.position) if (e.button_mask & MOUSE_BUTTON_MASK_LEFT) else false)
	if consumed: get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _active() or _inertia_left <= 0.0 or absf(_velocity) < 10.0: cancel(); return
	var prev: float = _offset
	_set_scroll_pos(_offset + _velocity * delta)
	_velocity *= exp(-FRICTION * delta); _inertia_left -= delta
	if is_equal_approx(prev, _offset): cancel()
