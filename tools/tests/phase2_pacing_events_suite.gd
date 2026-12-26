extends RefCounted
class_name Phase2PacingEventsSuite

## Phase 2 Batch B 独立回归套件：波次节奏过渡、F14/F21 首领护栏与全局事件类别权重

class GuardGame extends Node:
	var wave_director: NodeWaveDirector = NodeWaveDirector.new()


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- V. Phase 2 Batch B 波次节奏与事件类别权重 ----------")
	var old_tel: bool = RunTelemetryService.enabled
	RunTelemetryService.enabled = false
	_test_floor_dmg_and_late_pacing(r)
	await _test_spawner_and_10s_threat_peak(r)
	_test_flag_wave_stagger(r)
	_test_boss_f14_f21_guardrails(r)
	_test_boss_config_isolation_and_guard_scope(r)
	_test_event_category_weights(r)
	RunTelemetryService.enabled = old_tel
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _test_floor_dmg_and_late_pacing(r: Node) -> void:
	var act2_f1 := TowerActConfig.LAYERS_PER_ACT + 1
	var act3_f1 := 2 * TowerActConfig.LAYERS_PER_ACT + 1
	var dmg_ok := is_equal_approx(BalanceCurveService.get_floor_dmg_mult(1, TowerActConfig.LAYERS_PER_ACT, 1.00), 1.00)
	dmg_ok = dmg_ok and is_equal_approx(BalanceCurveService.get_floor_dmg_mult(2, act2_f1, 1.65), 1.45)
	dmg_ok = dmg_ok and is_equal_approx(BalanceCurveService.get_floor_dmg_mult(2, act2_f1 + 1, 1.65), 1.45)
	dmg_ok = dmg_ok and is_equal_approx(BalanceCurveService.get_floor_dmg_mult(2, act2_f1 + 2, 1.65), 1.65)
	dmg_ok = dmg_ok and is_equal_approx(BalanceCurveService.get_floor_dmg_mult(3, act3_f1, 2.50), 2.15)
	dmg_ok = dmg_ok and is_equal_approx(BalanceCurveService.get_floor_dmg_mult(3, act3_f1 + 1, 2.50), 2.15)
	dmg_ok = dmg_ok and is_equal_approx(BalanceCurveService.get_floor_dmg_mult(3, act3_f1 + 2, 2.50), 2.50)
	_ok(r, dmg_ok, "Batch B1: Act II/III 前两层啃伤平缓过渡 (1.45/2.15) 且第 3 层恢复")

	var f_pre := 3 * TowerActConfig.LAYERS_PER_ACT - 5
	var f_mid := 3 * TowerActConfig.LAYERS_PER_ACT - 3
	var f_end := 3 * TowerActConfig.LAYERS_PER_ACT - 1
	var p16 := BalanceCurveService.adjust_late_normal_pacing(f_pre, true, 7, 2000, true)
	var p18 := BalanceCurveService.adjust_late_normal_pacing(f_mid, true, 8, 2400, true)
	var p20 := BalanceCurveService.adjust_late_normal_pacing(f_end, true, 7, 2816, true)
	var p18_el := BalanceCurveService.adjust_late_normal_pacing(f_mid, false, 8, 2400, true)
	var p18_off := BalanceCurveService.adjust_late_normal_pacing(f_mid, true, 8, 2400, false)
	var pace_ok := int(p16["sub_waves"]) == 7 and not bool(p16["compressed"])
	pace_ok = pace_ok and int(p18["sub_waves"]) == 6 and int(p18["budget"]) == 1800 and bool(p18["compressed"])
	pace_ok = pace_ok and int(p20["sub_waves"]) == 6 and int(p20["budget"]) == 2414 and bool(p20["compressed"])
	pace_ok = pace_ok and int(p18_el["sub_waves"]) == 8 and not bool(p18_el["compressed"])
	pace_ok = pace_ok and int(p18_off["sub_waves"]) == 8 and not bool(p18_off["compressed"])
	_ok(r, pace_ok, "Batch B2: Act3 末段常规战封顶 6 小波（按比例缩放预算），精英/开关外不变",
		"mid=%s end=%s" % [str(p18), str(p20)])

	var dr: Node = r.get_node("/root/DataRegistry")
	var th := dr.call("get_theme", "day_frontyard") as ThemeData
	var rng := RunRngService.derive_rng(88101, "b2_check", 18)
	var n18 := MapNode.new(); n18.node_type = MapNode.NodeType.BATTLE; n18.col = TowerActConfig.LAYERS_PER_ACT - 3
	MapEncounterBuilder.populate_node_blueprint(n18, th, rng, "normal", 3)
	var n18_e := MapNode.new(); n18_e.node_type = MapNode.NodeType.ELITE; n18_e.col = TowerActConfig.LAYERS_PER_ACT - 3
	MapEncounterBuilder.populate_node_blueprint(n18_e, th, rng, "normal", 3)
	var n21_b := MapNode.new(); n21_b.node_type = MapNode.NodeType.BOSS; n21_b.col = TowerActConfig.LAYERS_PER_ACT
	MapEncounterBuilder.populate_node_blueprint(n21_b, th, rng, "normal", 3)
	var flag_18 := 0
	for e in n18.spawn_entries:
		if str((e as Dictionary).get("id", "")) == "flag":
			flag_18 += 1
	var exp_flags_18 := WaveBatchSplitter.get_major_wave_indices(6).size()
	_ok(r, n18.sub_waves == 6 and flag_18 == exp_flags_18 and n18_e.sub_waves == 8 and n21_b.sub_waves == 7,
		"Batch B2: 主线 36 层末段常规 6 波(%d旗)、精英 8 波、F36 首领 7 波" % exp_flags_18,
		"n18=%d(flag=%d) el=%d boss=%d" % [n18.sub_waves, flag_18, n18_e.sub_waves, n21_b.sub_waves])
	_test_extended_variety_and_waves(r, dr, th)


