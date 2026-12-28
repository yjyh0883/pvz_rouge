extends RefCounted
class_name MapHorizonPreviewHelper

## 地图前方 2–3 步轻量战略前瞻助手（零 Autoload 静态引用）

const MECHANIC_SHORT := {
	"balloon": "空袭",
	"flying": "空袭",
	"digger": "掘地",
	"catapult": "投石",
	"newspaper": "破报",
	"dolphin": "水袭",
	"shield": "重甲",
	"ice_vehicle": "冰车",
	"summon": "召唤",
	"heavy": "重甲",
}


static func compute_steps_ahead(from_node: MapNode, target: MapNode, max_depth: int = 3) -> int:
	if from_node == null or target == null or from_node == target:
		return -1
	var seen: Dictionary = {from_node: true}
	var queue: Array = [{"node": from_node, "d": 0}]
	while not queue.is_empty():
		var item: Dictionary = queue.pop_front()
		var cur: MapNode = item["node"] as MapNode
		var d: int = int(item["d"])
		if d >= max_depth:
			continue
		for nv in cur.connected_nodes:
			var nxt: MapNode = nv as MapNode
			if nxt == null or seen.has(nxt):
				continue
			if nxt == target:
				return d + 1
			seen[nxt] = true
			queue.append({"node": nxt, "d": d + 1})
	return -1


static func build_masked_horizon(node: MapNode, steps_ahead: int, deck: Array = [], _owned_items: Array = []) -> Dictionary:
	var out: Dictionary = {"env_text": "", "tip_text": ""}
	if node == null or not node.is_combat_node() or steps_ahead < 2 or steps_ahead > 3:
		return out
	var parts: Array[String] = []
	if node.terrain_preset != "" and node.terrain_preset != "standard":
		parts.append(node.get_terrain_label())
	var hid: String = str(node.env_hazard.get("id", "clear"))
	if hid != "" and hid != "clear":
		parts.append(str(node.env_hazard.get("name", "特殊气候")))
	elif node.time_of_day == "night":
		parts.append("黑夜")
	if steps_ahead == 2:
		var threats: Array[String] = _collect_dominant_threats(node)
		if not threats.is_empty():
			parts.append("威胁[%s]" % "/".join(threats))
		out["env_text"] = ("前瞻(+2步)：" + " · ".join(parts)) if not parts.is_empty() else "前瞻(+2步)：常规陆地战"
		var owned_ids: Dictionary = {}
		for i in range(deck.size()):
			var eff: Dictionary = PlantGrowthService.resolve_slot_effective(deck, i)
			owned_ids[str(eff.get("plant_id", ""))] = true
		if WaterMapIntelHelper.get_water_label(node) != "":
			out["tip_text"] = "前瞻：" + WaterMapIntelHelper.get_node_alert(node)
		elif node.terrain_preset in ["roof", "scorch_roof"] and not owned_ids.has("flower_pot"):
			out["tip_text"] = "前瞻预警：前方2步为屋顶，建议提前购入花盆"
		elif node.terrain_preset in ["pool", "pool_canal"] and not (owned_ids.has("lily_pad") or owned_ids.has("cattail") or owned_ids.has("sea_shroom")):
			out["tip_text"] = "前瞻预警：前方2步为泳池，建议提前补充睡莲/水生"
	else:
		out["env_text"] = ("远景(+3步)：" + " · ".join(parts)) if not parts.is_empty() else ""
	return out


static func _collect_dominant_threats(node: MapNode) -> Array[String]:
	var threats: Array[String] = []
	if node.node_type == MapNode.NodeType.BOSS:
		threats.append("首领")
	for mt_v in (node.wave_mod.get("mechanic_tags", []) as Array):
		var lbl: String = str(MECHANIC_SHORT.get(str(mt_v), ""))
		if lbl != "" and not (lbl in threats):
			threats.append(lbl)
		if threats.size() >= 2:
			return threats
	for zp_v in node.zombie_preview:
		if not (zp_v is Dictionary):
			continue
		var zid: String = str((zp_v as Dictionary).get("id", ""))
		var lbl2: String = ""
		if zid == "catapult": lbl2 = "投石"
		elif zid == "balloon": lbl2 = "空袭"
		elif zid == "digger": lbl2 = "掘地"
		elif zid == "newspaper": lbl2 = "破报"
		elif zid in ["bucket", "frost_bucket", "football", "screendoor", "gargantuar", "giga_gargantuar"]: lbl2 = "重甲"
		else:
			var hm: String = SquadPoolExtended.get_hard_mechanic(zid, EncounterSquadCatalog.HARD_MECHANIC_OF)
			lbl2 = str(MECHANIC_SHORT.get(hm, ""))
		if lbl2 != "" and not (lbl2 in threats):
			threats.append(lbl2)
		if threats.size() >= 2:
			break
	return threats
