extends RefCounted
class_name ZombieNaturalPool

## Original PvZ1 regular roster. Zombotany minigame variants are console-only too.
const ORIGINAL_IDS := ["basic", "flag", "cone", "bucket", "polevault", "newspaper", "screendoor", "football", "dancing", "backup_dancer", "disco_dancing", "disco_backup_dancer", "dolphin_rider", "balloon", "digger", "pogo", "bobsled", "zomboni", "ladder", "catapult", "gargantuar", "imp", "jackinthebox", "yeti_treasure"]
const CONFIG_PATH := "user://zombie_natural_pool.cfg"
static var _loaded := false
static var _expanded := false
static var _test_override := -1


static func is_original(id: String) -> bool:
	return id in ORIGINAL_IDS


static func expanded() -> bool:
	if _test_override >= 0:
		return _test_override == 1
	if not _loaded:
		var cfg := ConfigFile.new()
		if cfg.load(CONFIG_PATH) == OK:
			_expanded = bool(cfg.get_value("spawn", "expanded", false))
		_loaded = true
	return _expanded


static func set_expanded(value: bool) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("spawn", "expanded", value)
	if cfg.save(CONFIG_PATH) != OK:
		return false
	_loaded = true; _expanded = value
	return true


static func set_test_override(value: int) -> void:
	if DisplayServer.get_name() == "headless":
		_test_override = clampi(value, -1, 1)


static func allows(id: String) -> bool:
	return expanded() or is_original(id)


static func _registry() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("DataRegistry") if tree else null


static func resolve_id(id: String, boss: bool = false) -> String:
	if allows(id):
		return id
	if boss:
		return "gargantuar"
	match id:
		"frost_cone", "night_sprinter": return "cone"
		"frost_bucket": return "bucket"
		"canal_diver", "whirlpool_diver": return "dolphin_rider"
	var dr := _registry()
	var zd: ZombieData = dr.call("get_zombie", id) as ZombieData if dr else null
	if zd != null and RowSpawnSelector.resolve_zombie_affinity(zd) == "water":
		return "dolphin_rider"
	if zd == null:
		return "basic"
	match ZombieSpawnRanks.classify(zd):
		ZombieSpawnRanks.Rank.T0: return "imp" if zd.max_health < 200 else "basic"
		ZombieSpawnRanks.Rank.T1: return "cone"
		ZombieSpawnRanks.Rank.T2: return "bucket"
		ZombieSpawnRanks.Rank.T3: return "football"
	return "gargantuar"


static func sanitize_entry(entry: Dictionary, boss_id: String = "") -> Dictionary:
	var id := str(entry.get("id", "basic"))
	if allows(id):
		return entry
	var is_boss := bool(entry.get("boss", false))
	var chosen := boss_id if is_boss and is_original(boss_id) else resolve_id(id, is_boss)
	var copy := entry.duplicate(true)
	copy["id"] = chosen
	var dr := _registry()
	var data: ZombieData = dr.call("get_zombie", chosen) as ZombieData if dr else null
	if copy.has("spawn_rank"):
		copy["spawn_rank"] = int(ZombieSpawnRanks.classify(data, is_boss))
	return copy


static func sanitize_entries(entries: Array, boss_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw in entries:
		if raw is Dictionary:
			out.append(sanitize_entry(raw, boss_id))
	return out


static func fix_boss_mod(wm: Dictionary, act: int) -> String:
	if expanded():
		return str(wm.get("boss_id", ""))
	var old := str(wm.get("boss_id", ""))
	if old == "" or is_original(old):
		return old
	var v := BossRosterCatalog.roll_boss_for_act(act)
	var id := str(v.get("boss_id", "gargantuar"))
	for key in ["boss_id", "boss_name", "boss_hp_mult", "boss_speed_mult", "boss_tip", "boss_taunt", "boss_skill_config_path"]:
		if v.has(key): wm[key] = v[key]
		else: wm.erase(key)
	wm["boss_id"] = id
	wm["boss_variant_id"] = str(v.get("variant_id", ""))
	wm["boss_portrait_path"] = str(v.get("portrait_path", ""))
	return id


static func sanitize_node(node: MapNode) -> void:
	if expanded() or node == null or not node.is_combat_node():
		return
	var changed := false
	var old_boss := str(node.wave_mod.get("boss_id", ""))
	# Legacy maps may contain an authored non-original boss without complete metadata.
	if old_boss == "":
		for e in node.spawn_entries:
			if bool(e.get("boss", false)) and not is_original(str(e.get("id", ""))):
				old_boss = str(e["id"]); node.wave_mod["boss_id"] = old_boss; break
	var boss_id := fix_boss_mod(node.wave_mod, node.act_index)
	changed = old_boss != "" and old_boss != boss_id
	var entries := sanitize_entries(node.spawn_entries, boss_id)
	for i in range(entries.size()):
		if str(entries[i].get("id")) != str(node.spawn_entries[i].get("id")):
			changed = true
	node.spawn_entries = entries
	for preview in node.zombie_preview:
		if not is_original(str(preview.get("id", ""))):
			changed = true
	if not changed:
		return
	for k in ["squad_id", "squad_name", "squad_tip", "mechanic_tags"]:
		node.wave_mod.erase(k)
	node.wave_summary = "原版僵尸阵容"
	if node.node_type == MapNode.NodeType.BOSS and old_boss != boss_id:
		node.node_name = str(node.wave_mod.get("boss_name", "首领战"))
	rebuild_preview(node)


static func rebuild_preview(node: MapNode) -> void:
	var dr := _registry()
	var by_id := {}
	for e in node.spawn_entries:
		var id := str(e.get("id", "basic"))
		var boss := bool(e.get("boss", false))
		if not by_id.has(id):
			var data: ZombieData = dr.call("get_zombie", id) as ZombieData if dr else null
			by_id[id] = {"id": id, "name": data.zombie_name if data else id, "count": 0,
				"threat": data.threat_cost if data else 10,
				"trait_tag": MapEncounterTextHelper.get_zombie_trait_label(id, boss), "is_boss": false,
				"rank_label": ZombieSpawnRanks.label(ZombieSpawnRanks.classify(data, boss)), "portrait_path": ""}
		var p: Dictionary = by_id[id]
		p["count"] = int(p["count"]) + 1
		if boss:
			p["is_boss"] = true
			p["name"] = str(node.wave_mod.get("boss_name", p["name"]))
			p["portrait_path"] = str(node.wave_mod.get("boss_portrait_path", ""))
			p["trait_tag"] = "首领"
			p["rank_label"] = ZombieSpawnRanks.label(ZombieSpawnRanks.Rank.T4)
	node.zombie_preview.clear()
	for p in by_id.values():
		node.zombie_preview.append(p)
	node.zombie_preview.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return bool(a["is_boss"]) if bool(a["is_boss"]) != bool(b["is_boss"]) else int(a["threat"]) > int(b["threat"]))
	node.tactical_tip = MapEncounterTextHelper.build_tactical_tip(node)


static func sanitize_run_map(rd: Node) -> void:
	if rd == null or expanded():
		return
	var cmap: Dictionary = rd.get("current_map") as Dictionary
	for layer in cmap.get("layers", []):
		for node in layer:
			if node is MapNode: sanitize_node(node)
	var active := cmap.get("current_node") as MapNode
	if active != null: sanitize_node(active)
	var mods: Dictionary = rd.get("next_wave_mod") as Dictionary
	fix_boss_mod(mods, int(rd.get("current_act")))