static func _test_extended_variety_and_waves(r: Node, dr: Node, th: ThemeData) -> void:
	var squads_valid := SquadPoolExtended.EXTENDED_SQUADS.size() == 11
	for sq_v in SquadPoolExtended.EXTENDED_SQUADS:
		var sq := sq_v as Dictionary
		for zid in (sq.get("core", []) as Array):
			if dr.call("get_zombie", str(zid)) == null:
				squads_valid = false
	var n1 := MapNode.new(); n1.node_type = MapNode.NodeType.BATTLE; n1.col = 1
	MapEncounterBuilder.populate_node_blueprint(n1, th, RunRngService.derive_rng(9101, "ext_f1", 1), "normal", 1)
	var f1_types: Dictionary = {}
	for e in n1.spawn_entries:
		var zid := str((e as Dictionary).get("id", ""))
		if zid != "flag":
			f1_types[zid] = true
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9102)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 10, "scene_id": "pool_canal"})
	var tr_node := TravelRoundDirector.build_round_node(rd, dr)
	var has_dual := "×" in str(tr_node.wave_mod.get("squad_name", ""))
	var has_water := false
	for e in tr_node.spawn_entries:
		if str((e as Dictionary).get("id", "")).begins_with("canal_") or str((e as Dictionary).get("id", "")) == "dolphin_rider":
			has_water = true
	var tier_ok := SquadPoolExtended.classify_tier("canal_sailor", 46.0) == "heavy" and SquadPoolExtended.classify_tier("pansidong_guard", 52.0) == "heavy"
	var ev_found := false
	for b in NodeWaveDirector.split_entries(tr_node.spawn_entries, tr_node.sub_waves):
		for e in (b as Array):
			if (e as Dictionary).has("wave_event"):
				ev_found = true
	var wd_chk := NodeWaveDirector.new()
	wd_chk.total_waves = 2; wd_chk.batches = [[{"id": "basic"}], [{"id": "cone"}]]; wd_chk.sub_index = 0
	var sp_chk := ZombieSpawner.new()
	sp_chk.wave_active = true; sp_chk.is_spawning = true; sp_chk.is_waiting_for_wave = false
	sp_chk.spawn_queue.assign([{"id": "flag"}])
	var ec_safe := wd_chk.can_early_call(sp_chk) == 0
	sp_chk.free(); wd_chk.free()
	var esc_cap_ok := is_equal_approx(NodeWaveDirector.HP_ESCALATION_CAP, 1.25)
	_ok(r, squads_valid and n1.sub_waves == 4 and f1_types.size() >= 3 and has_dual and has_water and tr_node.sub_waves >= 6 and tier_ok and ev_found and ec_safe and esc_cap_ok,
		"波次多样性重设计: 11套扩展编队有效/首战4波>=3怪/旅行R10双编队+水怪+事件波/early_call队列安全/末波血封顶1.25x",
		"sq=%s n1=%d(%d种) dual=%s water=%s tr_sub=%d tier=%s ev=%s ec=%s cap=%s" % [str(squads_valid), n1.sub_waves, f1_types.size(), str(has_dual), str(has_water), tr_node.sub_waves, str(tier_ok), str(ev_found), str(ec_safe), str(esc_cap_ok)])


