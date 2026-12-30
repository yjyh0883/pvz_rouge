extends RefCounted
class_name MetaProgressionService

## P3 零数值肝度局外进度服务：大脑便利贴印章、成就解锁纸条、5 级进阶与每日/挑战记录
## 严禁在此类中添加 static 缓存，以确保存档文件替换后立即生效（零 Autoload 静态引用）

const SAVE_PATH := "user://pvz_brotato_save.cfg"

const STAMP_SLOTS := [
	{"key": "normal", "label": "标", "title": "标准难度通关", "color": Color(0.20, 0.50, 0.18)},
	{"key": "hard", "label": "难", "title": "困难难度通关", "color": Color(0.84, 0.42, 0.08)},
	{"key": "nightmare", "label": "噩", "title": "噩梦难度通关", "color": Color(0.80, 0.14, 0.16)},
	{"key": "asc1", "label": "A1", "title": "进阶 A1+ 通关", "color": Color(0.20, 0.46, 0.80)},
	{"key": "asc5", "label": "A5", "title": "进阶 A5 通关", "color": Color(0.74, 0.16, 0.56)},
	{"key": "special", "label": "特", "title": "每日或挑战通关", "color": Color(0.72, 0.54, 0.06)},
]

const FRAME_STYLES := {
	"frame_default": {"name": "牛皮便利贴", "bg": Color(0.95, 0.90, 0.72), "border": Color(0.56, 0.42, 0.22)},
	"frame_gold": {"name": "金边古纸", "bg": Color(0.97, 0.92, 0.72), "border": Color(0.88, 0.68, 0.16)},
	"frame_crimson": {"name": "赤漆印笺", "bg": Color(0.96, 0.88, 0.78), "border": Color(0.78, 0.18, 0.16)},
	"frame_night": {"name": "暗夜星笺", "bg": Color(0.86, 0.88, 0.96), "border": Color(0.32, 0.42, 0.82)},
	"frame_crown": {"name": "王冠金箔", "bg": Color(0.99, 0.95, 0.76), "border": Color(0.96, 0.76, 0.12)},
}


static func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	return cfg


static func _read_str_arr(val: Variant) -> Array[String]:
	var out: Array[String] = []
	if val is Array:
		for v in (val as Array):
			var s := str(v)
			if s != "" and not (s in out):
				out.append(s)
	return out


static func get_brain_stamps(brain_id: String) -> Array[String]:
	if brain_id == "":
		return []
	return _read_str_arr(_load_cfg().get_value("stamps", "brain_" + brain_id, []))


static func get_brain_stamp_count(brain_id: String) -> int:
	return get_brain_stamps(brain_id).size()


static func get_total_stamp_count() -> int:
	var cfg := _load_cfg()
	var total := 0
	for tr in BrainTraitCatalog.get_all_traits():
		var bid := str((tr as Dictionary).get("id", ""))
		total += _read_str_arr(cfg.get_value("stamps", "brain_" + bid, [])).size()
	return total


static func get_unlocked_ascension() -> int:
	return clampi(int(_load_cfg().get_value("ascension", "unlocked", 0)), 0, AscensionConfig.MAX_ASCENSION)


static func set_unlocked_ascension(lv: int) -> void:
	var cfg := _load_cfg()
	cfg.set_value("ascension", "unlocked", clampi(lv, 0, AscensionConfig.MAX_ASCENSION))
	cfg.save(SAVE_PATH)


static func get_brain_max_ascension(brain_id: String) -> int:
	return int(_load_cfg().get_value("ascension", "brain_" + brain_id, -1))


static func get_unlocked_achievements() -> Array[String]:
	return _read_str_arr(_load_cfg().get_value("achievements", "unlocked", []))


static func is_achievement_unlocked(ach_id: String) -> bool:
	return ach_id in get_unlocked_achievements()


static func is_challenge_unlocked(ch_id: String) -> bool:
	var req := AchievementCatalog.get_required_achievement_for_challenge(ch_id)
	return req == "" or is_achievement_unlocked(req)


static func is_challenge_cleared(ch_id: String) -> bool:
	return ch_id in _read_str_arr(_load_cfg().get_value("challenges", "cleared", []))


static func get_challenge_best_floor(ch_id: String) -> int:
	return int(_load_cfg().get_value("challenges", "best_" + ch_id, 0))


