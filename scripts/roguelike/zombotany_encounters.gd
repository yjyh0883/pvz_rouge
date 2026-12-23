extends RefCounted
class_name ZombotanyEncounters

## Ordinary encounters share the existing iron-bucket slots instead of adding enemies.
const ELITE_IDS := ["gatling_zombie", "jalapeno_zombie"]


static func mix_bucket_slots(node: MapNode, encounter_rng: RandomNumberGenerator, registry: Node) -> void:
	if registry == null or node.node_type != MapNode.NodeType.BATTLE or (node.act_index == 1 and node.col < 4):
		return
	var bucket := registry.call("get_zombie", "bucket") as ZombieData
	if bucket == null:
		return
	var candidates: Array[String] = ["bucket"]
	var variants: Array[String] = ["peashooter_zombie"]
	if node.act_index >= 2 or node.col >= 5:
		variants.append("wallnut_zombie")
	for zid in variants:
		var data := registry.call("get_zombie", zid) as ZombieData
		if data != null and data.threat_cost > 0 and data.threat_cost <= bucket.threat_cost:
			candidates.append(zid)
	if candidates.size() < 2:
		return
	var rng := _slot_rng(node, encounter_rng)
	for entry in node.spawn_entries:
		if entry.get("id") != "bucket" or bool(entry.get("golden", false)) or bool(entry.get("boss", false)):
			continue
		var picked := candidates[rng.randi_range(0, candidates.size() - 1)]
		if picked != "bucket":
			entry["id"] = picked
			entry["affix"] = ""


static func append_elite_candidates(pool: Array, node: MapNode, registry: Node, max_threat: int) -> void:
	if registry == null or node.node_type != MapNode.NodeType.ELITE or node.act_index < 2:
		return
	for id in ELITE_IDS:
		var data := registry.call("get_zombie", id) as ZombieData
		if data != null and data.threat_cost <= max_threat and data not in pool:
			pool.append(data)


static func _slot_rng(node: MapNode, encounter_rng: RandomNumberGenerator) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([encounter_rng.state, node.act_index, node.col, node.row, "zombotany"])
	return rng
