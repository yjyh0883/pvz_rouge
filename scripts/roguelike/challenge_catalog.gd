extends RefCounted
class_name ChallengeCatalog

## P3 预设挑战种子与确定性每日挑战服务（零永久数值肝度，零 Autoload 静态引用）

const CHALLENGES := [
	{
		"id": "ch_night_watch", "name": "永夜守望", "seed_text": "NIGHTWATCH",
		"brain_id": "ocd", "difficulty_id": "normal",
		"starters": ["sun_shroom", "puff_shroom", "snow_pea", "wallnut"],
		"desc": "全程黑夜无天阳，初阳 +80，禁用向日葵；菌菇与夜战构筑的试金石。",
		"rules_tag": "强制黑夜 · +80初阳 · 禁向日葵",
	},
	{
		"id": "ch_minimal_deck", "name": "精兵简政", "seed_text": "MINIMAL5",
		"brain_id": "tactician", "difficulty_id": "normal",
		"starters": ["sunflower", "repeater", "wallnut"],
		"desc": "出战卡槽上限锁定为 5 格，作为补偿全队植物伤害 +15%。",
		"rules_tag": "卡槽封顶 5 格 · 局内伤 +15%",
	},
	{
		"id": "ch_iron_road", "name": "无车铁道", "seed_text": "NOMOWER",
		"brain_id": "ocd", "difficulty_id": "normal",
		"starters": ["sunflower", "peashooter", "wallnut", "potato_mine"],
		"desc": "永久拆除全部 5 行小推车（没有任何防线兜底），开局最大生命 +1。",
		"rules_tag": "0 辆推车 · 生命上限 +1",
	},
	{
		"id": "ch_elite_hunt", "name": "猎魔远征", "seed_text": "ELITEHUNT",
		"brain_id": "masochist", "difficulty_id": "hard",
		"starters": ["sun_shroom", "wallnut", "snow_pea"],
		"desc": "困难难度下每幕额外 +2 座精英节点且商店取消免费刷新，以战养战狂澜。",
		"rules_tag": "困难 · 每幕 +2 精英 · 无免刷",
	},
	{
		"id": "ch_chaos_draft", "name": "盲盒狂潮", "seed_text": "CHAOS2026",
		"brain_id": "gambler", "difficulty_id": "normal",
		"starters": [],
		"desc": "赌徒大脑随机草案起手，并直接携带代价圣物【过度施肥】（休整禁回血）。",
		"rules_tag": "随机草案 · 开局过度施肥",
	},
]

const DAILY_MODIFIERS := [
	{"id": "daily_bounty", "name": "黑市重赏", "desc": "开局 +40G，商店物价 +15%"},
	{"id": "daily_night", "name": "月下急行", "desc": "全程黑夜无天阳，初阳 +60"},
	{"id": "daily_elite", "name": "精锐试炼", "desc": "每幕额外 +1 精英节点，局内伤害 +15%"},
	{"id": "daily_iron", "name": "边路撤车", "desc": "永久拆除第 1/5 行推车，局内攻速 +15%"},
	{"id": "daily_asc1", "name": "进阶巡礼", "desc": "启用进阶 A1 规则（每幕 +1 保底精英）"},
]


static func _dr() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func get_all_challenges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in CHALLENGES:
		out.append((c as Dictionary).duplicate(true))
	return out


static func get_challenge(ch_id: String) -> Dictionary:
	for c in CHALLENGES:
		if str((c as Dictionary).get("id", "")) == ch_id:
			return (c as Dictionary).duplicate(true)
	return {}


static func get_daily_date_str(date_dict: Dictionary = {}) -> String:
	var d := date_dict if not date_dict.is_empty() else Time.get_date_dict_from_system(false)
	return "%04d-%02d-%02d" % [int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1))]


static func get_daily_spec(date_dict: Dictionary = {}, dr: Node = null) -> Dictionary:
	var date_str := get_daily_date_str(date_dict)
	var seed_str := "DAILY_" + date_str
	var seed_val := RunRngService.parse_seed(seed_str)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var traits := BrainTraitCatalog.get_all_traits()
	var tr := traits[rng.randi() % traits.size()] as Dictionary
	var bid := str(tr["id"])
	var diff := "normal" if (rng.randf() < 0.65) else "hard"
	var d_mod := (DAILY_MODIFIERS[rng.randi() % DAILY_MODIFIERS.size()] as Dictionary).duplicate(true)
	var reg := dr if dr != null else _dr()
	var starters: Array[String] = []
	if reg != null:
		var pool := StarterDraftService.build_draft_pool(bid, diff, reg, RunRngService.derive_rng(seed_val, "daily_draft", 0))
		starters = StarterDraftService.pick_valid_from_pool(bid, diff, pool, reg)
	if starters.is_empty():
		for pv in (tr.get("recommended", ["peashooter", "wallnut"]) as Array):
			starters.append(str(pv))
	return {
		"date": date_str, "seed_str": seed_str, "seed": seed_val,
		"brain_id": bid, "brain_name": str(tr["name"]),
		"difficulty_id": diff, "modifier": d_mod, "starters": starters,
	}


