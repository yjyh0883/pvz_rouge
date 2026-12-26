extends RefCounted
class_name EarlyBossCatalog

const IDS := ["frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard", "frost_ice_roller"]
const CONFIG := {
	"frontyard_bucket_breaker": {"variant_id":"a1_l1_bucket_breaker","name":"铁桶破阵手","body":420.0,"armor":460.0,"speed":21.0,"hp":1.15,"spd":0.90,"affix":"armored_plus","guard":["cone"],"escorts":["basic","basic"],"art":"frontyard_bucket_breaker","curse":"","tip":"重击前有预警，冰控或拆甲可以打断。"},
	"frontyard_tackle_captain": {"variant_id":"a1_l2_tackle_captain","name":"橄榄球冲阵队长","body":720.0,"armor":640.0,"speed":30.0,"hp":1.25,"spd":0.80,"affix":"","guard":["cone"],"escorts":["polevault","basic","basic"],"art":"frontyard_tackle_captain","curse":"curse_tax_collector","tip":"冲锋预警时硬控可打断并制造易伤窗口。"},
	"frost_rime_guard": {"variant_id":"a2_l1_rime_guard","name":"冰甲守卫","body":1500.0,"armor":1850.0,"speed":21.0,"hp":1.05,"spd":0.85,"affix":"frost_immune","guard":["cone"],"escorts":["bucket","basic"],"art":"frost_rime_guard","curse":"","tip":"霜息覆盖前方三行；打破冰甲后霜息永久停止。"},
	"frost_ice_roller": {"variant_id":"a2_l2_ice_roller","name":"冰辙压路王","body":2500.0,"armor":1450.0,"speed":22.0,"hp":1.15,"spd":0.75,"affix":"tenacious","guard":["bucket","cone"],"escorts":["basic","basic"],"art":"frost_ice_roller","curse":"curse_frost_shackle","tip":"地刺高效破轮，普通伤害也能破轮；临时冰辙会融化。"},
}
static func phase_for(act: int, col: int) -> String:
	if act in [1, 2] and col in [4,8]: return "early_boss_t1" if col == 4 else "early_boss_t2"
	return ""
static func is_early_phase(phase: String) -> bool: return phase in ["early_boss_t1","early_boss_t2"]
static func is_sample(id: String) -> bool: return id in IDS
static func sample_for(act: int, col: int) -> String:
	return IDS[(act-1)*2+(0 if col==4 else 1)] if phase_for(act,col)!="" else ""
static func config(id: String) -> Dictionary: return CONFIG.get(id,{})
static func lookup(identifier: String) -> Dictionary:
	for id in IDS:
		var c:=config(id)
		if identifier==id or identifier==str(c["variant_id"]):
			return {"variant_id":c["variant_id"],"boss_id":id,"boss_name":c["name"],"boss_hp_mult":c["hp"],"boss_speed_mult":c["spd"],"boss_affix":c["affix"],"boss_guard":c["guard"][0],"boss_escorts":c["escorts"].duplicate(),"boss_skill_config_path":"res://resources/boss/%s.tres" % id,"boss_tip":c["tip"]}
	return {}
static func absolute_hp_mult(id: String, wm: Dictionary, difficulty: String) -> float:
	return float(config(id).get("hp",wm.get("boss_hp_mult",1.0))) * float(DifficultyConfig.get_tier(difficulty).get("hp_mult",1.0))
static func absolute_speed_mult(id: String, wm: Dictionary, difficulty: String) -> float:
	return float(config(id).get("spd",wm.get("boss_speed_mult",1.0))) * float(DifficultyConfig.get_tier(difficulty).get("speed_mult",1.0))
static func select_tiers(map: Array, act: int, steps: int) -> void:
	if steps != 12 or act not in [1,2]: return
	for col: int in [4,8]:
		for i in range((map[col] as Array).size()):
			var node:=map[col][i] as MapNode
			node.node_type = MapNode.NodeType.BOSS
			node.wave_mod["boss_tier"] = phase_for(act,col)
			node.wave_mod["early_terrain"]=["standard","power_tiles","sun_ruins"][i%3] if act==1 else ["ice_lanes","frost_basin","standard"][i%3]

