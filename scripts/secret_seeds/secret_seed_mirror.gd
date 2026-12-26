extends RefCounted
class_name SecretSeedMirror

## 彩蛋④：镜像草坪 · 植物僵尸反攻（零 Autoload 静态引用）
## 分幕按威胁预算置换植物头僵尸、保护伞3×3弹反敌弹(150%/210%)、高坚果/南瓜头减伤45%、
## 双生沃土(2/4格)及击杀掉落免费临时种子包（限3张，零污染RunData.deck）。

const REPLACE_RATIO := [0.25, 0.40, 0.55]
const ZBOT_IDS: Array[String] = ["peashooter_zombie", "wallnut_zombie", "gatling_zombie", "jalapeno_zombie"]
const REFLECT_ICD_BASE_MS := 300
const REFLECT_ICD_UPG_MS := 180
const TEMP_CAP := 3

const TEMP_DROPS := {
	"peashooter_zombie": {"pid": "peashooter", "star": 1, "chance": 0.18},
	"wallnut_zombie": {"pid": "wallnut", "star": 1, "chance": 0.18},
	"gatling_zombie": {"pid": "repeater", "star": 2, "chance": 0.08},
	"jalapeno_zombie": {"pid": "jalapeno", "star": 1, "chance": 0.06},
}


static func transform_encounter_entries(node: MapNode, rng: RandomNumberGenerator, act_index: int, dr: Node) -> void:
	if node == null or rng == null or dr == null or not SecretSeedService.has_rule("mirror_lawn"):
		return
	if node.spawn_entries.is_empty():
		return
	var ai := clampi(act_index - 1, 0, 2)
	var allowed: Array[String] = ["peashooter_zombie", "wallnut_zombie"]
	if act_index >= 2 or node.col >= 7:
		allowed.append("gatling_zombie")
	if act_index >= 2 or node.col >= 9:
		allowed.append("jalapeno_zombie")
	var ratio := float(REPLACE_RATIO[ai])
	var target_budget := 0.0
	var pool_indices: Array[int] = []
	for i in range(node.spawn_entries.size()):
		var e := node.spawn_entries[i] as Dictionary
		var zid := str(e.get("id", "basic"))
		if bool(e.get("boss", false)) or bool(e.get("yeti", false)) or zid in ["flag", "yeti_treasure"]:
			continue
		var zd := dr.call("get_zombie", zid) as ZombieData
		target_budget += float(maxi(8, zd.threat_cost if zd != null else 10))
		pool_indices.append(i)
	target_budget *= ratio
	RunRngService.shuffle_array(pool_indices, rng)
	var spent := 0.0
	var jalapeno_cnt := 0
	var jalapeno_cap := 1 if act_index == 1 else (2 if act_index == 2 else 4)
	for idx in pool_indices:
		if spent >= target_budget:
			break
		var pick_id := allowed[rng.randi() % allowed.size()]
		if pick_id == "jalapeno_zombie" and jalapeno_cnt >= jalapeno_cap:
			pick_id = "peashooter_zombie"
		var zd_n := dr.call("get_zombie", pick_id) as ZombieData
		var tc := float(maxi(12, zd_n.threat_cost if zd_n != null else 20))
		if spent + tc > target_budget + 18.0:
			continue
		var cur := (node.spawn_entries[idx] as Dictionary).duplicate(true)
		cur["id"] = pick_id
		node.spawn_entries[idx] = cur
		spent += tc
		if pick_id == "jalapeno_zombie":
			jalapeno_cnt += 1


static func try_umbrella_reflect(pea: Node2D, grid: GridManager, row: int, col: int) -> bool:
	if pea == null or grid == null or bool(pea.get_meta("secret_reflected", false)):
		return false
	if not SecretSeedService.has_rule("mirror_lawn"):
		return false
	var umb := UmbrellaLeaf.find_protector_for_cell(grid.get_tree(), Vector2i(col, row))
	if umb == null:
		return false
	var now_ms := BattleClock.now_ms()
	var icd_ms := REFLECT_ICD_UPG_MS if SecretSeedService.has_upgrade("mirror_reflect_plus") else REFLECT_ICD_BASE_MS
	if now_ms < int(umb.get_meta("mirror_reflect_until_ms", 0)):
		pea.set_meta("umbrella_half_dmg", true)
		return false
	umb.set_meta("mirror_reflect_until_ms", now_ms + icd_ms)
	pea.set_meta("secret_reflected", true)
	pea.set_meta("reflect_pierce", 1 if umb.star_level >= 3 else 0)
	pea.set_meta("reflect_splash", umb.star_level >= 4)
	pea.set_meta("reflect_hit_ids", {})
	var mult := 2.10 if SecretSeedService.has_upgrade("mirror_reflect_plus") else 1.50
	pea.set("damage", float(pea.get("damage")) * mult)
	pea.modulate = Color(0.55, 1.0, 0.72, 1.0)
	umb.on_projectile_deflected(pea.position)
	return true


