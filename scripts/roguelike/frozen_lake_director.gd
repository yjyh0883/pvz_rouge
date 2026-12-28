extends RefCounted
class_name FrozenLakeDirector

## 「冰封湖面」独立关卡分配（仅限第 II/III 幕困难战/精英战）与特殊事件战斗桥接
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const PRESET_ID: String = FrozenLakeService.PRESET_ID
const EVENT_ID: String = "frozen_lake_expedition"
const MOD_ACTIVE_EVENT: String = "active_frozen_lake_event"
const EVENT_WIN_GOLD: int = 85
const EVENT_WIN_CELLS: int = 140
const EVENT_CONSOLATION_GOLD: int = 25

static var _icon_cache: Texture2D = null


static func assign_hard_battle_nodes(map: Array, act: int, rng: RandomNumberGenerator, deck: Variant = []) -> int:
	if act not in [2, 3] or map.size() < 4 or rng == null:
		return 0
	var candidates: Array[MapNode] = []
	for layer: int in range(3, map.size() - 1):
		if layer == 6:
			continue
		for raw: Variant in map[layer]:
			var node: MapNode = raw as MapNode
			if node == null or node.is_early_boss():
				continue
			var is_hard_eligible: bool = node.node_type == MapNode.NodeType.ELITE or (node.node_type == MapNode.NodeType.BATTLE and CombatPoolHelper.resolve_combat_tier(act, node.col, node.node_type) == "hard")
			if not is_hard_eligible or FloodTerrainService.is_flood_preset(node.terrain_preset):
				continue
			if _layer_has_land_combat(map[layer], node) and _all_parents_can_bypass(map, node, deck):
				candidates.append(node)
	if candidates.is_empty():
		return 0
	var selected: MapNode = candidates[rng.randi_range(0, candidates.size() - 1)]
	selected.terrain_preset = PRESET_ID
	selected.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, PRESET_ID)
	selected.set_meta(SeasonMapDirector.META_MAP_ID, PRESET_ID)
	return 1


static func _layer_has_land_combat(layer_nodes: Array, target: MapNode) -> bool:
	var combat_count: int = 0
	var has_diff_land: bool = false
	for raw: Variant in layer_nodes:
		var other: MapNode = raw as MapNode
		if other == null or not other.is_combat_node():
			continue
		combat_count += 1
		if other != target and other.terrain_preset != PRESET_ID and not SeasonMapDirector.is_strong_mechanic_terrain(other.terrain_preset):
			has_diff_land = true
	return combat_count >= 2 and has_diff_land


static func _all_parents_can_bypass(map: Array, target: MapNode, deck: Variant) -> bool:
	if target.col <= 0 or target.col >= map.size():
		return false
	var incoming: int = 0
	for raw: Variant in map[target.col - 1]:
		var parent: MapNode = raw as MapNode
		if parent == null or target not in parent.connected_nodes:
			continue
		incoming += 1
		var can_bypass: bool = false
		var compatible_combat: bool = false
		for next_raw: Variant in parent.connected_nodes:
			var other: MapNode = next_raw as MapNode
			if other == null or other == target or other.terrain_preset == PRESET_ID:
				continue
			if not other.is_combat_node():
				can_bypass = true
			elif not SeasonMapDirector.is_strong_mechanic_terrain(other.terrain_preset) or SeasonMapDirector.has_carrier_for_terrain(deck, other.terrain_preset):
				can_bypass = true
				compatible_combat = true
		var target_was_compatible: bool = not SeasonMapDirector.is_strong_mechanic_terrain(target.terrain_preset) or SeasonMapDirector.has_carrier_for_terrain(deck, target.terrain_preset)
		if not can_bypass or (target_was_compatible and not compatible_combat):
			return false
	return incoming > 0


static func apply_blueprint_flavor(node: MapNode, rng: RandomNumberGenerator) -> void:
	if node == null or node.terrain_preset != PRESET_ID:
		return
	var primary: String = str(node.env_hazard.get("primary", ""))
	if not (primary in ["snow", "blizzard", "hail", "overcast"]) or node.env_hazard.has("flood_plan"):
		var roll: float = rng.randf() if rng != null else 0.0
		var next_p: String = "snow" if roll < 0.45 else ("blizzard" if roll < 0.80 else "overcast")
		node.env_hazard = WeatherCatalog.normalize_hazard({"id": next_p, "primary": next_p, "overlay": "none", "intensity": 1.0}, node.time_of_day, true)
	var has_heavy: bool = false
	for e: Dictionary in node.spawn_entries:
		if str(e.get("id", "")) in ["zomboni", "gargantuar", "catapult", "frost_ice_roller", "frontyard_bucket_breaker", "frontyard_tackle_captain"]:
			has_heavy = true
			break
	if not has_heavy:
		var ml: SceneTree = Engine.get_main_loop() as SceneTree
		var dr: Node = ml.root.get_node_or_null("DataRegistry") if ml != null else null
		var picks: Array[String] = ["zomboni", "frost_ice_roller", "catapult"]
		if node.act_index > 2:
			picks = ["zomboni", "gargantuar", "catapult"]
		var added: int = 0
		for zid: String in picks:
			if added >= (1 if node.act_index <= 2 else 2):
				break
			if ZombieNaturalPool.allows(zid) and (dr == null or dr.call("get_zombie", zid) != null):
				node.spawn_entries.append({"id": zid, "golden": false})
				added += 1
	if not ("冰湖破冰挑战" in node.reward_preview):
		node.reward_preview += " ｜ 冰湖破冰挑战"


static func is_event_battle_active(rd: Node) -> bool:
	if rd == null:
		return false
	var raw: Variant = RunModifierHelper.get_mods(rd).get(MOD_ACTIVE_EVENT, {})
	return raw is Dictionary and not (raw as Dictionary).is_empty()