static func _test_spawner_and_10s_threat_peak(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var th := dr.call("get_theme", "day_frontyard") as ThemeData
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 20261218)
	rd.set("current_map", {"layers": []})

	var sp := ZombieSpawner.new()
	r.add_child(sp)
	var wm_calm := {"id": "calm", "count_mult": 1.0, "exp_mult": 1.0, "speed_mult": 1.0}
	var dummy_entries := [{"id": "basic", "golden": false}]
	var sp_ok := true
	var a2_1 := TowerActConfig.LAYERS_PER_ACT + 1
	var a3_1 := 2 * TowerActConfig.LAYERS_PER_ACT + 1
	for pair in [[2, a2_1, 1.45], [2, a2_1 + 2, 1.65], [3, a3_1, 2.15], [3, a3_1 + 2, 2.50]]:
		rd.set("current_act", int(pair[0]))
		sp.start_node_wave(int(pair[1]), th, wm_calm, dummy_entries, 0.0, 1.0, 0)
		if not is_equal_approx(sp.dmg_mult, float(pair[2])):
			sp_ok = false
	sp.start_node_wave(22, th, {"id": "calm", "travel_mode": true, "travel_dmg_mult": 3.15}, dummy_entries, 0.0, 1.0, 0)
	sp_ok = sp_ok and is_equal_approx(sp.dmg_mult, 3.15)
	sp.is_spawning = false; sp.wave_active = false; sp.spawn_queue.clear()
	_ok(r, sp_ok, "Batch B1: ZombieSpawner 实装地图按层啃伤过渡且保留旅行模式覆写")

	var peak_ok := true
	var summary_parts: Array[String] = []
	for fl_case in [[4, 18], [6, 20]]:
		var col_c: int = int(fl_case[0]); var gf_c: int = int(fl_case[1])
		var before_peaks: Array[float] = []
		var after_peaks: Array[float] = []
		for si in range(25):
			var node_after := MapNode.new(); node_after.node_type = MapNode.NodeType.BATTLE; node_after.col = col_c
			MapEncounterBuilder.populate_node_blueprint(node_after, th, RunRngService.derive_rng(6100 + si, "b2_peak", gf_c), "normal", 3)
			after_peaks.append(_calc_max_10s_threat(node_after, gf_c, th, sp, rd, dr))

			var node_before := MapNode.new(); node_before.node_type = MapNode.NodeType.BATTLE; node_before.col = col_c
			node_before.act_index = 3; node_before.wave_num = gf_c; node_before.sub_waves = 7
			node_before.time_of_day = node_after.time_of_day
			node_before.terrain_preset = node_after.terrain_preset
			node_before.wave_mod = node_after.wave_mod.duplicate(true)
			var b_rng := RunRngService.derive_rng(6100 + si, "b2_peak_ref", gf_c)
			var d_cfg := DifficultyConfig.get_tier("normal")
			var act_cfg := TowerActConfig.get_act(3)
			var gf_f := float(gf_c - 1)
			var full_b := int(round((150.0 + gf_f * 54.0 + gf_f * gf_f * 3.0) * float(act_cfg["budget_mult"]) * float(node_before.wave_mod.get("count_mult", 1.0)) * float(d_cfg["budget_mult"])))
			var raw_pool: Array = dr.call("query_zombies_by_tags", th.zombie_pool_tags, 999) as Array
			var pool := TowerActConfig.filter_act_zombie_pool(raw_pool, 3, col_c, node_before.time_of_day, false)
			if not EncounterSquadCatalog.fill_themed_budget(node_before, pool, full_b, dr, b_rng, 3, col_c, false, [], false):
				MapEncounterBuilder._fill_three_pool_budget(node_before, pool, full_b, b_rng)
			before_peaks.append(_calc_max_10s_threat(node_before, gf_c, th, sp, rd, dr))
		before_peaks.sort(); after_peaks.sort()
		var med_b := before_peaks[before_peaks.size() / 2]
		var med_a := after_peaks[after_peaks.size() / 2]
		var ratio := med_a / maxf(1.0, med_b)
		if ratio > 1.10:
			peak_ok = false
		summary_parts.append("F%d:%.1f->%.1f(%.2fx)" % [gf_c, med_b, med_a, ratio])
	sp.is_spawning = false; sp.wave_active = false; sp.spawn_queue.clear()
	sp.queue_free()
	await r.get_tree().process_frame
	_ok(r, peak_ok, "Batch B2: F18/F20 缩波后 10s 进场威胁峰值增幅 <= +10%", ", ".join(summary_parts))


