extends RefCounted
class_name FlagWaveStaggerHelper

## 原版 PvZ1 旗帜波 / 大波分批错峰刷怪编排器（零 Autoload 静态引用）
## 输出均按时间先后顺序（索引 0 最先出场）；ZombieSpawner 从队列末尾 pop，调用方需逆序压入 queue。

const X_STAGGER_OFFSETS: Array[float] = [0.0, 18.0, 34.0, 10.0, 28.0, 42.0]
const NORMAL_X_OFFSETS: Array[float] = [0.0, 14.0, 28.0, 8.0, 22.0]


static func resolve_flag_batch_count(main_count: int) -> int:
	if main_count <= 2:
		return 1
	if main_count <= 5:
		return 2
	if main_count <= 11:
		return 3
	if main_count <= 19:
		return 4
	if main_count <= 29:
		return 5
	return 6


static func _compute_batch_sizes(main_count: int, num_batches: int) -> Array[int]:
	var sizes: Array[int] = []
	if main_count <= 0 or num_batches <= 1:
		sizes.append(maxi(0, main_count))
		return sizes
	var used := 0
	var ratios: Array[float] = []
	if num_batches == 2:
		ratios = [0.45]
	elif num_batches == 3:
		ratios = [0.30, 0.35]
	elif num_batches == 4:
		ratios = [0.25, 0.25, 0.25]
	elif num_batches == 5:
		ratios = [0.18, 0.20, 0.20, 0.21]
	else:
		ratios = [0.15, 0.16, 0.17, 0.17, 0.17]
	for i in range(num_batches - 1):
		var take := maxi(1, int(round(float(main_count) * ratios[i])))
		var max_allowed := main_count - used - (num_batches - 1 - i)
		take = clampi(take, 1, maxi(1, max_allowed))
		sizes.append(take)
		used += take
	sizes.append(maxi(0, main_count - used))
	return sizes


static func build_flag_wave_chronological(
	flag_lead: Dictionary,
	light_in: Array[Dictionary],
	heavy_in: Array[Dictionary],
	yeti_list: Array[Dictionary],
	boss_list: Array[Dictionary],
	eff_interval: float,
	surge_m: float,
	horn_elite: Dictionary = {}
) -> Array[Dictionary]:
	var light: Array[Dictionary] = light_in.duplicate()
	var t2_mid: Array[Dictionary] = []
	var t3_elite: Array[Dictionary] = []
	for e in heavy_in:
		if int(e.get("spawn_rank", -1)) == 3:
			t3_elite.append(e)
		else:
			t2_mid.append(e)
	light.shuffle()
	t2_mid.shuffle()
	t3_elite.shuffle()

	var main_count := light.size() + t2_mid.size() + t3_elite.size() + yeti_list.size() + (0 if horn_elite.is_empty() else 1)
	var num_batches := resolve_flag_batch_count(main_count)
	var target_sizes := _compute_batch_sizes(main_count, num_batches)
	var batches: Array = []
	for _b in range(num_batches):
		batches.append([])

	# 预置雪人与号角精英到中后段批次
	var yeti_batch := num_batches / 2
	for yt in yeti_list:
		(batches[yeti_batch] as Array).append(yt)
	if not horn_elite.is_empty():
		var h_batch := mini(num_batches - 1, maxi(1, num_batches - 2))
		(batches[h_batch] as Array).append(horn_elite)

	# 梯队填装：第 0 批优先纯轻怪（兜底才补 T2，尽量避免 T3），后续批次依次先轻后重
	var b0_cap := target_sizes[0]
	var b0 := batches[0] as Array
	while b0.size() < b0_cap and not light.is_empty():
		b0.append(light.pop_front())
	while b0.size() < b0_cap and not t2_mid.is_empty():
		b0.append(t2_mid.pop_front())
	while b0.size() < b0_cap and not t3_elite.is_empty():
		b0.append(t3_elite.pop_front())

	var rem_pool: Array[Dictionary] = []
	rem_pool.append_array(light)
	rem_pool.append_array(t2_mid)
	rem_pool.append_array(t3_elite)
	var cursor := 0
	for b in range(1, num_batches):
		var barr := batches[b] as Array
		while barr.size() < target_sizes[b] and cursor < rem_pool.size():
			barr.append(rem_pool[cursor])
			cursor += 1
	while cursor < rem_pool.size():
		(batches[num_batches - 1] as Array).append(rem_pool[cursor])
		cursor += 1

	# 若前导批次仍混入空批，移除空批并重新计数
	var non_empty: Array = []
	for barr_v in batches:
		var barr := barr_v as Array
		if not barr.is_empty():
			non_empty.append(barr)
	var eff_batches := non_empty.size()

	# 计算原版节奏延迟
	var flag_lead_delay := clampf(1.15 * surge_m, 0.85, 1.30)
	var in_batch_delay := clampf(eff_interval * 0.34, 0.30, 0.56) * surge_m
	var base_gap := clampf(eff_interval * 1.15, 1.65, 2.40) * surge_m
	if eff_batches >= 5:
		in_batch_delay = maxf(0.22, in_batch_delay * 0.78)
		base_gap = maxf(1.48, base_gap * 0.78)
	elif eff_batches >= 4:
		if main_count >= 14:
			in_batch_delay = maxf(0.26, in_batch_delay * 0.88)
		base_gap = maxf(1.50, base_gap * 0.85)

	var out: Array[Dictionary] = []
	if not flag_lead.is_empty():
		flag_lead["delay"] = flag_lead_delay
		flag_lead["formation_offset"] = 0.0
		flag_lead["flag_sub_batch"] = -1
		out.append(flag_lead)

	for b in range(eff_batches):
		var raw_b := non_empty[b] as Array
		var front: Array[Dictionary] = []
		var elites: Array[Dictionary] = []
		for item_v in raw_b:
			var d := item_v as Dictionary
			if int(d.get("spawn_rank", -1)) == 3:
				elites.append(d)
			else:
				front.append(d)
		front.shuffle()
		front.append_array(elites)
		var gap_scale := lerpf(0.92, 1.08, float(b) / float(maxi(1, eff_batches - 2))) if eff_batches >= 3 else 1.0
		for k in range(front.size()):
			var e := front[k]
			e["flag_sub_batch"] = b
			if not e.has("formation_offset"):
				e["formation_offset"] = X_STAGGER_OFFSETS[(b * 3 + k) % X_STAGGER_OFFSETS.size()]
			var is_last_in_batch := (k == front.size() - 1)
			var has_more := (b < eff_batches - 1)
			e["delay"] = (base_gap * gap_scale) if (is_last_in_batch and has_more) else in_batch_delay
			out.append(e)

	for bi in range(boss_list.size()):
		var boss_e := boss_list[bi]
		boss_e["delay"] = 1.6
		boss_e["flag_sub_batch"] = eff_batches
		out.append(boss_e)
	return out


