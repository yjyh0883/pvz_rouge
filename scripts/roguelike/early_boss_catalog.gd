extends RefCounted
class_name EarlyBossCatalog

const MID_COL: int = 7
const IDS := ["frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard", "frost_ice_roller"]
const MAINLINE_SPEED_MULT := {"pansidong_queen": 0.85, "baiguling_banner": 0.64, "baiguling_lord": 0.75, "red_eye_tyrant": 0.75}
const CONFIG := {
	"frontyard_bucket_breaker": {"variant_id":"a1_l1_bucket_breaker","name":"铁桶破阵手","body":520.0,"armor":580.0,"speed":20.0,"hp":1.05,"spd":0.90,"affix":"armored_plus","guard":["cone"],"escorts":["basic","basic"],"art":"frontyard_bucket_breaker","curse":"","tip":"重击前有预警，冰控或拆甲可以打断。"},
	"frontyard_tackle_captain": {"variant_id":"a1_l2_tackle_captain","name":"橄榄球冲阵队长","body":650.0,"armor":750.0,"speed":28.0,"hp":1.15,"spd":0.80,"affix":"","guard":["cone"],"escorts":["polevault","basic","basic"],"art":"frontyard_tackle_captain","curse":"curse_tax_collector","tip":"冲锋预警时硬控可打断并制造易伤窗口。"},
	"frost_rime_guard": {"variant_id":"a2_l1_rime_guard","name":"冰甲守卫","body":800.0,"armor":950.0,"speed":20.0,"hp":1.05,"spd":0.85,"affix":"frost_immune","guard":["cone"],"escorts":["bucket","basic"],"art":"frost_rime_guard","curse":"","tip":"霜息覆盖前方三行；打破冰甲后霜息永久停止。"},
	"frost_ice_roller": {"variant_id":"a2_l2_ice_roller","name":"冰辙压路王","body":1100.0,"armor":850.0,"speed":21.0,"hp":1.10,"spd":0.75,"affix":"tenacious","guard":["bucket","cone"],"escorts":["basic","basic"],"art":"frost_ice_roller","curse":"curse_frost_shackle","tip":"地刺高效破轮，普通伤害也能破轮；临时冰辙会融化。"},
}
static func pool_for_act(act: int) -> Array[String]:
	if act == 1: return ["frontyard_bucket_breaker", "frontyard_tackle_captain"]
	if act == 2: return ["frost_rime_guard", "frost_ice_roller"]
	return []
static func phase_for(act: int, col: int) -> String:
	return "early_boss_mid" if (act in [1, 2] and col == MID_COL) else ""
static func is_early_phase(phase: String) -> bool: return phase in ["early_boss_mid", "early_boss_t1", "early_boss_t2"]
static func is_sample(id: String) -> bool: return id in IDS
static func sample_for(act: int, col: int, pick_idx: int = -1) -> String:
	if phase_for(act, col) == "": return ""
	var pool: Array[String] = pool_for_act(act)
	return pool[0] if pick_idx < 0 else pool[posmod(pick_idx, pool.size())]
static func config(id: String) -> Dictionary: return CONFIG.get(id, {})
static func lookup(identifier: String) -> Dictionary:
	for id: String in IDS:
		var c: Dictionary = config(id)
		if identifier == id or identifier == str(c["variant_id"]):
			return {"variant_id":c["variant_id"],"boss_id":id,"boss_name":c["name"],"boss_hp_mult":c["hp"],"boss_speed_mult":c["spd"],"boss_affix":c["affix"],"boss_guard":c["guard"][0],"boss_escorts":c["escorts"].duplicate(),"boss_skill_config_path":"res://resources/boss/%s.tres" % id,"boss_tip":c["tip"]}
	return {}
static func get_act_boss_target_ehp(act_index: int, boss_id: String = "") -> float:
	if act_index == 1: return 4000.0
	if act_index == 2: return 11000.0
	if boss_id == "red_eye_tyrant": return 30000.0
	if boss_id == "baiguling_lord": return 26000.0
	return 28000.0

static func absolute_hp_mult(id: String, wm: Dictionary, difficulty: String, asc_lv: int = 0) -> float:
	return float(config(id).get("hp", wm.get("boss_hp_mult", 1.0))) * float(DifficultyConfig.get_tier(difficulty).get("hp_mult", 1.0)) * AscensionConfig.get_boss_hp_mult_for_level(asc_lv, difficulty)
static func absolute_speed_mult(id: String, wm: Dictionary, difficulty: String) -> float:
	var spd: float = float(MAINLINE_SPEED_MULT[id]) if (not bool(wm.get("travel_mode", false)) and MAINLINE_SPEED_MULT.has(id)) else float(config(id).get("spd", wm.get("boss_speed_mult", 1.0)))
	return spd * float(DifficultyConfig.get_tier(difficulty).get("speed_mult", 1.0))
static func select_tiers(_map: Array, _act: int, _steps: int, _rng: RandomNumberGenerator = null) -> void:
	# 每幕严格仅保留第 12 层幕底 Boss，原中段 4 名首领已削弱降级为 T3 精英怪
	return