static func get_daily_record(date_str: String) -> Dictionary:
	var raw: Variant = _load_cfg().get_value("daily", "rec_" + date_str, {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func get_daily_total_clears() -> int:
	return int(_load_cfg().get_value("daily", "total_clears", 0))


static func get_recent_daily_records(limit: int = 8) -> Array[Dictionary]:
	var cfg := _load_cfg()
	var out: Array[Dictionary] = []
	if cfg.has_section("daily"):
		var keys: PackedStringArray = cfg.get_section_keys("daily")
		for k in keys:
			if k.begins_with("rec_"):
				var v: Variant = cfg.get_value("daily", k, {})
				if v is Dictionary:
					var d := (v as Dictionary).duplicate(true)
					d["date"] = k.substr(4)
					out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("date", "")) > str(b.get("date", "")))
	return out.slice(0, mini(limit, out.size()))


static func get_active_note_frame() -> String:
	var unl := get_unlocked_achievements()
	if "clear_asc5" in unl: return "frame_crown"
	if "clear_nightmare" in unl: return "frame_night"
	if "clear_6_brains" in unl: return "frame_crimson"
	if "clear_3_brains" in unl: return "frame_gold"
	return "frame_default"


static func get_note_frame_style() -> Dictionary:
	var fid := get_active_note_frame()
	return (FRAME_STYLES.get(fid, FRAME_STYLES["frame_default"]) as Dictionary).duplicate(true)


static func record_run_end(victory: bool, rd: Node) -> Array[String]:
	if rd == null:
		return []
	var cfg := _load_cfg()
	var brain_id := str(rd.get("selected_brain_id"))
	if brain_id == "":
		brain_id = str(rd.get("selected_hero_id"))
	var diff_id := str(rd.get("difficulty_id")) if str(rd.get("difficulty_id")) != "" else "normal"
	var asc := RunMetaHelper.get_ascension(rd)
	var mode_id := RunMetaHelper.get_mode_id(rd)
	if LegacyRunCompatService.is_legacy_data({"run_modifiers": RunModifierHelper.get_mods(rd)}):
		return []
	var challenge_id := RunMetaHelper.get_challenge_id(rd)
	var in_map := not (rd.get("current_map") as Dictionary).is_empty()
	var g_floor := int(rd.call("get_global_floor")) if (in_map and rd.has_method("get_global_floor")) else int(rd.get("current_wave"))
	var kills := int(rd.get("total_zombies_killed"))
	var score := maxi(0, g_floor) * 100 + kills + (2000 if victory else 0) + asc * 300

	var new_items: Array[String] = []
	if victory and brain_id != "":
		var st_key := "brain_" + brain_id
		var cur_stamps := _read_str_arr(cfg.get_value("stamps", st_key, []))
		var add_keys: Array[String] = []
		if diff_id in ["normal", "hard", "nightmare"]:
			add_keys.append(diff_id)
		if DifficultyConfig.is_ranked_for_ascension(diff_id):
			if asc >= 1: add_keys.append("asc1")
			if asc >= 5: add_keys.append("asc5")
			if asc >= 15: add_keys.append("asc15")
		if mode_id in ["daily", "challenge"]: add_keys.append("special")
		const SK_LBL := {"normal": "首通标准难度", "hard": "首通困难难度", "nightmare": "首次完成噩梦难度", "asc1": "首通进阶 A1+", "asc5": "首通进阶 A5+", "asc15": "突破进阶 A15", "special": "首通每日/挑战"}
		for sk in add_keys:
			if not (sk in cur_stamps):
				cur_stamps.append(sk); new_items.append(str(SK_LBL.get(sk, sk)))
		cfg.set_value("stamps", st_key, cur_stamps)

		if DifficultyConfig.is_ranked_for_ascension(diff_id):
			var prev_max := int(cfg.get_value("ascension", "max_cleared", -1))
			if asc > prev_max: cfg.set_value("ascension", "max_cleared", asc)
			var prev_unl := int(cfg.get_value("ascension", "unlocked", 0))
			var new_unl := clampi(maxi(prev_unl, asc + 1), 1, AscensionConfig.MAX_ASCENSION)
			cfg.set_value("ascension", "unlocked", new_unl)
			if new_unl > prev_unl: new_items.append("已解锁进阶 A%d" % new_unl)
			var b_asc := int(cfg.get_value("ascension", st_key, -1))
			if asc > b_asc: cfg.set_value("ascension", st_key, asc)

	if mode_id == "daily" and challenge_id != "":
		var dk := "rec_" + challenge_id
		var prev_v: Variant = cfg.get_value("daily", dk, {})
		var prev_d: Dictionary = (prev_v as Dictionary).duplicate(true) if prev_v is Dictionary else {}
		var was_cleared := bool(prev_d.get("cleared", false))
		var now_cleared := was_cleared or victory
		if not was_cleared and victory:
			cfg.set_value("daily", "total_clears", int(cfg.get_value("daily", "total_clears", 0)) + 1)
		cfg.set_value("daily", dk, {
			"cleared": now_cleared,
			"best_floor": maxi(int(prev_d.get("best_floor", 0)), g_floor),
			"best_score": maxi(int(prev_d.get("best_score", 0)), score),
			"brain_id": brain_id,
		})

	if mode_id == "challenge" and challenge_id != "":
		var prev_bf := int(cfg.get_value("challenges", "best_" + challenge_id, 0))
		if g_floor > prev_bf:
			cfg.set_value("challenges", "best_" + challenge_id, g_floor)
		if victory:
			var ch_arr := _read_str_arr(cfg.get_value("challenges", "cleared", []))
			if not (challenge_id in ch_arr):
				ch_arr.append(challenge_id)
				cfg.set_value("challenges", "cleared", ch_arr)

	var newly := _evaluate_achievements(cfg, victory, rd, brain_id, diff_id, asc)
	for aid_new in newly:
		new_items.append("达成「%s」" % str(AchievementCatalog.get_by_id(aid_new).get("name", aid_new)))
	RunMetaHelper.set_settlement_unlocks(rd, new_items)
	cfg.save(SAVE_PATH)
	if not newly.is_empty():
		var pending := RunMetaHelper.get_newly_unlocked(rd)
		for aid in newly:
			if not (aid in pending):
				pending.append(aid)
		RunMetaHelper.set_newly_unlocked(rd, pending)
	return newly


