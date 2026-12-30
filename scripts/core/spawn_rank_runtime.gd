extends RefCounted
class_name SpawnRankRuntime

var rules: Dictionary = {}
var elapsed := 0.0
var last_elite := -1e6
var saturated_seconds := 0.0
var lanes: Dictionary = {}
var live_rows: Dictionary = {}
var alive_mechs: Dictionary = {}
var alive := 0
var has_boss := false


func configure(config: Dictionary, new_battle: bool) -> void:
	rules = config
	if new_battle:
		elapsed = 0.0
		last_elite = -1e6
		saturated_seconds = 0.0
		lanes.clear()
		live_rows.clear()
		alive_mechs.clear()
		alive = 0
		has_boss = false


func tick(delta: float, tree: SceneTree) -> void:
	if rules.is_empty(): return
	elapsed += delta
	live_rows.clear()
	alive_mechs.clear()
	alive = 0
	has_boss = false
	for z in ZombieSpatialCache.get_all(tree):
		var is_b: bool = bool(z.get("is_boss"))
		if is_b: has_boss = true
		else:
			var zd: Resource = z.get("zombie_data") as Resource
			if zd != null:
				var mg: String = SpawnBudgetGuard.get_concurrent_mech_group(str(zd.get("zombie_id")))
				if mg != "":
					alive_mechs[mg] = int(alive_mechs.get(mg, 0)) + 1
		if int(z.get_meta("spawn_rank", -1)) == 3:
			alive += 1
			var row := int(z.get("row"))
			live_rows[row] = int(live_rows.get(row, 0)) + 1
	saturated_seconds = saturated_seconds + delta if alive >= cap() else 0.0


func cap() -> int:
	return maxi(1, int(rules.get("alive", 36)) - (1 if has_boss else 0))


func mech_cap() -> int:
	return int(rules.get("mech_live", 0))


func can_spawn_mech(zid: String) -> bool:
	if rules.is_empty() or mech_cap() <= 0:
		return true
	var mg: String = SpawnBudgetGuard.get_concurrent_mech_group(zid)
	if mg == "" or alive_mechs.has(mg):
		return true
	return alive_mechs.size() < mech_cap()


func relief(mowers: int) -> bool:
	return not rules.is_empty() and (mowers > 0 or saturated_seconds > 6.0)


func pick_queue_index(queue: Array[Dictionary], mowers: int) -> int:
	if queue.is_empty(): return -1
	var tail := queue.size() - 1
	if rules.is_empty(): return tail
	var e_tail: Dictionary = queue[tail]
	if bool(e_tail.get("boss", false)) or e_tail.has("banner"): return tail
	var cd := float(rules.get("icd", 0.0)) * (1.25 if relief(mowers) else 1.0)
	var is_t3: bool = int(e_tail.get("spawn_rank", -1)) == 3
	var t3_ok: bool = (not is_t3) or (alive < cap() and elapsed - last_elite >= cd)
	var mech_ok: bool = can_spawn_mech(str(e_tail.get("id", "")))
	if t3_ok and mech_ok: return tail
	var tail_batch := int(e_tail.get("flag_sub_batch", -1))
	var alt_idx: int = -1
	for i in range(tail - 1, -1, -1):
		var e := queue[i]
		if int(e.get("flag_sub_batch", -1)) != tail_batch or e.has("banner"):
			continue
		var eid: String = str(e.get("id", ""))
		if not can_spawn_mech(eid):
			continue
		var erk: int = int(e.get("spawn_rank", -1))
		if erk in [0, 1]: return i
		if not mech_ok and alt_idx < 0 and erk != 3:
			alt_idx = i
	return alt_idx


func row_weights(existing: Array, is_elite: bool) -> Array:
	if rules.is_empty() or not is_elite: return existing
	var out: Array = []
	for i in range(GridManager.ROWS):
		var w := float(existing[i]) if existing.size() == GridManager.ROWS else 1.0
		if elapsed - float(lanes.get(i, -1e6)) < 8.0 or int(live_rows.get(i, 0)) > 0: w *= 0.15
		out.append(w)
	return out


func record(rank: int, row: int, zid: String = "") -> void:
	if rules.is_empty(): return
	if rank == 3:
		last_elite = elapsed
		lanes[row] = elapsed
	if zid != "" and mech_cap() > 0:
		var mg: String = SpawnBudgetGuard.get_concurrent_mech_group(zid)
		if mg != "":
			alive_mechs[mg] = int(alive_mechs.get(mg, 0)) + 1
