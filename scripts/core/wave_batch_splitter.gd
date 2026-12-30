extends RefCounted
class_name WaveBatchSplitter

## 单关多小波切批器（第 1 波轻怪热身 -> 中段逐级加压 -> 大波次固定 1 只旗帜领衔主力，零 Autoload 静态引用）

const _LIGHT_IDS := ["basic", "cone", "frost_cone", "imp"]
const _HEAVY_IDS := ["football", "jackinthebox", "zomboni", "dancing", "disco_dancing", "gargantuar", "giga_gargantuar", "catapult", "ladder", "frost_bucket", "bobsled"]


static func _dr() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func get_major_wave_indices(n: int) -> Array[int]:
	var count := maxi(1, n)
	if count <= 1:
		return [0]
	if count <= 4:
		return [count - 1]
	if count <= 6:
		return [2, count - 1]
	if count == 7:
		return [2, 4, 6]
	return [2, 5, count - 1]


static func split_entries(entries: Array, n: int) -> Array:
	entries = ZombieNaturalPool.sanitize_entries(entries)
	var wave_cnt := maxi(1, n)
	if entries.any(func(e: Dictionary)->bool: return e.has("early_wave")): return EarlyBossCatalog.split(entries,wave_cnt)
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
	var ranked := false
	for item in entries:
		var d: Dictionary = (item as Dictionary).duplicate(true)
		var zid := str(d.get("id", "basic"))
		var rank := int(d.get("spawn_rank", -1))
		ranked = ranked or rank >= 0
		if zid == "flag" or bool(d.get("wave_lead", false)) or bool(d.get("mid_lead", false)):
			continue
		if bool(d.get("boss", false)):
			bosses.append(d)
		elif bool(d.get("yeti", false)) or zid == "yeti_treasure":
			yetis.append(d)
		elif bool(d.get("golden", false)):
			goldens.append(d)
		elif rank == 3 or (rank < 0 and SquadPoolExtended.classify_tier(zid, _threat(d)) == "heavy"):
			heavy.append(d)
		elif rank in [0, 1] or (rank < 0 and SquadPoolExtended.classify_tier(zid, _threat(d)) == "light"):
			light.append(d)
		else:
			mid.append(d)

	light.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) < _threat(b))
	mid.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) > _threat(b))
	heavy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _threat(a) > _threat(b))

	var load: Array[float] = []
	for _i in range(wave_cnt):
		load.append(0.0)

	var total_non_flag := bosses.size() + yetis.size() + goldens.size() + light.size() + mid.size() + heavy.size()
	var is_small_early := total_non_flag <= 20
	var w0_target := mini(light.size(), (3 if is_small_early else 4) if ranked else (1 if is_small_early else 2))
	for _k in range(w0_target):
		var basic_i := -1
		for li in range(light.size()):
			if str((light[li] as Dictionary).get("id", "")) == "basic":
				basic_i = li
				break
		var ld: Dictionary = light[basic_i] if basic_i >= 0 else light.pop_front()
		if basic_i >= 0:
			light.remove_at(basic_i)
		(out[0] as Array).append(ld)
		load[0] += _threat(ld)
	# 特色预告怪：小关延后至第 2 小波（符合原版首波仅普通僵尸破冰），大关仍置于首波尾部
	if wave_cnt >= 4 and not mid.is_empty():
		var sc_idx := -1
		for mi in range(mid.size() - 1, -1, -1):
			if str((mid[mi] as Dictionary).get("id", "")) in SquadPoolExtended.PREVIEW_SCOUT_ALLOW:
				sc_idx = mi
				break
		if sc_idx >= 0:
			var preview_scout: Dictionary = mid[sc_idx]
			mid.remove_at(sc_idx)
			var sc_wave := 1 if (is_small_early and wave_cnt >= 2) else 0
			(out[sc_wave] as Array).append(preview_scout)
			load[sc_wave] += _threat(preview_scout)

	var major_heavy_target := mini(heavy.size(), maxi(1, ceili(float(heavy.size()) * 0.55)))
	var rev_majors := majors.duplicate()
	rev_majors.reverse()
	for hi in range(major_heavy_target):
		var hd: Dictionary = heavy.pop_front()
		var tgt := int(rev_majors[hi % rev_majors.size()])
		(out[tgt] as Array).append(hd)
		load[tgt] += _threat(hd)
	var heavy_start := maxi(1, wave_cnt / 2)
	var is_stage0 := Act1RosterHelper.is_entries_stage0(entries)
	var late_mid: Array = []
	var regular_mid: Array = []
	for mv in mid:
		if Act1RosterHelper.is_stage1_late_bucket(mv as Dictionary, is_stage0):
			late_mid.append(mv)
		else:
			regular_mid.append(mv)
	_distribute_range(heavy, out, load, heavy_start, wave_cnt - 1, wave_cnt, majors)
	_distribute_range(regular_mid, out, load, 1, wave_cnt - 1, wave_cnt, majors)
	if not late_mid.is_empty():
		var late_lo := maxi(1, wave_cnt - 2)
		(out[wave_cnt - 1] as Array).append(late_mid[0])
		load[wave_cnt - 1] += _threat(late_mid[0] as Dictionary)
		if late_mid.size() > 1:
			_distribute_range(late_mid.slice(1), out, load, late_lo, wave_cnt - 1, wave_cnt, majors)
	_distribute_range(light, out, load, 1, wave_cnt - 1, wave_cnt, majors)

	for gd_i in range(goldens.size()):
		var g_tgt := int(rev_majors[gd_i % rev_majors.size()])
		(out[g_tgt] as Array).append(goldens[gd_i])
	for yd in yetis:
		(out[maxi(1, (wave_cnt - 1) / 2)] as Array).append(yd)
	for bd in bosses:
		(out[wave_cnt - 1] as Array).append(bd)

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
				if not bool(cand.get("boss", false)) and not bool(cand.get("wave_lead", false)) and not Act1RosterHelper.is_stage1_late_bucket(cand, is_stage0):
					(out[i] as Array).append(cand)
					arr_d.remove_at(idx)
					break

	SpawnRankWavePlanner.distribute(out, majors)
	_apply_flag_horde_floor(out, majors, total_non_flag, wave_cnt)
	for m_idx in majors:
		(out[m_idx] as Array).append({"id": "flag", "golden": false, "wave_lead": true, "banner": "final" if m_idx == wave_cnt - 1 else "huge"})
	# 标记 1 个非首尾、非大旗中段小波作为节奏事件波（疾袭/重甲）
	if wave_cnt >= 5:
		for ev_i in range(1, wave_cnt - 1):
			if ev_i in majors:
				continue
			var ev_arr := out[ev_i] as Array
			if ev_arr.size() >= 3:
				var has_heavy := false
				for it in ev_arr:
					if SquadPoolExtended.classify_tier(str((it as Dictionary).get("id", "")), _threat(it as Dictionary)) == "heavy":
						has_heavy = true
						break
				(ev_arr[0] as Dictionary)["wave_event"] = "armor" if has_heavy else "surge"
				break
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


