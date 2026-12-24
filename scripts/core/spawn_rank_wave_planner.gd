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
	elites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return ClassicRosterPlanner.get_base_threat_cost(str(a.get("id", "basic"))) > ClassicRosterPlanner.get_base_threat_cost(str(b.get("id", "basic")))
	)
	var t3: Array[int] = []
	t3.resize(n)
	t3.fill(0)
	var first_major := majors[0] if not majors.is_empty() else (n - 1)
	var last_major := majors[majors.size() - 1] if not majors.is_empty() else (n - 1)
	for entry in elites:
		var cost := ClassicRosterPlanner.get_base_threat_cost(str(entry.get("id", "basic")))
		var best := -1
		var best_score := INF
		for i in range(1, n):
			if t3[i] >= SpawnBudgetGuard.wave_cap(i, n, majors, rules): continue
			var w := 1.0
			if i in majors: w = 1.8
			elif (i - 1) in majors: w = 0.5
			if i == n - 1 and bool(rules["boss"]): w *= 0.40
			if majors.size() >= 2:
				if cost >= 100:
					if i == last_major or (i == n - 1 and not bool(rules["boss"])): w *= 2.2
					elif i <= first_major: w *= 0.22
				elif cost >= 50:
					if i >= n / 2: w *= 1.5
					elif i <= first_major: w *= 0.35
				elif cost <= 40 and i == first_major:
					w *= 1.25
			var score := (float(t3[i]) + 0.35 + float((batches[i] as Array).size()) * 0.035) / w
			if score < best_score:
				best = i
				best_score = score
		if best >= 0:
			(batches[best] as Array).append(entry)
			t3[best] += 1