static func _calc_max_10s_threat(node: MapNode, gf: int, th: ThemeData, sp: ZombieSpawner, rd: Node, dr: Node) -> float:
	var batches := NodeWaveDirector.split_entries(node.spawn_entries, node.sub_waves)
	var majors := NodeWaveDirector.get_major_wave_indices(node.sub_waves)
	var timeline: Array[Dictionary] = []
	var t_cur := 0.0
	rd.set("current_act", 3)
	for bi in range(batches.size()):
		if bi > 0:
			t_cur += NodeWaveDirector.INTERMISSION_FINAL if (bi in majors) else NodeWaveDirector.INTERMISSION
		sp.start_node_wave(gf, th, node.wave_mod, batches[bi] as Array, -1.0 if bi == 0 else 0.0, 1.0, bi)
		for qi in range(sp.spawn_queue.size() - 1, -1, -1):
			var qe := sp.spawn_queue[qi] as Dictionary
			var zd := dr.call("get_zombie", str(qe.get("id", "basic"))) as ZombieData
			var th_val := float(maxi(8, zd.threat_cost)) if zd != null else 10.0
			timeline.append({"t": t_cur, "th": th_val})
			t_cur += float(qe.get("delay", sp.spawn_interval))
	var max_win := 0.0
	var right := 0
	var win_sum := 0.0
	for left in range(timeline.size()):
		while right < timeline.size() and float(timeline[right]["t"]) - float(timeline[left]["t"]) <= 10.0:
			win_sum += float(timeline[right]["th"])
			right += 1
		max_win = maxf(max_win, win_sum)
		win_sum -= float(timeline[left]["th"])
	return max_win


