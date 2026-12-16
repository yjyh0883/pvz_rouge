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
var major_waves: Array[int] = []
var meter_version: int = 0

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
	major_waves = get_major_wave_indices(total_waves)
	batches = split_entries(entries, total_waves)
	sub_index = 0
	_pending = false
	meter_version += 1
	_feed()


## 非节点战斗（无地图的纯波次模式）走这里，保持单批行为
func reset() -> void:
	batches = []
	sub_index = 0
	total_waves = 1
	major_waves.clear()
	_pending = false
	meter_version += 1
	set_process(false)


func has_next() -> bool:
	return sub_index + 1 < batches.size()


func is_major_wave(idx: int) -> bool:
	return idx in major_waves


static func get_major_wave_indices(n: int) -> Array[int]:
	var count := maxi(1, n)
	if count <= 1:
		return [0]
	if count <= 4:
		return [count - 1]
	if count <= 7:
		return [(count - 1) / 2, count - 1]
	return [2, 5, count - 1]


func get_level_flag_ratios() -> Array[float]:
	var out: Array[float] = []
	var total_f := float(maxi(1, total_waves))
	for m_idx in major_waves:
		out.append(clampf((float(m_idx) + 0.08) / total_f, 0.08, 0.94))
	return out


func get_level_progress(spawner: ZombieSpawner) -> float:
	if batches.is_empty() or total_waves <= 1:
		return spawner.get_wave_progress() if spawner != null else 0.0
	if _pending:
		return clampf(float(sub_index) / float(total_waves), 0.0, 1.0)
	var sub_p := spawner.get_wave_progress() if spawner != null else 0.0
	return clampf((float(sub_index) + sub_p) / float(total_waves), 0.0, 1.0)


## 清场回调：返回 true = 本关还没打完（继续投放），false = 可以进入结算
func on_cleared() -> bool:
	if not has_next():
		return false
	sub_index += 1
	var is_major := is_major_wave(sub_index)
	_timer = INTERMISSION_FINAL if is_major else INTERMISSION
	_pending = true
	set_process(true)
	if is_major:
		Sfx.set_bgm_intensity(2 if sub_index == total_waves - 1 else 1)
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


# =============================================================================
# 切批（第 1 波轻怪热身 → 中段逐级加压 → 大波次固定 1 只旗帜领衔主力）
# =============================================================================

const _LIGHT_IDS := ["basic", "cone", "frost_cone", "imp"]
const _HEAVY_IDS := ["football", "jackinthebox", "zomboni", "dancing", "gargantuar", "catapult", "ladder", "frost_bucket", "bobsled"]


