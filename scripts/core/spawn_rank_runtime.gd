extends RefCounted
class_name SpawnRankRuntime

var rules: Dictionary = {}
var elapsed := 0.0
var last_elite := -1e6
var saturated_seconds := 0.0
var lanes: Dictionary = {}
var live_rows: Dictionary = {}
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
		alive = 0
		has_boss = false


func tick(delta: float, tree: SceneTree) -> void:
	if rules.is_empty(): return
	elapsed += delta
	live_rows.clear()
	alive = 0
	has_boss = false
	for z in ZombieSpatialCache.get_all(tree):
		if bool(z.get("is_boss")): has_boss = true
		if int(z.get_meta("spawn_rank", -1)) == 3:
			alive += 1
			var row := int(z.get("row"))
			live_rows[row] = int(live_rows.get(row, 0)) + 1
	saturated_seconds = saturated_seconds + delta if alive >= cap() else 0.0


func cap() -> int:
	return maxi(1, int(rules.get("alive", 36)) - (1 if has_boss else 0))


func relief(mowers: int) -> bool:
	return not rules.is_empty() and (mowers > 0 or saturated_seconds > 6.0)


func pick_queue_index(queue: Array[Dictionary], mowers: int) -> int:
	if queue.is_empty(): return -1
	var tail := queue.size() - 1
	if rules.is_empty() or int(queue[tail].get("spawn_rank", -1)) != 3: return tail
	var cd := float(rules.get("icd", 0.0)) * (1.25 if relief(mowers) else 1.0)
	if alive < cap() and elapsed - last_elite >= cd: return tail
	var tail_batch := int(queue[tail].get("flag_sub_batch", -1))
	for i in range(tail - 1, -1, -1):
		var e := queue[i]
		if int(e.get("flag_sub_batch", -1)) != tail_batch:
			continue
		if int(e.get("spawn_rank", -1)) in [0, 1] and not e.has("banner"): return i
	return -1


func row_weights(existing: Array, is_elite: bool) -> Array:
	if rules.is_empty() or not is_elite: return existing
	var out: Array = []
	for i in range(GridManager.ROWS):
		var w := float(existing[i]) if existing.size() == GridManager.ROWS else 1.0
		if elapsed - float(lanes.get(i, -1e6)) < 8.0 or int(live_rows.get(i, 0)) > 0: w *= 0.15
		out.append(w)
	return out


func record(rank: int, row: int) -> void:
	if not rules.is_empty() and rank == 3:
		last_elite = elapsed
		lanes[row] = elapsed
