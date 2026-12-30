extends RefCounted
class_name BattleMetricsService

## 基础战斗统计与时长/DPS 追踪服务（纯值类型存储，不持有 Node 引用，无 Autoload 静态引用）

const MAX_HISTORY := 30

static var _active: Dictionary = {}
static var _history: Array[Dictionary] = []


static func reset_run_history() -> void:
	_active.clear()
	_history.clear()


static func begin_battle(run_data: Node, active_node: Resource, wave_mod: Dictionary, sub_waves: int) -> void:
	var act_i := int(active_node.get("act_index")) if (active_node != null and int(active_node.get("act_index")) > 0) else (int(run_data.get("current_act")) if run_data != null else 1)
	var g_floor := int(active_node.get("wave_num")) if (active_node != null and int(active_node.get("wave_num")) > 0) else (int(run_data.get("current_wave")) if run_data != null else 1)
	var diff_id := str(run_data.get("difficulty_id")) if run_data != null else "normal"
	var brain_id := str(run_data.get("selected_brain_id")) if run_data != null else ""
	if brain_id == "" and run_data != null:
		brain_id = str(run_data.get("selected_hero_id"))
	var run_seed := int(run_data.get("run_seed")) if run_data != null else 0
	var ntype := str(active_node.call("get_type_name")) if (active_node != null and active_node.has_method("get_type_name")) else "无地图波次"
	var rd: Node = run_data
	RunTelemetryService.record(rd, "battle_start", {"wave_mod": wave_mod.get("id", "calm"), "sub_waves": sub_waves})
	_active = {
		"act": act_i,
		"global_floor": g_floor,
		"node_type": ntype,
		"wave_mod_id": str(wave_mod.get("id", "calm")),
		"difficulty_id": diff_id,
		"brain_id": brain_id,
		"run_seed": run_seed,
		"sub_waves": maxi(1, sub_waves),
		"duration_game_sec": 0.0,
		"duration_real_sec": 0.0,
		"start_msec": Time.get_ticks_msec(),
		"total_damage": 0.0,
		"armor_damage": 0.0,
		"hp_damage": 0.0,
		"damage_by_type": {},
		"zombies_spawned": 0,
		"zombies_killed": 0,
		"boss_spawned_sec": -1.0,
		"boss_armor_break_sec": -1.0,
		"boss_killed_sec": -1.0,
		"boss_initial_ehp": 0.0,
		"boss_id": "",
		"sun_collected": 0,
		"sun_spent": 0,
		"plants_placed": 0,
		"plants_shoveled": 0,
		"mowers_used": 0,
		"lives_lost": 0,
		"waits_skipped": 0,
		"wait_saved_sec": 0.0,
		"finished": false,
	}


static func tick(delta: float) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["duration_game_sec"] = float(_active.get("duration_game_sec", 0.0)) + maxf(0.0, delta)


static func record_zombie_spawn(zb: Node) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["zombies_spawned"] = int(_active.get("zombies_spawned", 0)) + 1
	if zb != null and bool(zb.get("is_boss")) and float(_active.get("boss_spawned_sec", -1.0)) < 0.0:
		_active["boss_spawned_sec"] = float(_active.get("duration_game_sec", 0.0))
		var zd: Resource = zb.get("zombie_data") as Resource
		_active["boss_id"] = str(zd.get("zombie_id")) if zd != null else "boss"
		_active["boss_initial_ehp"] = float(zb.get("current_health")) + float(zb.get("current_armor_health"))


static func record_damage(zb: Node, armor_dealt: float, hp_dealt: float, damage_type: String, armor_just_broken: bool) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	var a_d := maxf(0.0, armor_dealt)
	var h_d := maxf(0.0, hp_dealt)
	var tot := a_d + h_d
	if tot > 0.0:
		_active["armor_damage"] = float(_active.get("armor_damage", 0.0)) + a_d
		_active["hp_damage"] = float(_active.get("hp_damage", 0.0)) + h_d
		_active["total_damage"] = float(_active.get("total_damage", 0.0)) + tot
		var by_t: Dictionary = _active.get("damage_by_type", {}) as Dictionary
		by_t[damage_type] = float(by_t.get(damage_type, 0.0)) + tot
		_active["damage_by_type"] = by_t
	if zb != null and bool(zb.get("is_boss")) and armor_just_broken and float(_active.get("boss_armor_break_sec", -1.0)) < 0.0:
		_active["boss_armor_break_sec"] = float(_active.get("duration_game_sec", 0.0))