static func _test_flag_wave_stagger(r: Node) -> void:
	var d_cfg := DifficultyConfig.get_tier("normal")
	var rd: Node = r.get_node("/root/RunData")
	var cases := [
		{"m": 4, "batches": 2, "boss": false, "yeti": false},
		{"m": 9, "batches": 3, "boss": false, "yeti": false},
		{"m": 16, "batches": 4, "boss": true, "yeti": true},
		{"m": 24, "batches": 5, "boss": false, "yeti": true},
		{"m": 34, "batches": 6, "boss": true, "yeti": true},
	]
	var all_ok := true
	var detail := ""
	for cs in cases:
		var m := int(cs["m"])
		var exp_b := int(cs["batches"])
		var has_boss := bool(cs["boss"])
		var has_yeti := bool(cs["yeti"])
		var entries: Array = [{"id": "flag", "golden": false, "wave_lead": true, "banner": "huge"}]
		var non_yeti := m - (1 if has_yeti else 0)
		for i in range(non_yeti):
			if i < non_yeti / 2:
				entries.append({"id": "basic", "spawn_rank": 0})
			elif i < non_yeti - maxi(1, non_yeti / 4):
				entries.append({"id": "cone", "spawn_rank": 2})
			else:
				entries.append({"id": "football", "spawn_rank": 3})
		if has_yeti:
			entries.append({"id": "yeti_treasure", "golden": true, "yeti": true})
		if has_boss:
			entries.append({"id": "gargantuar", "golden": true, "boss": true})
		var res := ZombieQueueBuilder.build_spawn_queue(entries, 12, 2, {}, d_cfg, 2, 1.5, 0.0, rd)
		var q: Array = res["queue"] as Array
		var pop_order: Array[Dictionary] = []
		for qi in range(q.size() - 1, -1, -1):
			pop_order.append(q[qi] as Dictionary)
		var exp_total := 1 + m + (1 if has_boss else 0)
		var flag_ok := (
			pop_order.size() == exp_total
			and str(pop_order[0].get("id", "")) == "flag"
			and float(pop_order[0].get("delay", 0.0)) >= 0.85
			and is_equal_approx(float(pop_order[0].get("formation_offset", -1.0)), 0.0)
		)
		var prev_b := -1
		var seen_b: Dictionary = {}
		var offsets: Dictionary = {}
		var mono_ok := true
		var b0_no_t3 := true
		var gap_ok := true
		var no_spike := true
		var boss_last := (not has_boss) or bool(pop_order[pop_order.size() - 1].get("boss", false))
		for idx in range(1, pop_order.size()):
			var cur := pop_order[idx]
			if float(cur.get("delay", 0.0)) <= 0.20:
				no_spike = false
			if bool(cur.get("boss", false)):
				continue
			var b := int(cur.get("flag_sub_batch", -99))
			if b < prev_b or b < 0:
				mono_ok = false
			if idx > 1 and b > prev_b:
				if float(pop_order[idx - 1].get("delay", 0.0)) < 1.35:
					gap_ok = false
			prev_b = b
			seen_b[b] = true
			offsets[float(cur.get("formation_offset", 0.0))] = true
			if b == 0 and int(cur.get("spawn_rank", -1)) == 3:
				b0_no_t3 = false
		var ok_case := flag_ok and mono_ok and b0_no_t3 and gap_ok and no_spike and boss_last and seen_b.size() == exp_b and offsets.size() >= 2
		if not ok_case:
			all_ok = false
			detail = "M=%d flag=%s mono=%s b0=%s gap=%s nsp=%s boss=%s bs=%d/%d off=%d" % [m, str(flag_ok), str(mono_ok), str(b0_no_t3), str(gap_ok), str(no_spike), str(boss_last), seen_b.size(), exp_b, offsets.size()]
	# 验证 SpawnRankRuntime 跨批不越界抓 fodder
	var rt := SpawnRankRuntime.new()
	rt.configure({"alive": 1, "icd": 4.5}, true)
	rt.elapsed = 10.0; rt.record(3, 1); rt.alive = 1
	var q_cross: Array[Dictionary] = [
		{"id": "basic", "spawn_rank": 0, "flag_sub_batch": 1},
		{"id": "football", "spawn_rank": 3, "flag_sub_batch": 0},
	]
	var cross_ok := rt.pick_queue_index(q_cross, 0) == -1
	q_cross.insert(1, {"id": "basic", "spawn_rank": 0, "flag_sub_batch": 0})
	cross_ok = cross_ok and rt.pick_queue_index(q_cross, 0) == 1
	# 验证原版旗帜波反差（旗帜波明显大于普通小波，且小关也有充足前锋尸群保底）
	var small_entries: Array = []
	for _si in range(16):
		small_entries.append({"id": "basic", "spawn_rank": 0})
	var sm_batches := WaveBatchSplitter.split_entries(small_entries, 4)
	var sm_flag_cnt := (sm_batches[3] as Array).size() - 1
	var sm_norm_avg := float((sm_batches[0] as Array).size() + (sm_batches[1] as Array).size() + (sm_batches[2] as Array).size()) / 3.0
	var contrast_ok := sm_flag_cnt >= 10 and float(sm_flag_cnt) > sm_norm_avg * 1.8
	_ok(r, all_ok and cross_ok and contrast_ok, "旗帜波分批错峰: 2-6 梯队先轻后重/旗帜领衔/批间停顿/横向错落/不跨批抓炮灰/2.3-2.75x大波反差", detail + (" cross=%s contrast=%s(%d vs %.1f)" % [str(cross_ok), str(contrast_ok), sm_flag_cnt, sm_norm_avg]))


