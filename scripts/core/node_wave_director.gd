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

const INTERMISSION := 2.4
const INTERMISSION_FINAL := 3.5
const HP_ESCALATION := 0.12

var batches: Array = []
var sub_index: int = 0
var total_waves: int = 1

var _gm: Node = null
var _theme: ThemeData = null
var _wave_mod: Dictionary = {}
var _timer: float = 0.0
var _pending: bool = false


func _ready() -> void:
	set_process(false)


func begin(gm: Node, entries: Array, wave_count: int, theme: ThemeData, wave_mod: Dictionary) -> void:
	_gm = gm
	_theme = theme
	_wave_mod = wave_mod.duplicate(true)
	total_waves = maxi(1, wave_count)
	batches = split_entries(entries, total_waves)
	sub_index = 0
	_pending = false
	_feed()


## 非节点战斗（无地图的纯波次模式）走这里，保持单批行为
func reset() -> void:
	batches = []
	sub_index = 0
	total_waves = 1
	_pending = false
	set_process(false)


func has_next() -> bool:
	return sub_index + 1 < batches.size()


## 清场回调：返回 true = 本关还没打完（继续投放），false = 可以进入结算
func on_cleared() -> bool:
	if not has_next():
		return false
	sub_index += 1
	_timer = INTERMISSION_FINAL if sub_index == total_waves - 1 else INTERMISSION
	_pending = true
	set_process(true)
	if sub_index == total_waves - 1:
		Sfx.set_bgm_intensity(1)
		var hud: Node = _gm.get("hud") as Node if _gm else null
		if hud != null and hud.has_method("show_wave_banner"):
			hud.call("show_wave_banner", "huge")
	else:
		Sfx.play("zombie_groan", 0.08, -2.0)
		_toast("第 %d/%d 波僵尸来袭！" % [sub_index + 1, total_waves], Color(1.0, 0.72, 0.30))
	return true


func _process(delta: float) -> void:
	if not _pending:
		set_process(false)
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_pending = false
	set_process(false)
	_feed()


func _feed() -> void:
	if _gm == null or sub_index >= batches.size():
		return
	_gm.set("game_state", GameManager.GameState.PLAYING)
	EventBus.wave_started.emit(sub_index + 1)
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


# =============================================================================
# 切批
# =============================================================================

## 把 entries 切成 n 批；BOSS / 旗帜压到最后一批，金色（雪人、精英守卫）放中段
static func split_entries(entries: Array, n: int) -> Array:
	var out: Array = []
	for _i in range(maxi(1, n)):
		out.append([])
	if entries.is_empty() or n <= 1:
		out[0] = entries.duplicate(true)
		return out

	var special: Array = []
	var normal: Array = []
	for item in entries:
		var d: Dictionary = (item as Dictionary).duplicate(true)
		if bool(d.get("boss", false)) or bool(d.get("wave_lead", false)) or bool(d.get("mid_lead", false)) or bool(d.get("yeti", false)) or bool(d.get("golden", false)):
			special.append(d)
		else:
			normal.append(d)

	normal.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) > _threat(b))
	var load: Array = []
	for _i in range(n):
		load.append(0.0)
	for d in normal:
		var best := 0
		var best_score := INF
		for i in range(n):
			var score := float(load[i]) / _weight(i, n)
			if score < best_score - 0.001:
				best_score = score
				best = i
		(out[best] as Array).append(d)
		load[best] = float(load[best]) + _threat(d)

	for d in special:
		if bool(d.get("boss", false)) or bool(d.get("wave_lead", false)):
			(out[n - 1] as Array).append(d)
		else:
			(out[maxi(0, (n - 1) / 2)] as Array).append(d)

	# 兜底：空批次从最重的一批里挪一个过来，避免出现"空波"
	for i in range(n):
		if not (out[i] as Array).is_empty():
			continue
		var heaviest := 0
		for j in range(n):
			if (out[j] as Array).size() > (out[heaviest] as Array).size():
				heaviest = j
		if (out[heaviest] as Array).size() > 1:
			(out[i] as Array).append((out[heaviest] as Array).pop_back())
	return out


static func _weight(index: int, n: int) -> float:
	# 逐波递增：1.0, 1.45, 1.9 ... 保证后段分到更多威胁预算
	return 1.0 + 0.45 * float(index)


static func _threat(entry: Dictionary) -> float:
	var zid := str(entry.get("id", "basic"))
	var zd := DataRegistry.get_zombie(zid)
	if zd != null:
		return float(maxi(8, zd.threat_cost))
	return 10.0