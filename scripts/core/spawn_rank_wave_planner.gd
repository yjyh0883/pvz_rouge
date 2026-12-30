extends RefCounted
class_name SpawnRankWavePlanner


static func distribute(batches: Array, majors: Array[int]) -> void:
	var rules: Dictionary = {}
	var elites: Array[Dictionary] = []
	var early_buckets: Array[Dictionary] = []
	var n := batches.size()
	var late_lo := maxi(1, n - 2)
	for b_v in batches:
		for e_v in (b_v as Array):
			if e_v is Dictionary and (e_v as Dictionary).has("rank_rules"):
				rules = (e_v as Dictionary).get("rank_rules", {}) as Dictionary
				break
		if not rules.is_empty():
			break
	var is_stage0 := int(rules.get("stage", -1)) == 0
	for i in range(n):
		var batch: Array = batches[i]
		for j in range(batch.size() - 1, -1, -1):
			var entry := batch[j] as Dictionary
			if not entry.has("spawn_rank"): continue
			var rank := int(entry["spawn_rank"])
			if rank == 3:
				elites.append(entry)
				batch.remove_at(j)
			elif is_stage0 and str(entry.get("id", "")) == "bucket" and i < late_lo:
				early_buckets.append(entry)
				batch.remove_at(j)
			elif rank == 2 and i == 0 and n > 1:
				(batches[1] as Array).append(entry)
				batch.remove_at(j)
	if rules.is_empty(): return
	if is_stage0 and not early_buckets.is_empty():
		for k in range(early_buckets.size()):
			var tgt := n - 1 - (k % maxi(1, n - late_lo))
			(batches[tgt] as Array).append(early_buckets[k])
	var mech_live: int = int(rules.get("mech_live", 0))
	var wave_mechs: Array = []
	for i in range(n):
		var mset: Dictionary = {}
		for ev in (batches[i] as Array):
			if ev is Dictionary and not bool((ev as Dictionary).get("boss", false)):
				var mg: String = SpawnBudgetGuard.get_concurrent_mech_group(str((ev as Dictionary).get("id", "")))
				if mg != "":
					mset[mg] = true
		wave_mechs.append(mset)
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
		var mech: String = SpawnBudgetGuard.get_concurrent_mech_group(str(entry.get("id", "")))
		var best := -1
		for strict_pass: int in range(2):
			var best_score := INF
			for i in range(1, n):
				if t3[i] >= SpawnBudgetGuard.wave_cap(i, n, majors, rules): continue
				var mset_i: Dictionary = wave_mechs[i] as Dictionary
				if strict_pass == 0 and mech != "" and mech_live > 0 and not mset_i.has(mech) and mset_i.size() >= mech_live:
					continue
				var w := 1.0
				if i in majors: w = 1.8
				elif (i - 1) in majors: w = 0.5
				if i == n - 1 and bool(rules["boss"]): w *= 0.40
				if mech != "" and mset_i.has(mech): w *= 1.35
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
				break
		if best >= 0:
			(batches[best] as Array).append(entry)
			t3[best] += 1
			if mech != "":
				(wave_mechs[best] as Dictionary)[mech] = true