static func _apply_flag_horde_floor(out: Array, majors: Array[int], total_non_flag: int, n: int) -> void:
	if n < 2 or majors.is_empty():
		return
	var mid_floor := 10 if total_non_flag <= 24 else (15 if total_non_flag <= 55 else 20)
	var final_floor := 13 if total_non_flag <= 24 else (20 if total_non_flag <= 55 else 26)
	var allow_cone := total_non_flag >= 20
	for m_idx in majors:
		var arr := out[m_idx] as Array
		var target := final_floor if m_idx == n - 1 else mid_floor
		var need := mini(6, maxi(0, target - arr.size()))
		for k in range(need):
			var use_cone := allow_cone and (k % 3 == 2)
			arr.append({
				"id": "cone" if use_cone else "basic",
				"golden": false,
				"spawn_rank": 1 if use_cone else 0,
				"flag_surge": true,
			})


static func _weight(index: int, n: int, majors: Array[int] = []) -> float:
	var base := 0.85 + 0.35 * float(index)
	if index == n - 1:
		return base * 2.75
	if index in majors:
		return base * 2.30
	return base


static func _threat(entry: Dictionary) -> float:
	var zid := str(entry.get("id", "basic"))
	var dr := _dr()
	var zd := dr.call("get_zombie", zid) as ZombieData if dr else null
	if zd != null:
		return float(maxi(8, zd.threat_cost))
	return 10.0