static func record_zombie_died(zb: Node) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["zombies_killed"] = int(_active.get("zombies_killed", 0)) + 1
	if zb != null and bool(zb.get("is_boss")) and float(_active.get("boss_killed_sec", -1.0)) < 0.0:
		_active["boss_killed_sec"] = float(_active.get("duration_game_sec", 0.0))


static func record_sun(delta: int) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	if delta > 0:
		_active["sun_collected"] = int(_active.get("sun_collected", 0)) + delta
	elif delta < 0:
		_active["sun_spent"] = int(_active.get("sun_spent", 0)) + (-delta)


static func record_plant_placed() -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["plants_placed"] = int(_active.get("plants_placed", 0)) + 1


static func record_plant_shoveled() -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["plants_shoveled"] = int(_active.get("plants_shoveled", 0)) + 1


static func record_mower() -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["mowers_used"] = int(_active.get("mowers_used", 0)) + 1


static func record_life_lost(amount: int = 1) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["lives_lost"] = int(_active.get("lives_lost", 0)) + maxi(0, amount)


static func record_wait_skipped(saved_sec: float) -> void:
	if _active.is_empty() or bool(_active.get("finished", false)):
		return
	_active["waits_skipped"] = int(_active.get("waits_skipped", 0)) + 1
	_active["wait_saved_sec"] = float(_active.get("wait_saved_sec", 0.0)) + maxf(0.0, saved_sec)


static func finish_battle(victory: bool, lives_left: int, mowers_used: int) -> Dictionary:
	if _active.is_empty():
		return get_last_metrics()
	if bool(_active.get("finished", false)):
		return _active.duplicate(true)
	_active["finished"] = true
	var dur_g := float(_active.get("duration_game_sec", 0.0))
	var dur_r := maxf(0.0, float(Time.get_ticks_msec() - int(_active.get("start_msec", 0))) / 1000.0)
	_active["duration_real_sec"] = dur_r
	_active["victory"] = victory
	_active["lives_left"] = lives_left
	_active["mowers_used"] = maxi(int(_active.get("mowers_used", 0)), mowers_used)
	_active["avg_dps"] = float(_active.get("total_damage", 0.0)) / maxf(0.1, dur_g)

	var b_spawn := float(_active.get("boss_spawned_sec", -1.0))
	var b_brk := float(_active.get("boss_armor_break_sec", -1.0))
	var b_kill := float(_active.get("boss_killed_sec", -1.0))
	if victory and b_spawn >= 0.0 and b_kill < 0.0:
		b_kill = dur_g
		_active["boss_killed_sec"] = b_kill
	_active["boss_armor_break_duration"] = (b_brk - b_spawn) if (b_spawn >= 0.0 and b_brk >= b_spawn) else -1.0
	_active["boss_kill_duration"] = (b_kill - b_spawn) if (b_spawn >= 0.0 and b_kill >= b_spawn) else -1.0

	var snap := _active.duplicate(true)
	_history.append(snap)
	if _history.size() > MAX_HISTORY:
		_history.remove_at(0)
	print("[BattleMetrics] %s F%d Act%d (%s) | dur=%.1fs(real=%.1fs) | dmg=%.0f dps=%.1f | kills=%d/%d | boss_ehp=%.0f kill=%.1fs" % [
		"WIN" if victory else "LOSS", int(snap["global_floor"]), int(snap["act"]), str(snap["node_type"]),
		dur_g, dur_r, float(snap["total_damage"]), float(snap["avg_dps"]),
		int(snap["zombies_killed"]), int(snap["zombies_spawned"]),
		float(snap["boss_initial_ehp"]), float(snap["boss_kill_duration"]),
	])
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	if loop != null:
		var rd_node: Node = loop.root.get_node_or_null("RunData")
		RunTelemetryService.record(rd_node, "battle_end", snap)
		_append_persistent_battle_log(rd_node, snap)
	return snap