static func populate(node: MapNode, rng: RandomNumberGenerator, difficulty: String, asc: int) -> void:
	var id: String = str(node.wave_mod.get("early_boss_id", ""))
	if not is_sample(id):
		id = sample_for(node.act_index, node.col, rng.randi() % 2)
	var c: Dictionary = config(id)
	var phase: String = str(node.wave_mod.get("boss_tier", phase_for(node.act_index, node.col)))
	if not is_early_phase(phase): phase = "early_boss_mid"
	node.sub_waves = 3
	node.risk_level = 3
	node.time_of_day = "day"
	node.terrain_preset = str(node.wave_mod.get("early_terrain", "standard" if node.act_index == 1 else "ice_lanes"))
	node.env_hazard = TowerActConfig.pick_node_hazard(node.act_index, node.col, MapNode.NodeType.ELITE, node.terrain_preset, node.time_of_day, rng, difficulty)
	node.wave_mod = {"id":"boss","name":"中段首领","boss_tier":phase,"boss_id":id,"early_boss_id":id,"boss_variant_id":c["variant_id"],"boss_name":c["name"],"boss_tip":c["tip"],"absolute_base_stats":true,"boss_hp_mult":c["hp"],"boss_speed_mult":c["spd"],"boss_curse":c["curse"],"count_mult":1.0,"exp_mult":1.40,"speed_mult":1.0,"rank_difficulty":difficulty,"boss_skill_config_path":"res://resources/boss/%s.tres" % id,"boss_entry_sec":45.0}
	node.spawn_entries.clear()
	var lane: int = 1 + rng.randi_range(0, 2)
	var regular_count: int = 6 + node.act_index * 2 + (1 if asc >= 4 else 0)
	for i: int in range(regular_count):
		var unit: String = "cone" if i % 3 == 2 else "basic"
		node.spawn_entries.append({"id":unit,"golden":false,"early_wave":i % (node.sub_waves - 1),"affix":""})
	# All escorts count inside the encounter, not additive random heavy waves.
	for i: int in range((c["guard"] as Array).size()):
		node.spawn_entries.append({"id":str(c["guard"][i]),"golden":false,"early_wave":node.sub_waves - 1,"early_group":true,"boss_escort":true,"affix":"","row":lane,"formation_offset":-50.0 - float(i) * 38.0})
	node.spawn_entries.append({"id":id,"golden":true,"boss":true,"early_wave":node.sub_waves - 1,"early_group":true,"affix":c["affix"],"row":lane})
	for i: int in range((c["escorts"] as Array).size()):
		node.spawn_entries.append({"id":str(c["escorts"][i]),"golden":false,"early_wave":node.sub_waves - 1,"early_group":true,"boss_escort":true,"affix":"","row":lane + (-1 if i % 2 == 0 else 1)})
	ZombieNaturalPool.rebuild_preview(node)
	node.node_name = "中段首领 · %s" % c["name"]
	node.wave_summary = "%d波 · %s" % [node.sub_waves, c["name"]]
	node.reward_preview = "卡槽+1 + 蓝/紫植物3选1 + 稀有饰品2选1 + 精英金币×1.5"
	node.tactical_tip = str(c["tip"])

static func split(entries: Array, count: int) -> Array:
	var batches: Array = []
	for i: int in range(count): batches.append([])
	for e: Dictionary in entries:
		var idx: int = clampi(int(e.get("early_wave", 0)), 0, count - 1)
		batches[idx].append(e.duplicate(true))
	batches[count - 1].append({"id":"flag","golden":false,"wave_lead":true,"banner":"final","early_wave":count - 1,"affix":""})
	return batches

static func queue(entries: Array, diff: Dictionary, sub: int, prepare: float, rd: Node) -> Dictionary:
	var out: Array[Dictionary] = []
	for e: Dictionary in entries:
		var entry: Dictionary = e.duplicate(true)
		entry["delay"] = 0.28 if bool(entry.get("early_group", false)) else (0.8 if entry.has("banner") else 2.0 * float(diff["interval_mult"]))
		out.append(entry)
	out.reverse()
	var prep: float = AscensionConfig.adjust_prep_delay(8.0 * float(diff["interval_mult"]) if prepare < 0.0 else prepare, sub, rd)
	return {"queue":out,"flag_ratios":[0.94],"wave_delay_timer":prep,"spawn_interval":2.0,"is_boss_wave":out.any(func(e: Dictionary) -> bool: return bool(e.get("boss", false)))}

static func finalize_act_panel(node: MapNode, dr: Node) -> void:
	if node.act_index not in [1, 2, 3] or node.col != 12 or node.node_id != "boss" or dr == null: return
	var bid: String = str(node.wave_mod.get("boss_id", ""))
	var data: ZombieData = dr.call("get_zombie", bid) as ZombieData
	if data == null: return
	var affix: String = ""
	for e: Dictionary in node.spawn_entries:
		if bool(e.get("boss", false)): affix = str(e.get("affix", "")); break
	var base: float = data.max_health + data.armor_health
	if affix == "giant": base *= 1.35
	elif affix == "armored_plus": base += 0.45 * (data.armor_health if data.armor_health > 0.0 else data.max_health)
	var target_ehp: float = get_act_boss_target_ehp(node.act_index, bid)
	node.wave_mod["absolute_base_stats"] = true
	node.wave_mod["boss_tier"] = "act_boss"
	if node.act_index in [1, 2]:
		node.wave_mod["boss_entry_sec"] = 40.0
	node.wave_mod["boss_hp_mult"] = target_ehp / maxf(1.0, base)
	if MAINLINE_SPEED_MULT.has(bid):
		node.wave_mod["boss_speed_mult"] = float(MAINLINE_SPEED_MULT[bid])
