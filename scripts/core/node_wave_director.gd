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

const INTERMISSION := 1.1
const INTERMISSION_FINAL := 2.0
const BOSS_EARLY_CALL_MIN_SEC := 15.0
const HP_ESCALATION := 0.05
const HP_ESCALATION_CAP := 1.25
const EARLY_CALL_MAX_ALIVE := 4

var batches: Array = []
var sub_index: int = 0
var total_waves: int = 1
var major_waves: Array[int] = []
var meter_version: int = 0

var _gm: Node = null
var _theme: ThemeData = null
var _wave_mod: Dictionary = {}
var _timer: float = 0.0
var _boss_elapsed: float = 0.0
var _pending: bool = false
var _early_called_sub: int = -1
var _pacing: PvzWavePacingHelper = PvzWavePacingHelper.new()
var _surge: WaveSurgeHelper = WaveSurgeHelper.new()
var debug_pause_spawning: bool = false
var debug_pause_progress: bool = false


func _ready() -> void: set_process(false)

func begin(gm: Node, entries: Array, wave_count: int, theme: ThemeData, wave_mod: Dictionary) -> void:
	_gm = gm; _theme = theme; _wave_mod = wave_mod.duplicate(true)
	_pacing.reset(); _surge.reset(); _boss_elapsed = 0.0
	total_waves = maxi(1, wave_count); major_waves = get_major_wave_indices(total_waves)
	batches = split_entries(entries, total_waves); sub_index = 0; _pending = false; _early_called_sub = -1; meter_version += 1; _feed()

## 非节点战斗（无地图的纯波次模式）走这里，保持单批行为
func reset() -> void:
	batches = []; sub_index = 0; total_waves = 1; major_waves.clear(); _pacing.reset(); _surge.reset(); _pending = false; _early_called_sub = -1; meter_version += 1; set_process(false)

func has_next() -> bool: return sub_index + 1 < batches.size()
func is_major_wave(idx: int) -> bool: return idx in major_waves

func _get_boss_early_unlock_sec() -> float:
	var gate := float(_wave_mod.get("boss_entry_sec", 0.0))
	return minf(gate, BOSS_EARLY_CALL_MIN_SEC) if gate > 0.0 else 0.0

func is_boss_entry_wait() -> bool:
	return _pending and sub_index == total_waves - 1 and float(_wave_mod.get("boss_entry_sec", 0.0)) > 0.0

func can_early_call(spawner: ZombieSpawner) -> int:
	if _get_boss_early_unlock_sec() > _boss_elapsed and sub_index + 1 == total_waves - 1: return 0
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
	_pacing.reset()
	_pending = false; _timer = 0.0; set_process(false)
	EventBus.sun_collected.emit(reward)
	_toast("提前来袭！+%d☀" % reward, Color(1.0, 0.90, 0.30))
	if is_major_wave(sub_index):
		Sfx.set_bgm_intensity(2 if sub_index == total_waves - 1 else 1)
		if _gm != null and _gm.has_method("on_major_wave_banner"): _gm.call("on_major_wave_banner", sub_index == total_waves - 1)
		var hud: Node = _gm.get("hud") as Node if _gm else null
		if hud != null and hud.has_method("show_wave_banner"): hud.call("show_wave_banner", "huge")
	TacticalItemEffects.on_early_call(_gm, spawner)
	_feed()
	return reward


func get_wait_state(spawner: ZombieSpawner = null) -> Dictionary:
	if _pending and _timer > 0.05:
		if is_boss_entry_wait():
			var unlock := _get_boss_early_unlock_sec()
			if _boss_elapsed < unlock:
				return {"active": true, "kind": "boss_lock", "remaining": _timer, "unlock_in": unlock - _boss_elapsed}
			return {"active": true, "kind": "boss_call", "remaining": _timer}
		if _surge.can_offer_surge(sub_index, total_waves, false):
			return {"active": true, "kind": "surge_call", "remaining": _timer, "reward_gold": WaveSurgeHelper.REWARD_GOLD, "reward_sun": WaveSurgeHelper.REWARD_SUN, "reward_cells": WaveSurgeHelper.REWARD_CELLS}
		return {"active": true, "kind": "intermission", "remaining": _timer}
	if spawner != null and spawner.wave_active and spawner.is_spawning and spawner.is_waiting_for_wave and spawner.wave_delay_timer > 0.05:
		return {"active": true, "kind": "prepare", "remaining": spawner.wave_delay_timer}
	var alive := can_early_call(spawner)
	if alive > 0:
		return {"active": true, "kind": "early_call", "remaining": float(alive), "reward_sun": mini(25, 10 + alive * 5)}
	return {"active": false, "kind": "", "remaining": 0.0}

