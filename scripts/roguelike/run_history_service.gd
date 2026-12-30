extends RefCounted
class_name RunHistoryService

## 局内对局记录持久化与生涯统计服务（零 Autoload 静态引用）

const DEFAULT_PATH: String = "user://pvz_run_history.json"
const SCHEMA_VERSION: int = 1
const MAX_RECORDS: int = 80
const MAX_BATTLE_LOG: int = 48

static var history_path: String = DEFAULT_PATH
static var enabled: bool = true
static var _serial: int = 0
static var _pending_replay: Dictionary = {}


static func queue_replay(seed_str: String, brain_id: String, difficulty_id: String) -> void:
	_pending_replay = {"seed_str": seed_str.strip_edges(), "brain_id": brain_id, "difficulty_id": difficulty_id}


static func consume_pending_replay() -> Dictionary:
	var out: Dictionary = _pending_replay.duplicate(true)
	_pending_replay.clear()
	return out


static func load_records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(history_path):
		return out
	var f: FileAccess = FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return out
	var raw_list: Variant = (parsed as Dictionary).get("records", [])
	if raw_list is Array:
		for item_v: Variant in (raw_list as Array):
			if item_v is Dictionary:
				out.append((item_v as Dictionary).duplicate(true))
	return out


static func save_records(records: Array[Dictionary]) -> bool:
	var trimmed: Array[Dictionary] = []
	for i: int in range(mini(MAX_RECORDS, records.size())):
		trimmed.append(records[i])
	var f: FileAccess = FileAccess.open(history_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": SCHEMA_VERSION, "records": trimmed}))
	f.close()
	return true


static func delete_record(record_id: String) -> bool:
	var records: Array[Dictionary] = load_records()
	for i: int in range(records.size()):
		if str(records[i].get("id", "")) == record_id:
			records.remove_at(i)
			return save_records(records)
	return false


static func clear_records() -> void:
	if FileAccess.file_exists(history_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(history_path))


static func filter_records(records: Array[Dictionary], mode_filter: String = "all", outcome_filter: String = "all", query: String = "") -> Array[Dictionary]:
	var q: String = query.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for rec: Dictionary in records:
		var m: String = str(rec.get("mode", "main"))
		if mode_filter == "challenge":
			if m != "challenge" and m != "daily": continue
		elif mode_filter != "all" and m != mode_filter:
			continue
		var won: bool = bool(rec.get("victory", false))
		if (outcome_filter == "victory" and not won) or (outcome_filter == "defeat" and won):
			continue
		if q != "":
			var hay: String = (str(rec.get("brain_name", "")) + " " + str(rec.get("archetype_name", "")) + " " + LegacyRunCompatService.history_label(rec) + " " + str(rec.get("ending_title", "")) + " " + str(rec.get("seed_str", "")) + " " + str(rec.get("date_str", ""))).to_lower()
			if not (q in hay): continue
		out.append(rec)
	return out


static func compute_career_stats(records: Array[Dictionary]) -> Dictionary:
	var total: int = records.size()
	var victories: int = 0; var defeats: int = 0
	var best_floor: int = 0; var best_travel_round: int = 0
	var total_kills: int = 0; var total_dur: float = 0.0
	var brain_counts: Dictionary = {}
	for rec: Dictionary in records:
		if bool(rec.get("victory", false)): victories += 1
		else: defeats += 1
		var mode: String = str(rec.get("mode", "main"))
		if mode == "travel": best_travel_round = maxi(best_travel_round, int(rec.get("travel_cleared_round", 0)))
		elif mode != "izombie": best_floor = maxi(best_floor, int(rec.get("global_floor", 0)))
		total_kills += int(rec.get("total_zombies_killed", 0))
		total_dur += float(rec.get("total_duration_sec", 0.0))
		var bname: String = str(rec.get("brain_name", ""))
		if str(rec.get("brain_id", "")) != "izombie" and bname != "":
			brain_counts[bname] = int(brain_counts.get(bname, 0)) + 1
	var fav_name: String = ""; var fav_cnt: int = 0
	for k_v: Variant in brain_counts:
		var k: String = str(k_v); var c: int = int(brain_counts[k])
		if c > fav_cnt: fav_cnt = c; fav_name = k
	return {
		"total": total, "victories": victories, "defeats": defeats,
		"win_rate": (float(victories) / float(total)) if total > 0 else 0.0,
		"best_floor": best_floor, "best_travel_round": best_travel_round,
		"total_kills": total_kills, "total_duration_sec": total_dur,
		"favorite_brain_name": fav_name, "favorite_brain_count": fav_cnt,
	}


static func format_duration(sec: float) -> String:
	var ts: int = maxi(0, int(round(sec)))
	var h: int = int(ts / 3600); var m: int = int((ts % 3600) / 60); var s: int = ts % 60
	return ("%d:%02d:%02d" % [h, m, s]) if h > 0 else ("%02d:%02d" % [m, s])


static func _make_id(ts_unix: float) -> String:
	_serial += 1
	return "rh_%d_%d_%d" % [int(ts_unix), Time.get_ticks_usec(), _serial]


static func _format_now(ts_unix: float) -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(ts_unix))
	return "%04d-%02d-%02d %02d:%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)), int(dt.get("hour", 0)), int(dt.get("minute", 0))]


