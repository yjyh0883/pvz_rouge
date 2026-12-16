extends RefCounted
class_name BossStateMachine

## 通用 Boss 分层状态机（延迟切换防止回调重入；支持 externally_driven 由父复合状态驱动）

signal state_changed(prev_id: String, next_id: String)

var boss: Node = null
var externally_driven: bool = false
var is_running: bool = false
var current_state: BossState = null

var _states: Dictionary = {}
var _pending_id: String = ""
var _pending_ctx: Dictionary = {}
var _switching: bool = false
var _history: Array[String] = []


func register_state(state: BossState) -> void:
	if state == null or state.state_id == "":
		return
	_states[state.state_id] = state
	if boss != null:
		state.setup(boss, self)


func initialize(p_boss: Node) -> void:
	boss = p_boss
	for st in _states.values():
		(st as BossState).setup(p_boss, self)


func start(initial_id: String, ctx: Dictionary = {}) -> bool:
	if is_running or _switching or not _states.has(initial_id):
		return false
	is_running = true
	_pending_id = ""
	_pending_ctx.clear()
	_switch_to(initial_id, ctx)
	return is_running


func stop() -> void:
	is_running = false
	_pending_id = ""
	_pending_ctx.clear()
	var prev := current_state
	current_state = null
	if prev != null:
		prev.exit()


func dispose() -> void:
	stop()
	for st in _states.values():
		(st as BossState).dispose()
	_states.clear()
	boss = null


func request_state(next_id: String, ctx: Dictionary = {}) -> bool:
	if not is_running or not _states.has(next_id):
		return false
	if current_state != null and current_state.state_id == next_id:
		return false
	_pending_id = next_id
	_pending_ctx = ctx.duplicate()
	return true


func advance(delta: float) -> void:
	if not is_running:
		return
	if _pending_id != "":
		var nid := _pending_id
		var nctx := _pending_ctx.duplicate()
		_pending_id = ""
		_pending_ctx.clear()
		_switch_to(nid, nctx)
	if is_running and current_state != null:
		current_state.update(delta)
	if is_running and _pending_id != "":
		var nid2 := _pending_id
		var nctx2 := _pending_ctx.duplicate()
		_pending_id = ""
		_pending_ctx.clear()
		_switch_to(nid2, nctx2)


func dispatch_event(event_name: String, payload: Variant = null) -> void:
	if is_running and current_state != null:
		current_state.on_event(event_name, payload)


func get_current_id() -> String:
	return current_state.state_id if current_state != null else ""


func get_history() -> Array[String]:
	return _history.duplicate()


func _switch_to(next_id: String, ctx: Dictionary) -> void:
	if _switching or not _states.has(next_id):
		return
	_switching = true
	var prev := current_state
	var prev_id := prev.state_id if prev != null else ""
	if prev != null:
		prev.exit()
	current_state = _states[next_id] as BossState
	_history.append(next_id)
	if _history.size() > 32:
		_history.remove_at(0)
	current_state.enter(ctx)
	_switching = false
	state_changed.emit(prev_id, next_id)