static func build_normal_wave_chronological(
	light_in: Array[Dictionary],
	heavy_in: Array[Dictionary],
	yeti_list: Array[Dictionary],
	boss_list: Array[Dictionary],
	eff_interval: float,
	surge_m: float
) -> Array[Dictionary]:
	var light: Array[Dictionary] = light_in.duplicate()
	var heavy: Array[Dictionary] = heavy_in.duplicate()
	light.shuffle()
	heavy.shuffle()
	var item_delay := clampf(eff_interval * 0.42, 0.35, 0.75) * surge_m
	var out: Array[Dictionary] = []
	var total_lh := light.size() + heavy.size()

	if total_lh >= 8:
		var half := total_lh / 2
		var first_b: Array[Dictionary] = []
		var second_b: Array[Dictionary] = []
		while first_b.size() < half and not light.is_empty():
			first_b.append(light.pop_front())
		while first_b.size() < half and not heavy.is_empty():
			first_b.append(heavy.pop_front())
		second_b.append_array(light)
		second_b.append_array(heavy)
		first_b.shuffle()
		second_b.shuffle()
		var pause_gap := clampf(eff_interval * 0.80, 1.15, 1.65) * surge_m
		for k in range(first_b.size()):
			var e1 := first_b[k]
			e1["flag_sub_batch"] = 0
			if not e1.has("formation_offset"):
				e1["formation_offset"] = NORMAL_X_OFFSETS[k % NORMAL_X_OFFSETS.size()]
			e1["delay"] = pause_gap if k == first_b.size() - 1 else item_delay
			out.append(e1)
		var y_mid := second_b.size() / 2
		for yt in yeti_list:
			yt["delay"] = item_delay
			second_b.insert(y_mid, yt)
		for k in range(second_b.size()):
			var e2 := second_b[k]
			e2["flag_sub_batch"] = 1
			if not e2.has("formation_offset"):
				e2["formation_offset"] = NORMAL_X_OFFSETS[(k + 2) % NORMAL_X_OFFSETS.size()]
			e2["delay"] = item_delay
			out.append(e2)
	else:
		var pool: Array[Dictionary] = []
		pool.append_array(light)
		pool.append_array(heavy)
		pool.shuffle()
		var y_idx := mini(pool.size(), maxi(1, pool.size() / 2))
		for yt in yeti_list:
			yt["delay"] = item_delay
			pool.insert(y_idx, yt)
		for k in range(pool.size()):
			var e := pool[k]
			if not e.has("formation_offset"):
				e["formation_offset"] = NORMAL_X_OFFSETS[k % NORMAL_X_OFFSETS.size()]
			e["delay"] = item_delay
			out.append(e)

	for boss_e in boss_list:
		boss_e["delay"] = 1.6
		out.append(boss_e)
	return out