static func _test_boss_f14_f21_guardrails(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var day_th := dr.call("get_theme", "day_frontyard") as ThemeData
	var c1 := BossSkillConfig.resolve_for_spawn(true, 1, "pansidong_queen", day_th)
	var c2 := BossSkillConfig.resolve_for_spawn(true, 2, "baiguling_banner", day_th)
	var c3 := BossSkillConfig.resolve_for_spawn(true, 3, "baiguling_lord", day_th)
	var cfg_ok := c1.prepare_duration >= 1.5 and c2.prepare_duration >= 1.5 and c3.prepare_duration >= 1.5
	_ok(r, cfg_ok, "Batch B3: 三幕专属首领技能前摇均 >= 1.5s",
		"A1=%.2f A2=%.2f A3=%.2f" % [c1.prepare_duration, c2.prepare_duration, c3.prepare_duration])

	var ice_boss_ok := true
	var v_lord := BossRosterCatalog.get_boss_by_id("a3_baiguling_marshal")
	var v_zomb := BossRosterCatalog.get_boss_by_id("a3_baiguling_lord")
	for si in range(30):
		var bn_l := MapNode.new(); bn_l.node_type = MapNode.NodeType.BOSS; bn_l.col = TowerActConfig.LAYERS_PER_ACT
		var bn_z := MapNode.new(); bn_z.node_type = MapNode.NodeType.BOSS; bn_z.col = TowerActConfig.LAYERS_PER_ACT
		MapEncounterBuilder.populate_node_blueprint(bn_l, day_th, RunRngService.derive_rng(7400 + si, "f14_ice"), "normal", 2, [], {"boss_variant": v_lord})
		MapEncounterBuilder.populate_node_blueprint(bn_z, day_th, RunRngService.derive_rng(7400 + si, "f14_ice"), "normal", 2, [], {"boss_variant": v_zomb})
		if bn_z.terrain_preset in ["ice_lanes", "frost_basin"]:
			if str(bn_z.env_hazard.get("primary", "")) == "blizzard" or str(bn_l.env_hazard.get("primary", "")) == "blizzard":
				ice_boss_ok = false
			for ph_v in (bn_z.env_hazard.get("timeline", []) as Array):
				if str((ph_v as Dictionary).get("primary", "")) == "blizzard":
					ice_boss_ok = false
			var bob_l := 0
			var bob_z := 0
			for e in bn_l.spawn_entries:
				if str((e as Dictionary).get("id", "")) == "bobsled":
					bob_l += 1
			for e in bn_z.spawn_entries:
				if str((e as Dictionary).get("id", "")) == "bobsled":
					bob_z += 1
			if bob_z != bob_l:
				ice_boss_ok = false
	_ok(r, ice_boss_ok, "Batch B3: F14 冰面首领节点不叠暴雪双封路且冰车巨霸不重复追加雪橇")

	var guard_ok := BossSkillExecutor.is_skill_blocked_by_final_wave_guard("summon_squad", "shockwave_stomp", 1200, true)
	guard_ok = guard_ok and BossSkillExecutor.is_skill_blocked_by_final_wave_guard("elemental_barrage", "summon_squad", 500, true)
	guard_ok = guard_ok and not BossSkillExecutor.is_skill_blocked_by_final_wave_guard("shockwave_stomp", "elemental_barrage", 500, true)
	guard_ok = guard_ok and not BossSkillExecutor.is_skill_blocked_by_final_wave_guard("summon_squad", "shockwave_stomp", 4000, true)
	guard_ok = guard_ok and not BossSkillExecutor.is_skill_blocked_by_final_wave_guard("summon_squad", "shockwave_stomp", 500, false)
	_ok(r, guard_ok, "Batch B3: F21 末两波召唤与强位移错峰护栏边界准确")


static func _test_boss_config_isolation_and_guard_scope(r: Node) -> void:
	var path: String = "user://batch_b_boss_%d.tres" % Time.get_ticks_usec()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_ok(r, false, "Batch B3: 创建独立首领配置测试夹具")
		return
	file.store_string('[gd_resource type="Resource" script_class="BossSkillConfig" load_steps=2 format=3]\n[ext_resource type="Script" path="res://scripts/boss/boss_skill_config.gd" id="1"]\n[resource]\nscript = ExtResource("1")\nprepare_duration = 2.0\n')
	file.close()
	var theme: ThemeData = ThemeData.new()
	theme.theme_id = "frostbite_cave"
	theme.boss_skill_config_path = path
	var source: BossSkillConfig = load(path) as BossSkillConfig
	var first: BossSkillConfig = BossSkillConfig.resolve_for_spawn(true, 2, "frost_bucket", theme)
	var second: BossSkillConfig = BossSkillConfig.resolve_for_spawn(true, 2, "frost_bucket", theme)
	first.prepare_duration = 0.1
	_ok(r, first != source and second != source and first != second and is_equal_approx(source.prepare_duration, 2.0) and is_equal_approx(second.prepare_duration, 2.0) and BossSkillConfig.resolve_for_spawn(false, 2, "frost_bucket", theme) == source,
		"Batch B3: 已达安全前摇的共享配置也逐次复制，互不污染且旅行保持原配置")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var rd: Node = r.get_node("/root/RunData")
	var max_f := TowerActConfig.TOTAL_ACTS * TowerActConfig.LAYERS_PER_ACT
	rd.call("reset_run")
	rd.set("current_act", 3)
	rd.set("current_wave", max_f)
	rd.set("current_map", {"layers": []})
	var gm: GuardGame = GuardGame.new()
	r.add_child(gm)
	gm.add_to_group("game_manager")
	gm.add_child(gm.wave_director)
	gm.wave_director.total_waves = 8
	gm.wave_director.sub_index = 6
	var ctrl: BossFsmController = BossFsmController.new()
	r.add_child(ctrl)
	var scoped: bool = ctrl._is_in_final_two_waves()
	gm.wave_director.sub_index = 5
	scoped = scoped and not ctrl._is_in_final_two_waves()
	gm.wave_director.sub_index = 7
	rd.set("current_wave", max_f - 1)
	scoped = scoped and not ctrl._is_in_final_two_waves()
	rd.set("current_wave", max_f)
	rd.set("current_map", {})
	scoped = scoped and not ctrl._is_in_final_two_waves()
	rd.set("current_wave", max_f + 6)
	scoped = scoped and not ctrl._is_in_final_two_waves()
	_ok(r, scoped, "Batch B3: 真实场景分组护栏仅限主线终局末两波，排除其他层和旅行")
	ctrl.free()
	gm.free()


static func _test_event_category_weights(r: Node) -> void:
	var all_evs := MapEventChainHelper.get_all_events()
	var mapped_ok := true
	var chain_cnt := 0
	for ev_v in all_evs:
		var ev := ev_v as Dictionary
		var eid := str(ev.get("id", ""))
		if ev.has("chain_req"):
			chain_cnt += 1
		elif not MapEventWeightHelper.has_explicit_category(eid):
			mapped_ok = false
	var weight_sum_ok := true
	for act_i in [1, 2, 3]:
		var ws := MapEventWeightHelper.get_act_weights(act_i)
		var sum_w := 0.0
		for k in ws:
			sum_w += float(ws[k])
		if absf(sum_w - 100.0) > 0.001:
			weight_sum_ok = false
	_ok(r, all_evs.size() >= 24 and chain_cnt == 2 and mapped_ok and weight_sum_ok,
		"Batch B4: %d 个常驻事件 100%% 分类覆盖 + 2 个链后续事件 + 三幕权重和为 100" % (all_evs.size() - chain_cnt))

	var det_ok := true
	var r_a := RunRngService.derive_rng(9911, "det")
	var r_b := RunRngService.derive_rng(9911, "det")
	var opts_a := {"used_events": [], "event_chains": {}}
	var opts_b := {"used_events": [], "event_chains": {}}
	for _i in range(15):
		if MapEventChainHelper.pick_event_for_map_node(r_a, 1, opts_a) != MapEventChainHelper.pick_event_for_map_node(r_b, 1, opts_b):
			det_ok = false
	var sub_pool: Array[String] = ["dave_pod", "ancient_grave", "vase_breaker"]
	var renorm_pick := MapEventWeightHelper.pick_weighted_from_pool(sub_pool, 1, RunRngService.derive_rng(502, "renorm"))
	var fb_pool: Array[String] = ["mystery_seed_1"]
	var zero_fb := MapEventWeightHelper.pick_weighted_from_pool(fb_pool, 2, RunRngService.derive_rng(503, "fb"))
	var ch_pick := MapEventChainHelper.pick_random_event_id(RunRngService.derive_rng(504, "chain"), 2, [], {"mystery_seed": 1})
	var ch_dedup := MapEventChainHelper.pick_random_event_id(RunRngService.derive_rng(504, "chain2"), 2, ["mystery_seed_2"], {"mystery_seed": 1})
	_ok(r, det_ok and (renorm_pick in sub_pool) and zero_fb == "mystery_seed_1" and ch_pick == "mystery_seed_2" and ch_dedup != "mystery_seed_2",
		"Batch B4: 固定种子可复现、空类归一化、零权重兜底与事件链优先保持有效")

	var dist_ok := true
	var dist_msgs: Array[String] = []
	var is_fast := bool(r.get("_fast_mode"))
	var mc_n := 1000 if is_fast else 10000
	var mc_tol := 0.06 if is_fast else 0.025
	for act_i in [1, 2, 3]:
		var counts := {}
		for c in MapEventWeightHelper.CATEGORY_ORDER:
			counts[c] = 0
		var mc_rng := RandomNumberGenerator.new()
		mc_rng.seed = 20260 + act_i
		for _n in range(mc_n):
			var eid := MapEventChainHelper.pick_random_event_id(mc_rng, act_i, [], {})
			var cat := MapEventWeightHelper.get_category(eid)
			counts[cat] = int(counts.get(cat, 0)) + 1
		var target_w := MapEventWeightHelper.get_act_weights(act_i)
		var max_diff := 0.0
		for cat in MapEventWeightHelper.CATEGORY_ORDER:
			var emp := float(counts[cat]) / float(mc_n)
			var tgt := float(target_w.get(cat, 0.0)) / 100.0
			var diff := absf(emp - tgt)
			max_diff = maxf(max_diff, diff)
			if diff > mc_tol:
				dist_ok = false
		dist_msgs.append("Act%d max_diff=%.3f(chain=%d)" % [act_i, max_diff, int(counts["chain_start"])])
	_ok(r, dist_ok, "Batch B4: %d 次三幕事件类别抽样偏差 <= %.1fpp" % [mc_n, mc_tol * 100.0], ", ".join(dist_msgs))