static func start_challenge_run(rd: Node, ch_id: String, dr: Node = null) -> bool:
	var ch := get_challenge(ch_id)
	if rd == null or ch.is_empty():
		return false
	var seed_val := RunRngService.parse_seed(str(ch["seed_text"]))
	var bid := str(ch["brain_id"])
	var diff := str(ch["difficulty_id"])
	var starters: Array = (ch.get("starters", []) as Array).duplicate()
	var reg := dr if dr != null else _dr()
	if starters.is_empty() and reg != null:
		var pool := StarterDraftService.build_draft_pool(bid, diff, reg, RunRngService.derive_rng(seed_val, "ch_draft", 0))
		starters = StarterDraftService.pick_valid_from_pool(bid, diff, pool, reg)

	rd.call("start_brain_run", bid, starters, "day_frontyard", diff, seed_val)
	RunModifierHelper.set_mod(rd, "mode_id", "challenge")
	RunModifierHelper.set_mod(rd, "challenge_id", ch_id)
	match ch_id:
		"ch_night_watch":
			RunModifierHelper.set_mod(rd, "forced_night", true)
			rd.set("starting_sun_bonus", int(rd.get("starting_sun_bonus")) + 80)
			RunMetaHelper.add_banned_plants(rd, ["sunflower"])
		"ch_minimal_deck":
			RunMetaHelper.set_card_slot_cap(rd, 5)
			rd.set("card_slots", 5)
			rd.set("battle_loadout", LoadoutService.sanitize_loadout(rd.get("deck") as Array, rd.get("battle_loadout") as Array, 5))
			rd.call("apply_stat_deltas", {"damage_pct": 0.15})
		"ch_iron_road":
			RunModifierHelper.add_removed_mower_rows(rd, [0, 1, 2, 3, 4])
			RunModifierHelper.add_max_lives_bonus(rd, 1, true)
		"ch_elite_hunt":
			RunModifierHelper.set_mod(rd, "extra_elites", 2)
			RunModifierHelper.set_mod(rd, "no_free_reroll", true)
		"ch_chaos_draft":
			rd.call("apply_boss_relic", "relic_overfertilize")
	rd.call("record_buff_acquired", "挑战·" + str(ch["name"]), str(ch["rules_tag"]), "challenge")
	rd.call("ensure_map_initialized")
	return true


static func start_daily_run(rd: Node, date_dict: Dictionary = {}, dr: Node = null) -> Dictionary:
	var spec := get_daily_spec(date_dict, dr)
	if rd == null:
		return spec
	rd.call("start_brain_run", str(spec["brain_id"]), spec["starters"] as Array, "day_frontyard", str(spec["difficulty_id"]), int(spec["seed"]))
	RunModifierHelper.set_mod(rd, "mode_id", "daily")
	RunModifierHelper.set_mod(rd, "challenge_id", str(spec["date"]))
	var d_mod := spec["modifier"] as Dictionary
	match str(d_mod.get("id", "")):
		"daily_bounty":
			rd.call("add_gold", 40)
			RunModifierHelper.set_mod(rd, "shop_price_mult", RunModifierHelper.get_shop_price_mult(rd) * 1.15)
		"daily_night":
			RunModifierHelper.set_mod(rd, "forced_night", true)
			rd.set("starting_sun_bonus", int(rd.get("starting_sun_bonus")) + 60)
		"daily_elite":
			RunModifierHelper.set_mod(rd, "extra_elites", 1)
			rd.call("apply_stat_deltas", {"damage_pct": 0.15})
		"daily_iron":
			RunModifierHelper.add_removed_mower_rows(rd, [0, 4])
			rd.call("apply_stat_deltas", {"attack_speed_pct": 0.15})
		"daily_asc1":
			AscensionConfig.apply_run_start(rd, 1)
	rd.call("record_buff_acquired", "每日挑战 " + str(spec["date"]), "%s：%s" % [str(d_mod.get("name", "")), str(d_mod.get("desc", ""))], "daily")
	rd.call("ensure_map_initialized")
	return spec