func skip_wait(spawner: ZombieSpawner = null, accept_surge: bool = false) -> bool:
	if _pending and _timer > 0.0:
		if is_boss_entry_wait() and _boss_elapsed < _get_boss_early_unlock_sec(): return false
		var was_boss_call := is_boss_entry_wait()
		if accept_surge and _surge.can_offer_surge(sub_index, total_waves, was_boss_call):
			var surge_res: Dictionary = _surge.apply_surge_reward_and_inject(RunData, batches, sub_index)
			var surge_lbl: String = "重甲" if str(surge_res.get("elite_id", "")) in ["bucket", "frost_bucket"] else "精英"
			_toast("乘胜追击！追加%s · +%dG/+%d☀/+%d脑" % [surge_lbl, WaveSurgeHelper.REWARD_GOLD, WaveSurgeHelper.REWARD_SUN, WaveSurgeHelper.REWARD_CELLS], Color(1.0, 0.78, 0.25))
		var saved := _timer; _timer = 0.0; _pending = false; _pacing.reset(); set_process(false)
		BattleMetricsService.record_wait_skipped(saved)
		if was_boss_call: _toast("提前迎战首领！", Color(1.0, 0.72, 0.28))
		_feed(); return true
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
	if _pending or debug_pause_progress: return true
	if not has_next(): return false
	_surge.record_sub_clear(_pacing.elapsed, RunData.wave_mowers_used)
	_pacing.reset()
	sub_index += 1
	var is_major := is_major_wave(sub_index)
	var pace_mult := 1.0
	var ml := Engine.get_main_loop() as SceneTree
	var rd := ml.root.get_node_or_null("RunData") if ml else null
	if rd != null:
		pace_mult = BalanceCurveService.get_battle_duration_mult(str(rd.get("difficulty_id")), int(rd.call("get_global_floor")))
	_timer = (INTERMISSION_FINAL if is_major else INTERMISSION) * pace_mult
	if sub_index==total_waves-1: _timer=maxf(_timer,float(_wave_mod.get("boss_entry_sec",0.0))-_boss_elapsed)
	_pending = true; set_process(true)
	if is_major:
		Sfx.set_bgm_intensity(2 if sub_index == total_waves - 1 else 1)
		if _gm != null and _gm.has_method("on_major_wave_banner"): _gm.call("on_major_wave_banner", sub_index == total_waves - 1)
		var hud: Node = _gm.get("hud") as Node if _gm else null
		if hud != null and hud.has_method("show_wave_banner"): hud.call("show_wave_banner", "huge")
	else:
		Sfx.play("zombie_groan", 0.08, -2.0)
	return true

func _process(delta: float) -> void:
	if debug_pause_spawning or debug_pause_progress:
		return
	_boss_elapsed += delta
	if _pending:
		_timer -= delta
		if _timer > 0.0: return
		_pending = false; _feed()
		return
	if not has_next() or _gm == null or int(_gm.get("game_state")) != GameManager.GameState.PLAYING:
		set_process(false); return
	var spawner: ZombieSpawner = _gm.get("zombie_spawner") as ZombieSpawner
	if not _pacing.tick(delta, spawner):
		return
	sub_index += 1
	if is_major_wave(sub_index):
		var pace_mult := 1.0
		var ml := Engine.get_main_loop() as SceneTree
		var rd := ml.root.get_node_or_null("RunData") if ml else null
		if rd != null:
			pace_mult = BalanceCurveService.get_battle_duration_mult(str(rd.get("difficulty_id")), int(rd.call("get_global_floor")))
		_timer = INTERMISSION_FINAL * pace_mult
		if sub_index==total_waves-1: _timer=maxf(_timer,float(_wave_mod.get("boss_entry_sec",0.0))-_boss_elapsed)
		_pending = true; set_process(true)
		Sfx.set_bgm_intensity(2 if sub_index == total_waves - 1 else 1)
		if _gm != null and _gm.has_method("on_major_wave_banner"): _gm.call("on_major_wave_banner", sub_index == total_waves - 1)
		var hud: Node = _gm.get("hud") as Node if _gm else null
		if hud != null and hud.has_method("show_wave_banner"): hud.call("show_wave_banner", "huge")
	else:
		Sfx.play("zombie_groan", 0.08, -2.0)
		_feed()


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
	var sub_hp_boost := minf(HP_ESCALATION_CAP, 1.0 + HP_ESCALATION * float(sub_index))
	_surge.on_sub_start(RunData.wave_mowers_used)
	spawner.start_node_wave(RunData.current_wave, _theme, _wave_mod, batches[sub_index], prep, sub_hp_boost, sub_index)
	if has_next():
		_pacing.start_wave(is_major_wave(sub_index + 1))
		set_process(true)
	else:
		_pacing.reset()
		set_process(false)


func _toast(text: String, col: Color) -> void:
	if _gm == null:
		return
	var hud: Node = _gm.get("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", text, col)


static func split_entries(entries: Array, n: int) -> Array:
	return WaveBatchSplitter.split_entries(entries, n)