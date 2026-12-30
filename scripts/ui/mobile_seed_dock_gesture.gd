extends Node
class_name MobileSeedDockGesture

## 移动端左侧植物卡槽手势方向锁定控制器（轻点选卡 / 竖滑滚动 / 右拖种植严格互斥，零 Autoload 静态引用）

const NODE_NAME := "MobileSeedDockGesture"
const SCROLL_SLOP := 14.0
const DRAG_OUT_DX := 16.0
const MAX_VELOCITY := 1200.0
const FRICTION := 11.0
const MAX_INERTIA_SEC := 0.45

enum State { IDLE, PENDING, SCROLLING, DRAG_PLANT }

var scroll: ScrollContainer = null
var dock: Panel = null
var hud: Node = null

var _state: State = State.IDLE
var _pointer: int = -2
var _origin: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _offset: float = 0.0
var _card: PlantCard = null
var _velocity: float = 0.0
var _inertia_left: float = 0.0
var _last_move_ms: int = 0


static func attach(sc: ScrollContainer, dock_panel: Panel, hud_node: Node) -> MobileSeedDockGesture:
	if sc == null:
		return null
	var existing := sc.get_node_or_null(NODE_NAME) as MobileSeedDockGesture
	if existing != null:
		existing.dock = dock_panel
		existing.hud = hud_node
		return existing
	sc.follow_focus = false
	sc.scroll_deadzone = int(SCROLL_SLOP)
	var g := MobileSeedDockGesture.new()
	g.name = NODE_NAME
	g.scroll = sc
	g.dock = dock_panel
	g.hud = hud_node
	sc.visibility_changed.connect(g.cancel)
	var vb := sc.get_v_scroll_bar()
	if vb != null and not vb.value_changed.is_connected(g._on_scroll_changed):
		vb.value_changed.connect(g._on_scroll_changed)
	g.set_process(false)
	sc.add_child(g)
	return g


func _on_scroll_changed(_val: float) -> void:
	PvzMobileBankStyle.sync_overflow_lip(dock, scroll)


func cancel() -> void:
	_state = State.IDLE
	_pointer = -2
	_card = null
	_velocity = 0.0
	_inertia_left = 0.0
	set_process(false)


func _active() -> bool:
	return PlatformProfile.is_touch_ui() and is_instance_valid(scroll) and is_instance_valid(dock) and dock.is_visible_in_tree()


func _max_scroll() -> float:
	if not is_instance_valid(scroll):
		return 0.0
	var bar := scroll.get_v_scroll_bar()
	if bar != null and bar.max_value > 0.0:
		return maxf(0.0, bar.max_value - bar.page)
	if scroll.get_child_count() > 0 and scroll.get_child(0) is Control:
		return maxf(0.0, (scroll.get_child(0) as Control).size.y - scroll.size.y)
	return 0.0


func _set_scroll(val: float) -> void:
	_offset = clampf(val, 0.0, _max_scroll())
	scroll.scroll_vertical = int(round(_offset))
	PvzMobileBankStyle.sync_overflow_lip(dock, scroll)


func _find_card_at(pos: Vector2) -> PlantCard:
	var vbox := scroll.get_node_or_null("CardsVBox")
	if vbox == null:
		return null
	for ch in vbox.get_children():
		if ch is PlantCard and (ch as Control).is_visible_in_tree() and (ch as Control).get_global_rect().has_point(pos):
			return ch as PlantCard
	return null


func _begin(idx: int, pos: Vector2) -> bool:
	if _pointer != -2:
		return false
	if not scroll.get_global_rect().has_point(pos):
		return false
	if MobileZenPouchHelper.is_pouch_open(hud):
		return false
	_inertia_left = 0.0
	_velocity = 0.0
	set_process(false)
	_pointer = idx
	_state = State.PENDING
	_origin = pos
	_last = pos
	_offset = float(scroll.scroll_vertical)
	_card = _find_card_at(pos)
	_last_move_ms = Time.get_ticks_msec()
	return true


