extends Node
class_name StarterPoolGestureController

const TAP_SLOP := 10.0
const MAX_VELOCITY := 1100.0
const FRICTION := 12.0
const MAX_INERTIA_SEC := 0.4
const OUTLINE_NAME := "StarterSelectionOutline"

var scroll: ScrollContainer
var grid: GridContainer
var preview: Callable
var _pointer := -2
var _ignored_contacts := {}
var _suppress_inertia := false
var _origin := Vector2.ZERO
var _last := Vector2.ZERO
var _candidate := ""
var _scrolling := false
var _cancel_tap := false
var _velocity := 0.0
var _offset := 0.0
var _last_move_ms := 0
var _inertia_left := 0.0

func configure(sc: ScrollContainer, gr: GridContainer, on_preview: Callable) -> void:
	scroll = sc
	grid = gr
	preview = on_preview
	name = "StarterPoolGesture"
	sc.follow_focus = false
	sc.visibility_changed.connect(cancel)
	set_process(false)

func cancel() -> void:
	_pointer = -2
	_suppress_inertia = false
	_candidate = ""
	_scrolling = false
	_cancel_tap = true
	_velocity = 0.0
	_inertia_left = 0.0
	set_process(false)

func _active() -> bool:
	return PlatformProfile.is_touch_ui() and is_instance_valid(scroll) and scroll.is_visible_in_tree()

func _card_at(pos: Vector2) -> String:
	if not scroll.get_global_rect().has_point(pos):
		return ""
	for ch in grid.get_children():
		if ch is Control and ch.get_global_rect().has_point(pos):
			return str(ch.get_meta("starter_pid", ""))
	return ""

func _set_offset(value: float) -> void:
	var bar := scroll.get_v_scroll_bar()
	_offset = clampf(value, 0.0, maxf(0.0, bar.max_value - bar.page))
	scroll.scroll_vertical = int(round(_offset))

func _begin(index: int, pos: Vector2) -> bool:
	# Own every additional contact until release, even outside the card pool.
	if _pointer != -2 or not _ignored_contacts.is_empty():
		if index != _pointer:
			_ignored_contacts[index] = true
		_cancel_tap = true
		_suppress_inertia = true
		_velocity = 0.0
		return true
	if not scroll.get_global_rect().has_point(pos):
		# A fresh, deliberate button tap outside the pool may still buy; stop the list.
		cancel()
		return false
	# A new contact first stops a moving list; it cannot click a card moving beneath the finger.
	var was_moving := _inertia_left > 0.0 and absf(_velocity) > 20.0
	cancel()
	_pointer = index
	_origin = pos
	_last = pos
	_offset = float(scroll.scroll_vertical)
	_candidate = _card_at(pos)
	_cancel_tap = was_moving
	_last_move_ms = Time.get_ticks_msec()
	return true

func _move(index: int, pos: Vector2) -> bool:
	if _pointer != index:
		return _ignored_contacts.has(index) or _pointer != -2
	var total := pos - _origin
	var step := pos - _last
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _last_move_ms) / 1000.0, 0.008, 0.1)
	if not _scrolling and absf(total.y) >= TAP_SLOP:
		_scrolling = true
		_cancel_tap = true
		# Start from the press origin: no jump or lost initial movement.
		step.y = total.y
	elif not _scrolling and total.length() >= TAP_SLOP:
		_cancel_tap = true
	if _scrolling:
		_set_offset(_offset - step.y)
		var instantaneous := clampf(-step.y / dt, -MAX_VELOCITY, MAX_VELOCITY)
		_velocity = lerpf(_velocity, instantaneous, 0.55)
	_last = pos
	_last_move_ms = now
	return true

func _end(index: int, pos: Vector2) -> bool:
	if _ignored_contacts.erase(index):
		return true
	if _pointer != index:
		return _ignored_contacts.has(index) or _pointer != -2
	var select := not _cancel_tap and not _scrolling and pos.distance_to(_origin) < TAP_SLOP
	select = select and _candidate != "" and _candidate == _card_at(pos)
	var pid := _candidate
	_pointer = -2
	_candidate = ""
	if _scrolling and not _suppress_inertia and Time.get_ticks_msec() - _last_move_ms < 95 and absf(_velocity) > 25.0:
		_inertia_left = MAX_INERTIA_SEC
		set_process(true)
	else:
		_velocity = 0.0
		_inertia_left = 0.0
	_scrolling = false
	if select and preview.is_valid():
		preview.call(pid)
	return true

func _input(event: InputEvent) -> void:
	if not _active():
		_ignored_contacts.clear()
		cancel()
		return
	var consumed := false
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.canceled:
			consumed = _ignored_contacts.erase(e.index) or _pointer == e.index
			if _pointer == e.index:
				cancel()
		elif e.pressed:
			consumed = _begin(e.index, e.position)
		else:
			consumed = _end(e.index, e.position)
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		consumed = _move(e.index, e.position)
	elif event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_LEFT:
			# Android synthesizes mouse events from touches; do not process them again.
			consumed = (scroll.get_global_rect().has_point(e.position) or _pointer != -2 or not _ignored_contacts.is_empty()) if e.device == -1 else (_begin(-1, e.position) if e.pressed else _end(-1, e.position))
	elif event is InputEventMouseMotion:
		var e := event as InputEventMouseMotion
		consumed = (scroll.get_global_rect().has_point(e.position) or _pointer != -2 or not _ignored_contacts.is_empty()) if e.device == -1 else (_move(-1, e.position) if e.button_mask & MOUSE_BUTTON_MASK_LEFT else false)
	if consumed:
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _active() or _inertia_left <= 0.0 or absf(_velocity) < 10.0:
		cancel()
		return
	var previous := _offset
	_set_offset(_offset + _velocity * delta)
	_velocity *= exp(-FRICTION * delta)
	_inertia_left -= delta
	if is_equal_approx(previous, _offset):
		cancel()

static func set_selection(grid_node: GridContainer, pid: String) -> void:
	if not PlatformProfile.is_touch_ui() or not is_instance_valid(grid_node):
		return
	for ch in grid_node.get_children():
		var old := ch.get_node_or_null(OUTLINE_NAME)
		var selected := str(ch.get_meta("starter_pid", "")) == pid
		if old != null:
			old.visible = selected
		elif selected and ch is Control:
			var outline := Panel.new()
			outline.name = OUTLINE_NAME
			outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color.TRANSPARENT
			sb.border_color = Color(1.0, 0.89, 0.3, 1.0)
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(7)
			outline.add_theme_stylebox_override("panel", sb)
			ch.add_child(outline)
			outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