static func start_event_battle(rd: Node, act_index: int) -> void:
	if rd != null:
		RunModifierHelper.set_mod(rd, MOD_ACTIVE_EVENT, {"act_index": clampi(act_index, 1, 3)})


static func clear_event_battle(rd: Node) -> void:
	if rd != null:
		RunModifierHelper.set_mod(rd, MOD_ACTIVE_EVENT, {})


static func build_event_battle_node(rd: Node, dr: Node) -> MapNode:
	var n := MapNode.new()
	n.node_type = MapNode.NodeType.BATTLE
	n.act_index = clampi(int(rd.get("current_act")) if rd != null else 2, 1, 3)
	n.col = 4
	n.wave_num = 1
	n.sub_waves = 2
	n.time_of_day = "dusk"
	n.terrain_preset = PRESET_ID
	n.node_name = "冰封湖面 · 奇遇挑战"
	n.env_hazard = WeatherCatalog.normalize_hazard({"id": "snow", "primary": "snow", "overlay": "none", "intensity": 1.0}, "dusk", true)
	n.wave_mod = {
		"id": "frozen_lake_event", "name": "冰封湖面奇遇",
		"desc": "重击与火焰会裂冰变水，通关获丰厚奖励",
		"count_mult": 1.0, "exp_mult": 1.25, "speed_mult": 1.0, "combat_tier": "hard",
	}
	var seq: Array[Dictionary] = [
		{"id": "basic", "c": 5}, {"id": "cone", "c": 4}, {"id": "bucket", "c": 2},
		{"id": "frost_bucket", "c": 1}, {"id": "zomboni", "c": 2},
		{"id": "gargantuar" if n.act_index >= 3 else "catapult", "c": 1}, {"id": "flag", "c": 1},
	]
	for item: Dictionary in seq:
		var zid: String = str(item["id"])
		if dr == null or dr.call("get_zombie", zid) != null:
			for _i: int in range(int(item["c"])):
				n.spawn_entries.append({"id": zid, "golden": false})
	return n


static func finish_event_battle(gm: GameManager, rd: Node, won: bool) -> void:
	if gm.game_state == GameManager.GameState.GAME_OVER:
		return
	gm.game_state = GameManager.GameState.GAME_OVER
	GameSpeedHelper.clear_active_scale()
	if gm.tactical_controller:
		gm.tactical_controller.reset_time_scale()
	if won:
		rd.call("add_gold", EVENT_WIN_GOLD)
		var rng: RandomNumberGenerator = RunRngService.next_for_run(rd, "frozen_lake_event_reward")
		var bonus_txt: String = ""
		if rng.randf() < 0.5:
			bonus_txt = MapEventService.grant_random_relic(rd, rng)
		else:
			rd.call("add_brain_cells", EVENT_WIN_CELLS)
			bonus_txt = "+%d 脑细胞" % EVENT_WIN_CELLS
		var detail: String = "+%dG · %s" % [EVENT_WIN_GOLD, bonus_txt]
		MinigameCatalog.set_result_banner(rd, "冰封湖面通关", detail, true)
		rd.call("record_buff_acquired", "冰封湖面奇遇", detail, "event")
	else:
		rd.call("add_gold", EVENT_CONSOLATION_GOLD)
		MinigameCatalog.set_result_banner(rd, "冰封湖面撤离", "+%dG" % EVENT_CONSOLATION_GOLD, false)
		rd.call("record_buff_acquired", "冰封湖面奇遇", "+%dG" % EVENT_CONSOLATION_GOLD, "event")
	clear_event_battle(rd)
	gm.remove_meta("is_minigame_battle")
	rd.call("complete_pending_node")
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	if gm.is_inside_tree():
		gm.get_tree().change_scene_to_file("res://scenes/level_select.tscn")


static func get_node_alert() -> String:
	return "冰封湖面：重击与火焰会裂冰变水（破冰前2秒预警）。"


static func get_node_icon() -> Texture2D:
	if _icon_cache != null:
		return _icon_cache
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var center := Vector2(32.0, 32.0)
	for y: int in range(64):
		for x: int in range(64):
			var p := Vector2(x + 0.5, y + 0.5) - center
			var ax: float = absf(p.x)
			var ay: float = absf(p.y)
			var d: float = maxf(ax * 0.866 + ay * 0.5, ay)
			if d <= 26.0:
				var c := Color(0.14, 0.34, 0.52) if d > 22.5 else (Color(0.56, 0.88, 1.0) if (p.y < -4.0 or d > 19.0) else Color(0.28, 0.66, 0.88))
				img.set_pixel(x, y, c)
	var lines: Array[Array] = [
		[Vector2(32, 32), Vector2(20, 14)], [Vector2(20, 14), Vector2(14, 18)],
		[Vector2(32, 32), Vector2(46, 20)], [Vector2(46, 20), Vector2(52, 29)],
		[Vector2(32, 32), Vector2(26, 50)], [Vector2(26, 50), Vector2(38, 54)],
	]
	for seg: Array in lines:
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var steps: int = maxi(1, int(a.distance_to(b) * 2.0))
		for i: int in range(steps + 1):
			var pt: Vector2 = a.lerp(b, float(i) / float(steps))
			for oy: int in range(-1, 2):
				for ox: int in range(-1, 2):
					var px: int = clampi(int(pt.x) + ox, 0, 63)
					var py: int = clampi(int(pt.y) + oy, 0, 63)
					img.set_pixel(px, py, Color(0.95, 1.0, 1.0) if (ox == 0 and oy == 0) else Color(0.10, 0.28, 0.44))
	_icon_cache = ImageTexture.create_from_image(img)
	return _icon_cache