func _move(idx: int, pos: Vector2) -> bool:
	if _pointer != idx:
		return false
	var total := pos - _origin
	var step := pos - _last
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _last_move_ms) / 1000.0, 0.008, 0.1)
	_last = pos
	_last_move_ms = now
	if _state == State.PENDING:
		var can_scroll := _max_scroll() > 1.0
		if can_scroll and absf(total.y) >= SCROLL_SLOP and absf(total.y) >= absf(total.x) * 1.15:
			_state = State.SCROLLING
			_set_scroll(_offset - total.y)
			_velocity = lerpf(_velocity, clampf(-total.y / dt, -MAX_VELOCITY, MAX_VELOCITY), 0.55)
			return true
		var dock_end_x := dock.get_global_rect().end.x
		var want_drag := total.x >= DRAG_OUT_DX or pos.x > dock_end_x or (not can_scroll and total.length() >= SCROLL_SLOP)
		if want_drag and _card != null and is_instance_valid(_card) and _card.is_plantable():
			_state = State.DRAG_PLANT
			if hud != null and int(hud.get("selected_slot")) != _card.slot_index and hud.has_method("_on_plant_card_pressed"):
				hud.call("_on_plant_card_pressed", _card.slot_index)
			MobileTouchHelper.begin_card_drag(_card.slot_index, _origin)
			return false
		return true
	if _state == State.SCROLLING:
		_set_scroll(_offset - step.y)
		_velocity = lerpf(_velocity, clampf(-step.y / dt, -MAX_VELOCITY, MAX_VELOCITY), 0.55)
		return true
	return false


func _end(idx: int, pos: Vector2) -> bool:
	if _pointer != idx:
		return false
	var prev_state := _state
	var card := _card
	_pointer = -2
	_state = State.IDLE
	_card = null
	if prev_state == State.PENDING:
		if card != null and is_instance_valid(card):
			if card.is_on_cooldown:
				Sfx.play("ui_error", 0.03, -4.0)
				card.play_reject_shake()
			elif hud != null and hud.has_method("_on_plant_card_pressed"):
				Sfx.play("ui_click", 0.05, -5.0)
				hud.call("_on_plant_card_pressed", card.slot_index)
		return true
	if prev_state == State.SCROLLING:
		if Time.get_ticks_msec() - _last_move_ms < 95 and absf(_velocity) > 25.0:
			_inertia_left = MAX_INERTIA_SEC
			set_process(true)
		return true
	if prev_state == State.DRAG_PLANT:
		if pos.x <= dock.get_global_rect().end.x + 4.0:
			MobileTouchHelper.reset_drag()
			if card != null and is_instance_valid(card) and hud != null and int(hud.get("selected_slot")) == card.slot_index and hud.has_method("clear_selection"):
				hud.call("clear_selection")
			return true
		return false
	return false


func _input(event: InputEvent) -> void:
	if not _active():
		if _state != State.IDLE: cancel()
		return
	var consumed := false
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.canceled:
			if _pointer == e.index:
				consumed = true
				cancel()
		else:
			consumed = _begin(e.index, e.position) if e.pressed else _end(e.index, e.position)
	elif event is InputEventScreenDrag:
		consumed = _move((event as InputEventScreenDrag).index, (event as InputEventScreenDrag).position)
	elif event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.device == -1:
				consumed = _state == State.SCROLLING or (e.pressed and scroll.get_global_rect().has_point(e.position))
			else:
				consumed = _begin(-1, e.position) if e.pressed else _end(-1, e.position)
	elif event is InputEventMouseMotion:
		var e := event as InputEventMouseMotion
		if e.device == -1:
			consumed = _state == State.SCROLLING
		elif e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			consumed = _move(-1, e.position)
	if consumed:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _active() or _inertia_left <= 0.0 or absf(_velocity) < 10.0:
		_inertia_left = 0.0
		_velocity = 0.0
		set_process(false)
		return
	var prev := _offset
	_set_scroll(_offset + _velocity * delta)
	_velocity *= exp(-FRICTION * delta)
	_inertia_left -= delta
	if is_equal_approx(prev, _offset):
		_inertia_left = 0.0
		_velocity = 0.0
		set_process(false)