## 把 entries 切成 n 批：第 1 波纯热身无重怪；大波次固定且只出 1 只旗帜僵尸；终波集中重甲与首领
static func split_entries(entries: Array, n: int) -> Array:
	var wave_cnt := maxi(1, n)
	var out: Array = []
	for _i in range(wave_cnt):
		out.append([])
	var majors := get_major_wave_indices(wave_cnt)
	if wave_cnt <= 1:
		for item in entries:
			var d := (item as Dictionary).duplicate(true)
			if str(d.get("id", "")) == "flag" or bool(d.get("wave_lead", false)) or bool(d.get("mid_lead", false)):
				continue
			(out[0] as Array).append(d)
		(out[0] as Array).append({"id": "flag", "golden": false, "wave_lead": true, "banner": "final"})
		return out

	var bosses: Array = []
	var yetis: Array = []
	var goldens: Array = []
	var light: Array = []
	var mid: Array = []
	var heavy: Array = []
	for item in entries:
		var d: Dictionary = (item as Dictionary).duplicate(true)
		var zid := str(d.get("id", "basic"))
		if zid == "flag" or bool(d.get("wave_lead", false)) or bool(d.get("mid_lead", false)):
			continue
		if bool(d.get("boss", false)):
			bosses.append(d)
		elif bool(d.get("yeti", false)) or zid == "yeti_treasure":
			yetis.append(d)
		elif bool(d.get("golden", false)):
			goldens.append(d)
		elif zid in _HEAVY_IDS or _threat(d) >= 44.0:
			heavy.append(d)
		elif zid in _LIGHT_IDS or _threat(d) <= 24.0:
			light.append(d)
		else:
			mid.append(d)

	light.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) < _threat(b))
	mid.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) > _threat(b))
	heavy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) > _threat(b))

	var load: Array[float] = []
	for _i in range(wave_cnt):
		load.append(0.0)

	# 第 1 波（index 0）仅投入轻怪作为开局探测热身
	var w0_target := mini(light.size(), maxi(3, int(round(float(light.size()) * clampf(0.72 / float(wave_cnt), 0.14, 0.34)))))
	if light.size() >= 4:
		w0_target = mini(w0_target, light.size() - 1)
	for _k in range(w0_target):
		var ld: Dictionary = light.pop_front()
		(out[0] as Array).append(ld)
		load[0] += _threat(ld)

	# 重怪优先保送大波次（终波优先），其余仅投入中后段（绝不进第 1 波）
	var major_heavy_target := mini(heavy.size(), maxi(1, ceili(float(heavy.size()) * 0.55)))
	var rev_majors := majors.duplicate()
	rev_majors.reverse()
	for hi in range(major_heavy_target):
		var hd: Dictionary = heavy.pop_front()
		var tgt := int(rev_majors[hi % rev_majors.size()])
		(out[tgt] as Array).append(hd)
		load[tgt] += _threat(hd)
	var heavy_start := maxi(1, wave_cnt / 2)
	_distribute_range(heavy, out, load, heavy_start, wave_cnt - 1, wave_cnt, majors)
	_distribute_range(mid, out, load, 1, wave_cnt - 1, wave_cnt, majors)
	_distribute_range(light, out, load, 1, wave_cnt - 1, wave_cnt, majors)

	for gd_i in range(goldens.size()):
		var g_tgt := int(rev_majors[gd_i % rev_majors.size()])
		(out[g_tgt] as Array).append(goldens[gd_i])
	for yd in yetis:
		(out[maxi(1, (wave_cnt - 1) / 2)] as Array).append(yd)
	for bd in bosses:
		(out[wave_cnt - 1] as Array).append(bd)

	# 空波兜底（只从非 boss / 非旗帜的末尾普通怪借调）
	for i in range(wave_cnt):
		if not (out[i] as Array).is_empty():
			continue
		var donor := -1
		var donor_sz := 1
		for j in range(wave_cnt - 1, -1, -1):
			if (out[j] as Array).size() > donor_sz:
				donor = j
				donor_sz = (out[j] as Array).size()
		if donor >= 0:
			var arr_d := out[donor] as Array
			for idx in range(arr_d.size() - 1, -1, -1):
				var cand := arr_d[idx] as Dictionary
				if not bool(cand.get("boss", false)) and not bool(cand.get("wave_lead", false)):
					(out[i] as Array).append(cand)
					arr_d.remove_at(idx)
					break

	for m_idx in majors:
		(out[m_idx] as Array).append({"id": "flag", "golden": false, "wave_lead": true, "banner": "final" if m_idx == wave_cnt - 1 else "huge"})
	return out


static func _distribute_range(items: Array, out: Array, load: Array[float], lo: int, hi: int, n: int, majors: Array[int]) -> void:
	for d_v in items:
		var d := d_v as Dictionary
		var best := lo
		var best_score := INF
		for i in range(lo, hi + 1):
			var score := load[i] / _weight(i, n, majors)
			if score < best_score - 0.001:
				best_score = score
				best = i
		(out[best] as Array).append(d)
		load[best] += _threat(d)


static func _weight(index: int, n: int, majors: Array[int] = []) -> float:
	var base := 1.0 + 0.45 * float(index)
	if index == n - 1:
		return base * 2.10
	if index in majors:
		return base * 1.55
	return base


static func _threat(entry: Dictionary) -> float:
	var zid := str(entry.get("id", "basic"))
	var zd := DataRegistry.get_zombie(zid)
	if zd != null:
		return float(maxi(8, zd.threat_cost))
	return 10.0