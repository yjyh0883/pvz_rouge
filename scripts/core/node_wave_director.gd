extends Node
class_name NodeWaveDirector

## =============================================================================
## 单关多小波编排器 (NodeWaveDirector)
## =============================================================================
## 原版 PvZ 的一关是"多小波递进 + 最后一波总攻"，本项目原先一个节点只喷一波。
## 本节点把一个节点的出怪清单按威胁预算切成 N 批，逐批投放：
##   - 第 1 批沿用原有的开局布阵时间（8s）
##   - 清场后休整 3s（末波前 4s），播报"第 x/N 波"，再投下一批
##   - 只有最后一批清场，game_manager 才允许结算
## 切批按"当前负载 / 权重"最低优先，权重逐波递增，保证后段更重。
## =============================================================================

const INTERMISSION := 2.0
const INTERMISSION_FINAL := 3.0
const HP_ESCALATION := 0.05
const EARLY_CALL_MAX_ALIVE := 3

var batches: Array = []
var sub_index: int = 0
var total_waves: int = 1
var major_waves: Array[int] = []
var meter_version: int = 0

var _gm: Node = null
var _theme: ThemeData = null
var _wave_mod: Dictionary = {}
var _timer: float = 0.0
var _pending: bool = false
var _early_called_sub: int = -1


func _ready() -> void: set_process(false)

func begin(gm: Node, entries: Array, wave_count: int, theme: ThemeData, wave_mod: Dictionary) -> void:
	_gm = gm; _theme = theme; _wave_mod = wave_mod.duplicate(true)
	total_waves = maxi(1, wave_count); major_waves = get_major_wave_indices(total_waves)
	batches = split_entries(entries, total_waves); sub_index = 0; _pending = false; _early_called_sub = -1; meter_version += 1; _feed()

## 非节点战斗（无地图的纯波次模式）走这里，保持单批行为
func reset() -> void:
	batches = []; sub_index = 0; total_waves = 1; major_waves.clear(); _pending = false; _early_called_sub = -1; meter_version += 1; set_process(false)

func has_next() -> bool: return sub_index + 1 < batches.size()
func is_major_wave(idx: int) -> bool: return idx in major_waves

func can_early_call(spawner: ZombieSpawner) -> int:
	if spawner == null or not has_next() or _pending or _early_called_sub == sub_index:
		return 0
	if not spawner.wave_active or spawner.is_spawning or spawner.is_waiting_for_wave or not spawner.spawn_queue.is_empty():
		return 0
	var alive := spawner._count_alive_zombies()
	return alive if (alive >= 1 and alive <= EARLY_CALL_MAX_ALIVE) else 0


func early_call_next(spawner: ZombieSpawner) -> int:
	var alive := can_early_call(spawner)
	if alive <= 0:
		return 0
	var reward := mini(25, 10 + alive * 5)
	_early_called_sub = sub_index
	sub_index += 1
	_pending = false; _timer = 0.0; set_process(false)
	EventBus.sun_collected.emit(reward)
	_toast("提前来袭！+%d☀" % reward, Color(1.0, 0.90, 0.30))
	if is_major_wave(sub_index):
		Sfx.set_bgm_intensity(2 if sub_index == total_waves - 1 else 1)
		var hud: Node = _gm.get("hud") as Node if _gm else null
		if hud != null and hud.has_method("show_wave_banner"): hud.call("show_wave_banner", "huge")
	_feed()
	return reward


func get_wait_state(spawner: ZombieSpawner = null) -> Dictionary:
	if _pending and _timer > 0.05: return {"active": true, "kind": "intermission", "remaining": _timer}
	if spawner != null and spawner.wave_active and spawner.is_spawning and spawner.is_waiting_for_wave and spawner.wave_delay_timer > 0.05:
		return {"active": true, "kind": "prepare", "remaining": spawner.wave_delay_timer}
	var alive := can_early_call(spawner)
	if alive > 0:
		return {"active": true, "kind": "early_call", "remaining": float(alive), "reward_sun": mini(25, 10 + alive * 5)}
	return {"active": false, "kind": "", "remaining": 0.0}

func skip_wait(spawner: ZombieSpawner = null) -> bool:
	if _pending and _timer > 0.0:
		var saved := _timer; _timer = 0.0; _pending = false; set_process(false)
		BattleMetricsService.record_wait_skipped(saved); _feed(); return true
	if spawner != null and spawner.wave_active and spawner.is_spawning and spawner.is_waiting_for_wave and spawner.wave_delay_timer > 0.0:
		BattleMetricsService.record_wait_skipped(spawner.wave_delay_timer); spawner.wave_delay_timer = 0.0; return true
	return early_call_next(spawner) > 0

static func get_major_wave_indices(n: int) -> Array[int]:
	return WaveBatchSplitter.get_major_wave_indices(n)

func get_level_flag_ratios() -> Array[float]:
	var out: Array[float] = []; var total_f := float(maxi(1, total_waves))
	for m_idx in major_waves: out.append(clampf((float(m_idx) + 0.08) / total_f, 0.08, 0.94))
	return out

func get_level_progress(spawner: ZombieSpawner) -> float:
	if batches.is_empty() or total_waves <= 1: return spawner.get_wave_progress() if spawner != null else 0.0
	if _pending: return clampf(float(sub_index) / float(total_waves), 0.0, 1.0)
	var sub_p := spawner.get_wave_progress() if spawner != null else 0.0
	return clampf((float(sub_index) + sub_p) / float(total_waves), 0.0, 1.0)

## 清场回调：返回 true = 本关还没打完（继续投放），false = 可以进入结算
func on_cleared() -> bool:
	if not has_next(): return false
	sub_index += 1
	var is_major := is_major_wave(sub_index)
	_timer = INTERMISSION_FINAL if is_major else INTERMISSION
	_pending = true; set_process(true)
	if is_major:
		Sfx.set_bgm_intensity(2 if sub_index == total_waves - 1 else 1)
		var hud: Node = _gm.get("hud") as Node if _gm else null
		if hud != null and hud.has_method("show_wave_banner"): hud.call("show_wave_banner", "huge")
	else:
		Sfx.play("zombie_groan", 0.08, -2.0)
		_toast("第 %d/%d 波僵尸来袭！" % [sub_index + 1, total_waves], Color(1.0, 0.72, 0.30))
	return true

func _process(delta: float) -> void:
	if not _pending: set_process(false); return
	_timer -= delta
	if _timer > 0.0: return
	_pending = false; set_process(false); _feed()


func _feed() -> void:
	if _gm == null or sub_index >= batches.size():
		return
	_gm.set("game_state", GameManager.GameState.PLAYING)
	EventBus.wave_started.emit(sub_index + 1)
	if is_major_wave(sub_index):
		var env: Node = _gm.get("environment_controller") as Node
		if env != null and env.has_method("trigger_phase_transition_bonus"):
			env.call("trigger_phase_transition_bonus")
	var spawner: ZombieSpawner = _gm.get("zombie_spawner") as ZombieSpawner
	if spawner == null:
		return
	# 首波沿用 8s 布阵，后续波由本节点的休整计时接管（0s 立即开喷）
	var prep := -1.0 if sub_index == 0 else 0.0
	spawner.start_node_wave(RunData.current_wave, _theme, _wave_mod, batches[sub_index], prep, 1.0 + HP_ESCALATION * float(sub_index), sub_index)


func _toast(text: String, col: Color) -> void:
	if _gm == null:
		return
	var hud: Node = _gm.get("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", text, col)


static func split_entries(entries: Array, n: int) -> Array:
	return WaveBatchSplitter.split_entries(entries, n)