static func _append_persistent_battle_log(rd: Node, snap: Dictionary) -> void:
	if rd == null:
		return
	var mods_v: Variant = rd.get("run_modifiers")
	var mods: Dictionary = mods_v as Dictionary if mods_v is Dictionary else {}
	if not (mods_v is Dictionary):
		rd.set("run_modifiers", mods)
	var tot_v: Variant = mods.get("battle_totals", {})
	var tot: Dictionary = tot_v as Dictionary if tot_v is Dictionary else {}
	tot["battles"] = int(tot.get("battles", 0)) + 1
	tot["dur_sec"] = float(tot.get("dur_sec", 0.0)) + float(snap.get("duration_game_sec", 0.0))
	tot["dmg"] = float(tot.get("dmg", 0.0)) + float(snap.get("total_damage", 0.0))
	mods["battle_totals"] = tot
	var log_v: Variant = mods.get("battle_log", [])
	var b_log: Array = log_v as Array if log_v is Array else []
	b_log.append({
		"act": int(snap.get("act", 1)),
		"floor": int(snap.get("global_floor", 1)),
		"node_type": str(snap.get("node_type", "")),
		"victory": bool(snap.get("victory", false)),
		"dur_sec": float(snap.get("duration_game_sec", 0.0)),
		"dps": float(snap.get("avg_dps", 0.0)),
		"dmg": float(snap.get("total_damage", 0.0)),
		"kills": int(snap.get("zombies_killed", 0)),
		"boss_id": str(snap.get("boss_id", "")),
		"lives": int(snap.get("lives_left", 0)),
		"mowers": int(snap.get("mowers_used", 0)),
		"wave_mod": str(snap.get("wave_mod_id", "calm")),
	})
	while b_log.size() > 48:
		b_log.remove_at(0)
	mods["battle_log"] = b_log


static func get_persistent_totals(rd: Node) -> Dictionary:
	if rd != null:
		var mods_v: Variant = rd.get("run_modifiers")
		if mods_v is Dictionary:
			var tot_v: Variant = (mods_v as Dictionary).get("battle_totals", {})
			if tot_v is Dictionary and int((tot_v as Dictionary).get("battles", 0)) > 0:
				var b := int((tot_v as Dictionary).get("battles", 0))
				var d := float((tot_v as Dictionary).get("dur_sec", 0.0))
				var dmg := float((tot_v as Dictionary).get("dmg", 0.0))
				return {"battles": b, "dur_sec": d, "dmg": dmg, "avg_dps": dmg / maxf(0.1, d)}
			var log_v: Variant = (mods_v as Dictionary).get("battle_log", [])
			if log_v is Array and not (log_v as Array).is_empty():
				var b2 := 0; var d2 := 0.0; var dmg2 := 0.0
				for ev in (log_v as Array):
					if ev is Dictionary:
						b2 += 1; d2 += float((ev as Dictionary).get("dur_sec", 0.0)); dmg2 += float((ev as Dictionary).get("dmg", 0.0))
				return {"battles": b2, "dur_sec": d2, "dmg": dmg2, "avg_dps": dmg2 / maxf(0.1, d2)}
	var agg: Dictionary = get_run_aggregate()
	var ab := int(agg.get("battles", 0))
	var ad := float(agg.get("avg_duration_sec", 0.0)) * float(ab)
	var admg := float(agg.get("total_damage", 0.0))
	return {"battles": ab, "dur_sec": ad, "dmg": admg, "avg_dps": float(agg.get("avg_dps", 0.0))}


static func get_last_metrics() -> Dictionary:
	if not _active.is_empty() and bool(_active.get("finished", false)):
		return _active.duplicate(true)
	if not _history.is_empty():
		return (_history[_history.size() - 1] as Dictionary).duplicate(true)
	return {}


static func get_run_history() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in _history:
		out.append((item as Dictionary).duplicate(true))
	return out


static func get_run_aggregate() -> Dictionary:
	if _history.is_empty():
		return {"battles": 0, "avg_duration_sec": 0.0, "avg_dps": 0.0, "total_damage": 0.0, "total_wait_saved_sec": 0.0}
	var sum_dur := 0.0
	var sum_dmg := 0.0
	var sum_wait := 0.0
	for h in _history:
		sum_dur += float(h.get("duration_game_sec", 0.0))
		sum_dmg += float(h.get("total_damage", 0.0))
		sum_wait += float(h.get("wait_saved_sec", 0.0))
	var n := float(_history.size())
	return {
		"battles": _history.size(),
		"avg_duration_sec": sum_dur / n,
		"avg_dps": sum_dmg / maxf(0.1, sum_dur),
		"total_damage": sum_dmg,
		"total_wait_saved_sec": sum_wait,
	}
