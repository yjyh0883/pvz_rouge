extends RefCounted
class_name SpawnRankWavePlanner


static func distribute(batches: Array, majors: Array[int]) -> void:
	var rules: Dictionary = {}
	var elites: Array[Dictionary] = []
	var n := batches.size()
	for i in range(n):
		var batch: Array = batches[i]
		for j in range(batch.size() - 1, -1, -1):
			var entry := batch[j] as Dictionary
			if not entry.has("spawn_rank"): continue
			if rules.is_empty(): rules = entry.get("rank_rules", {}) as Dictionary
			var rank := int(entry["spawn_rank"])
			if rank == 3:
				elites.append(entry)
				batch.remove_at(j)
			elif rank == 2 and i == 0 and n > 1:
				(batches[1] as Array).append(entry)
				batch.remove_at(j)
	if rules.is_empty(): return
	var t3: Array[int] = []
	t3.resize(n)
	t3.fill(0)
	for entry in elites:
		var best := -1
		var best_score := INF
		for i in range(1, n):
			if t3[i] >= SpawnBudgetGuard.wave_cap(i, n, majors, rules): continue
			var w := 1.0
			if i in majors: w = 1.8
			elif (i - 1) in majors: w = 0.5
			if i == n - 1 and bool(rules["boss"]): w *= 0.40
			var score := (float(t3[i]) + 0.35 + float((batches[i] as Array).size()) * 0.035) / w
			if score < best_score:
				best = i
				best_score = score
		if best >= 0:
			(batches[best] as Array).append(entry)
			t3[best] += 1