static func _append_and_save(rec: Dictionary) -> Dictionary:
	var records: Array[Dictionary] = load_records()
	records.insert(0, rec)
	save_records(records)
	return rec


static func _extract_battle_log(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_v: Variant = RunModifierHelper.get_mods(rd).get("battle_log", [])
	if raw_v is Array and not (raw_v as Array).is_empty():
		for item_v: Variant in (raw_v as Array):
			if item_v is Dictionary: out.append((item_v as Dictionary).duplicate(true))
		return out
	for h: Dictionary in BattleMetricsService.get_run_history():
		out.append({
			"act": int(h.get("act", 1)), "floor": int(h.get("global_floor", 1)), "node_type": str(h.get("node_type", "")),
			"victory": bool(h.get("victory", false)), "dur_sec": float(h.get("duration_game_sec", 0.0)), "dps": float(h.get("avg_dps", 0.0)),
			"dmg": float(h.get("total_damage", 0.0)), "kills": int(h.get("zombies_killed", 0)), "boss_id": str(h.get("boss_id", "")),
			"lives": int(h.get("lives_left", 0)), "mowers": int(h.get("mowers_used", 0)), "wave_mod": str(h.get("wave_mod_id", "calm")),
		})
	return out


static func _str_arr(raw_v: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw_v is Array:
		for v: Variant in (raw_v as Array): out.append(str(v))
	return out


static func record_from_run_data(rd: Node, victory: bool) -> Dictionary:
	if not enabled or rd == null: return {}
	var is_travel: bool = TravelRunService.is_active(rd)
	var raw_mode: String = RunMetaHelper.get_mode_id(rd)
	if LegacyRunCompatService.is_legacy_data({"run_modifiers": RunModifierHelper.get_mods(rd)}): return {}
	var mode: String = "travel" if is_travel else (raw_mode if raw_mode in ["daily", "challenge"] else "main")
	if str(RunModifierHelper.get_mods(rd).get("_run_history_recorded", "")) == mode: return {}
	RunModifierHelper.set_mod(rd, "_run_history_recorded", mode)

	var snap: Dictionary = RunSettlementSnapshot.build_from_run_data(rd, victory)
	var ts_now: float = float(snap.get("timestamp", Time.get_unix_time_from_system()))
	snap["id"] = _make_id(ts_now)
	rd.set_meta("_last_settlement_snapshot", snap)
	return _append_and_save(snap)


static func record_izombie_run(victory: bool, stage_idx: int, rem_sun: int, hand_ids: Array, seed_val: int, brains_total: int, coins: int, deployed: int) -> Dictionary:
	if not enabled: return {}
	var deck_snap: Array[Dictionary] = []
	for hv: Variant in hand_ids: deck_snap.append({"zombie_id": str(hv)})
	var ts_now: float = Time.get_unix_time_from_system()
	var is_endless: bool = stage_idx > 10
	var grade_lbl: String = "十关全破" if (victory and not is_endless) else (("无尽第 %d 关" % stage_idx) if is_endless else ("止步第 %d 关" % stage_idx))
	var end_title: String = "我是僵尸 · 僵王凯旋" if (victory and not is_endless) else (("我是僵尸 · 无尽止步第 %d 关" % stage_idx) if is_endless else ("我是僵尸 · 止步第 %d 关" % stage_idx))
	return _append_and_save({
		"id": _make_id(ts_now), "timestamp": int(ts_now), "date_str": _format_now(ts_now),
		"mode": "izombie", "mode_label": "我是僵尸", "challenge_id": "", "outcome": "victory" if victory else "defeat", "victory": victory,
		"grade": "胜" if victory else "败", "grade_label": grade_lbl,
		"ending_title": end_title, "ending_route": "", "is_true_ending": false, "defeat_node": "",
		"brain_id": "izombie", "hero_id": "izombie", "brain_name": "我是僵尸", "difficulty_id": "izombie", "difficulty_name": "攻防战", "ascension": 0,
		"theme_id": "izombie", "run_seed": seed_val, "seed_str": str(seed_val) if seed_val > 0 else "",
		"archetype_id": "izombie", "archetype_name": "僵尸军团", "archetype_short": "尸潮",
		"act": 1, "global_floor": stage_idx, "total_floors": 10, "cleared_acts": [], "travel_round": 0, "travel_cleared_round": 0, "travel_scene_id": "",
		"izombie_stage": stage_idx, "izombie_endless": is_endless, "izombie_brains": brains_total, "izombie_coins": coins, "izombie_deployed": deployed,
		"player_level": stage_idx, "lives_left": 0, "gold": coins, "total_gold_earned": coins,
		"total_zombies_killed": 0, "total_plants_placed": 0, "total_sun_collected": rem_sun, "total_brain_cells": brains_total,
		"battles_fought": stage_idx, "total_duration_sec": 0.0, "total_damage": 0.0, "avg_dps": 0.0,
		"deck": deck_snap, "owned_items": [], "boss_relics": [], "brain_traits": [], "buff_log": [], "battle_log": [], "telemetry_run_id": "",
	})