static func _evaluate_achievements(cfg: ConfigFile, victory: bool, rd: Node, _brain_id: String, diff_id: String, asc: int) -> Array[String]:
	var unlocked := _read_str_arr(cfg.get_value("achievements", "unlocked", []))
	var newly: Array[String] = []
	var brains := _read_str_arr(cfg.get_value("brain_progress", "cleared_brains", []))
	var bdiffs := _read_str_arr(cfg.get_value("brain_progress", "cleared_brain_diffs", []))
	var clears := int(cfg.get_value("progress", "total_clears", 0))
	var max_asc := int(cfg.get_value("ascension", "max_cleared", -1))

	var has_hard := victory and (diff_id in ["hard", "nightmare"])
	var has_night := victory and (diff_id == "nightmare")
	for bd in bdiffs:
		if bd.ends_with(":hard") or bd.ends_with(":nightmare"):
			has_hard = true
		if bd.ends_with(":nightmare"):
			has_night = true

	var has_ins := false
	for sv in (rd.get("deck") as Array):
		if sv is Dictionary and str((sv as Dictionary).get("inscription", "")) != "":
			has_ins = true
			break

	var has_drawback := false
	if victory:
		for bv in (rd.get("boss_relics") as Array):
			if str(TowerActConfig.get_boss_relic(str(bv)).get("category", "")) == "drawback":
				has_drawback = true
				break

	var end_routes := EndingRouteService.get_owned_routes(rd) if victory else ([] as Array[String])
	var checks := {
		"first_clear": victory or clears >= 1,
		"clear_3_brains": brains.size() >= 3,
		"clear_6_brains": brains.size() >= 6,
		"clear_hard": has_hard,
		"clear_nightmare": has_night,
		"clear_asc1": max_asc >= 1 or (victory and asc >= 1),
		"clear_asc5": max_asc >= 5 or (victory and asc >= 5),
		"first_duo": not RunModifierHelper.get_duos(rd).is_empty(),
		"first_inscription": has_ins,
		"drawback_victor": has_drawback,
		"event_chain_done": "mystery_seed" in RunMetaHelper.get_completed_chains(rd),
		"daily_clear": int(cfg.get_value("daily", "total_clears", 0)) >= 1,
		"challenge_clear": not _read_str_arr(cfg.get_value("challenges", "cleared", [])).is_empty(),
		"ending_spider_egg": "spider_egg" in end_routes,
		"ending_bone_banner": "bone_banner" in end_routes,
		"ending_scorch_tile": "scorch_tile" in end_routes,
		"ending_rift_conqueror": end_routes.size() >= 2,
	}

	for a in AchievementCatalog.ACHIEVEMENTS:
		var aid := str((a as Dictionary).get("id", ""))
		if aid != "" and not (aid in unlocked) and bool(checks.get(aid, false)):
			unlocked.append(aid)
			newly.append(aid)
	cfg.set_value("achievements", "unlocked", unlocked)
	return newly


static func consume_pending_unlocks(rd: Node) -> Array[String]:
	if rd == null:
		return []
	var out := RunMetaHelper.get_newly_unlocked(rd)
	RunMetaHelper.set_newly_unlocked(rd, [])
	return out