static func populate(node: MapNode, rng: RandomNumberGenerator, difficulty: String, asc: int) -> void:
	var id := sample_for(node.act_index,node.col)
	var c := config(id)
	var phase := phase_for(node.act_index,node.col)
	var t2 := node.col == 8
	node.sub_waves = 3 if t2 else 2
	node.risk_level = 3 if t2 else 2
	node.time_of_day = "day"
	node.terrain_preset = str(node.wave_mod.get("early_terrain","standard" if node.act_index==1 else "ice_lanes"))
	node.env_hazard = TowerActConfig.pick_node_hazard(node.act_index,node.col,MapNode.NodeType.ELITE,node.terrain_preset,node.time_of_day,rng,difficulty)
	node.wave_mod = {"id":"boss","name":"第二层关底" if t2 else "第一层关底","boss_tier":phase,"boss_id":id,"boss_variant_id":c["variant_id"],"boss_name":c["name"],"boss_tip":c["tip"],"absolute_base_stats":true,"boss_hp_mult":c["hp"],"boss_speed_mult":c["spd"],"boss_curse":c["curse"],"count_mult":1.0,"exp_mult":1.45 if t2 else 1.20,"speed_mult":1.0,"rank_difficulty":difficulty,"boss_skill_config_path":"res://resources/boss/%s.tres" % id,"boss_entry_sec":35.0 if t2 else 40.0}
	node.spawn_entries.clear()
	var lane := 1+rng.randi_range(0,2)
	var regular_count := 4+node.act_index*2+(2 if t2 else 0)+(1 if asc>=4 else 0)
	for i in range(regular_count):
		var unit := "cone" if i%3==2 else "basic"
		node.spawn_entries.append({"id":unit,"golden":false,"early_wave":i%(node.sub_waves-1),"affix":""})
	# All escorts count inside the encounter, not additive random heavy waves.
	for i in range((c["guard"] as Array).size()):
		node.spawn_entries.append({"id":str(c["guard"][i]),"golden":false,"early_wave":node.sub_waves-1,"early_group":true,"boss_escort":true,"affix":"","row":lane,"formation_offset":-50.0-float(i)*38.0})
	node.spawn_entries.append({"id":id,"golden":true,"boss":true,"early_wave":node.sub_waves-1,"early_group":true,"affix":c["affix"],"row":lane})
	for i in range((c["escorts"] as Array).size()):
		node.spawn_entries.append({"id":str(c["escorts"][i]),"golden":false,"early_wave":node.sub_waves-1,"early_group":true,"boss_escort":true,"affix":"","row":lane+(-1 if i%2==0 else 1)})
	ZombieNaturalPool.rebuild_preview(node)
	node.node_name = "%s · %s" % ["第二层关底" if t2 else "第一层关底",c["name"]]
	node.wave_summary = "%d波 · %s" % [node.sub_waves,c["name"]]
	node.reward_preview = "蓝/紫植物3选1 + 稀有饰品2选1 + 精英金币×1.5" if t2 else "蓝/紫植物3选1 + 普通饰品 + 首通卡槽"
	node.tactical_tip = str(c["tip"])

static func split(entries: Array, count: int) -> Array:
	var batches: Array = []
	for i in range(count): batches.append([])
	for e in entries:
		var idx := clampi(int(e.get("early_wave",0)),0,count-1)
		batches[idx].append(e.duplicate(true))
	batches[count-1].append({"id":"flag","golden":false,"wave_lead":true,"banner":"final","early_wave":count-1,"affix":""})
	return batches

static func queue(entries: Array, diff: Dictionary, sub: int, prepare: float, rd: Node) -> Dictionary:
	var out: Array[Dictionary] = []
	for e in entries:
		var entry: Dictionary = e.duplicate(true)
		entry["delay"] = 0.28 if bool(entry.get("early_group",false)) else (0.8 if entry.has("banner") else 2.0 * float(diff["interval_mult"]))
		out.append(entry)
	out.reverse()
	var prep := AscensionConfig.adjust_prep_delay(8.0 * float(diff["interval_mult"]) if prepare<0.0 else prepare,sub,rd)
	return {"queue":out,"flag_ratios":[0.94],"wave_delay_timer":prep,"spawn_interval":2.0,"is_boss_wave":out.any(func(e: Dictionary)->bool: return bool(e.get("boss",false)))}

static func finalize_act_panel(node: MapNode, dr: Node) -> void:
	if node.act_index not in [1, 2, 3] or node.col != 12 or node.node_id != "boss" or dr == null: return
	var bid := str(node.wave_mod.get("boss_id", ""))
	var data := dr.call("get_zombie", bid) as ZombieData
	if data == null: return
	var affix := ""
	for e in node.spawn_entries:
		if bool(e.get("boss", false)): affix = str(e.get("affix", "")); break
	var base := data.max_health + data.armor_health
	if affix == "giant": base *= 1.35
	elif affix == "armored_plus": base += 0.45 * (data.armor_health if data.armor_health > 0.0 else data.max_health)
	var target_ehp := 4000.0 if node.act_index == 1 else (15000.0 if node.act_index == 2 else (62000.0 if bid == "red_eye_tyrant" else (56000.0 if bid == "baiguling_lord" else 59000.0)))
	node.wave_mod["absolute_base_stats"] = true
	node.wave_mod["boss_tier"] = "act_boss"
	if node.act_index in [1, 2]:
		node.wave_mod["boss_entry_sec"] = 40.0
	node.wave_mod["boss_hp_mult"] = target_ehp / maxf(1.0, base)