static func tick_reflected_pea(pea: Node2D, row: int, delta: float, speed: float) -> bool:
	if not bool(pea.get_meta("secret_reflected", false)):
		return false
	pea.position.x += speed * 1.15 * delta
	var hit_map: Dictionary = pea.get_meta("reflect_hit_ids", {}) as Dictionary
	var tree := pea.get_tree()
	if tree != null:
		for zv in ZombieSpatialCache.get_near_rows(tree, row, 0):
			var z := zv as ZombieBase
			if z == null or not is_instance_valid(z) or not z.is_active:
				continue
			var zid := z.get_instance_id()
			if hit_map.has(zid):
				continue
			if absf(z.position.x - pea.position.x) <= 34.0:
				hit_map[zid] = true
				pea.set_meta("reflect_hit_ids", hit_map)
				var dmg := float(pea.get("damage"))
				z.take_damage(dmg, "normal", true)
				if bool(pea.get_meta("reflect_splash", false)):
					_splash_reflect(tree, row, pea.position, z, dmg * 0.5)
				var pleft := int(pea.get_meta("reflect_pierce", 0))
				if pleft <= 0:
					pea.queue_free()
					return true
				pea.set_meta("reflect_pierce", pleft - 1)
	if pea.position.x >= 1220.0:
		pea.queue_free()
	return true


static func _splash_reflect(tree: SceneTree, row: int, pos: Vector2, skip: Node, dmg: float) -> void:
	for zv in ZombieSpatialCache.get_near_rows(tree, row, 1):
		var z := zv as ZombieBase
		if z != null and is_instance_valid(z) and z.is_active and z != skip and z.position.distance_to(pos) <= 95.0:
			z.take_damage(dmg, "fume")


static func adjust_enemy_pea_damage(target: PlantBase, base_dmg: float, pea: Node) -> float:
	if target == null or not SecretSeedService.has_rule("mirror_lawn"):
		return base_dmg
	var d := base_dmg
	if target.plant_data != null and target.plant_data.plant_id in ["tall_nut", "pumpkin"]:
		d *= 0.55
	if pea != null and bool(pea.get_meta("umbrella_half_dmg", false)):
		d *= 0.50
	return d


static func spawn_twin_power_tiles(gm: Node) -> void:
	if gm == null or not SecretSeedService.has_rule("mirror_lawn"):
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var want := 4 if SecretSeedService.has_upgrade("mirror_clone_echo") else 2
	var cands: Array[Cell] = []
	for cell_v in grid.cells:
		var c := cell_v as Cell
		if c != null and c.terrain_type == TerrainRule.TerrainType.GRASS and not c.is_occupied and c.grid_pos.x >= 1 and c.grid_pos.x <= 5:
			cands.append(c)
	cands.shuffle()
	for i in range(mini(want, cands.size())):
		cands[i].set_terrain_type(TerrainRule.TerrainType.POWER_TILE)


static func get_imitater_cd_mult() -> float:
	return 0.75 if (SecretSeedService.has_rule("mirror_lawn") and SecretSeedService.has_upgrade("mirror_clone_echo")) else 1.0


static func on_zombie_died(gm: Node, zb: Node) -> Dictionary:
	if gm == null or zb == null or not SecretSeedService.has_rule("mirror_lawn"):
		return {}
	var zd := zb.get("zombie_data") as ZombieData
	if zd == null or not TEMP_DROPS.has(zd.zombie_id):
		return {}
	var cfg := TEMP_DROPS[zd.zombie_id] as Dictionary
	var chance := float(cfg["chance"]) + (0.06 if SecretSeedService.has_upgrade("mirror_temp_boost") else 0.0)
	if randf() > chance:
		return {}
	var star := mini(4, int(cfg["star"]) + (1 if SecretSeedService.has_upgrade("mirror_temp_boost") else 0))
	var card := {"kind": "temp_plant", "plant_id": str(cfg["pid"]), "star": star}
	var hud := gm.get("hud") as Node
	if hud != null:
		var tray := hud.get_node_or_null("SecretSeedBattleTray")
		if tray != null and tray.has_method("push_temp_card"):
			tray.call("push_temp_card", card)
	return card
