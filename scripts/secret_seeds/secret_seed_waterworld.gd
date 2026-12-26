extends RefCounted
class_name SecretSeedWaterworld

## 彩蛋⑤：疯狂水世界（WATERWORLD，零 Autoload 静态引用）
## 所有地图新增2条深水泳道、泳池升级为5条全水域；确定性预铺免费睡莲+专属睡莲槽(15☀/-40%CD)，
## 水生植物攻速+15%(强化+30%伤+20%)、全水出怪置换与Boss浮台、漂流瓶(限10/15个)与漂流商船事件。

const AQUATIC_PLANTS: Array[String] = ["lily_pad", "cattail", "sea_shroom"]
const AQUATIC_ZOMBIES_LIGHT: Array[String] = ["duck_tube", "canal_diver", "canal_sailor"]
const AQUATIC_ZOMBIES_MID: Array[String] = ["duck_cone", "dolphin_rider", "whirlpool_diver", "canal_harpooner"]
const AQUATIC_ZOMBIES_HEAVY: Array[String] = ["duck_bucket", "canal_lifeguard"]
const BOTTLE_CHANCE_BASE := 0.12
const BOTTLE_CHANCE_UPG := 0.20
const BOTTLE_CAP_BASE := 10
const BOTTLE_CAP_UPG := 15
const DRIFT_EVENT_ID := "waterworld_drift_merchant"
const BG_FLOODED_DAY := "res://assets/backgrounds/lawn_flooded_yard_day.jpg"
const BG_FLOODED_NIGHT := "res://assets/backgrounds/lawn_flooded_yard_night.jpg"
const BG_ROOF_WATERPARK_DAY := "res://assets/backgrounds/lawn_roof_waterpark_day.jpg"
const BG_ROOF_WATERPARK_NIGHT := "res://assets/backgrounds/lawn_roof_waterpark_night.jpg"

static var _wave_bottles: int = 0


static func reset_wave_counters() -> void:
	_wave_bottles = 0


static func on_run_start(rd: Node) -> void:
	if rd == null:
		return
	if rd.has_method("find_plant_slot") and int(rd.call("find_plant_slot", "lily_pad")) < 0:
		if rd.has_method("add_plant_card"):
			rd.call("add_plant_card", "lily_pad", 1, false)


static func is_full_pool_preset(preset: String) -> bool:
	return preset in ["pool", "pool_canal"]


static func apply_water_terrain(grid: GridManager, preset: String, _wave_mod: Dictionary) -> void:
	if grid == null or not SecretSeedService.has_rule("waterworld"):
		return
	var full := is_full_pool_preset(preset)
	grid.set_meta("waterworld_full_pool", full)
	var rows_to_flood: Array[int] = [1, 3]
	if full:
		rows_to_flood = [0, 1, 2, 3, 4]
	for r in rows_to_flood:
		for c in range(GridManager.COLS):
			var cell := grid.get_cell(r, c)
			if cell != null:
				cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	# 非泳池图确保陆地行不会意外残留墓碑压水
	if not full:
		for r in [0, 2, 4]:
			for c in range(GridManager.COLS):
				var cell := grid.get_cell(r, c)
				if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRAVE and c < 5:
					cell.set_terrain_type(TerrainRule.TerrainType.GRASS)


static func sync_waterworld_background(gm: Node) -> void:
	if gm == null or not SecretSeedService.has_rule("waterworld"):
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var bg := gm.get("background") as TextureRect
	if bg == null:
		return
	var cur_path := bg.texture.resource_path if bg.texture != null else ""
	var is_night := ("night" in cur_path)
	var target_path := ""
	if RoofLayoutHelper.is_roof_active(grid):
		grid.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
		target_path = BG_ROOF_WATERPARK_NIGHT if is_night else BG_ROOF_WATERPARK_DAY
	elif bool(grid.get_meta("waterworld_full_pool", false)):
		grid.set_meta(WaterUnitVisualHelper.WATERPARK_META, false)
		target_path = BG_FLOODED_NIGHT if is_night else BG_FLOODED_DAY
	else:
		grid.set_meta(WaterUnitVisualHelper.WATERPARK_META, false)
	if target_path != "" and ResourceLoader.exists(target_path):
		bg.texture = VisualAssets.get_texture(target_path)
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		RoofLayoutHelper.sync_grid_cells(grid)
	grid.notify_water_changed()


static func spawn_opening_lilies(gm: Node) -> int:
	if gm == null or not SecretSeedService.has_rule("waterworld"):
		return 0
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return 0
	var full := bool(grid.get_meta("waterworld_full_pool", false))
	var rows: Array[int] = [1, 3]
	if full:
		rows = [0, 1, 2, 3, 4]
	var cols: Array[int] = [0]
	if SecretSeedService.has_upgrade("water_lily_bloom"):
		cols = [0, 1]
	var placed := 0
	for r in rows:
		for c in cols:
			if grid.get_terrain_at(r, c) == TerrainRule.TerrainType.WATER:
				if place_free_lily(gm, r, c) != null:
					placed += 1
	return placed


static func place_free_lily(gm: Node, row: int, col: int) -> Node:
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return null
	var cell := grid.get_cell(row, col)
	if cell == null or cell.has_carrier():
		return null
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	var pd: PlantData = dr.call("get_plant", "lily_pad") as PlantData if dr != null else null
	var sc := load("res://scenes/plants/lily_pad.tscn") as PackedScene
	if pd == null or sc == null:
		return null
	var lily := sc.instantiate() as PlantBase
	lily.set_meta("secret_free_lily", true)
	lily.set_meta("free_event_plant", true)
	lily.grid_pos = Vector2i(col, row)
	lily.position = grid.grid_to_world(row, col)
	lily.setup(pd, 1, TerrainRule.TerrainType.WATER, 0)
	gm.add_child(lily)
	grid.place_plant(lily, row, col)
	return lily


static func tint_pool_cleaners(gm: Node) -> void:
	if gm == null or not SecretSeedService.has_rule("waterworld"):
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var is_wp := WaterUnitVisualHelper.is_waterpark_roof(grid)
	for ch in gm.get_children():
		if ch is LawnMower:
			var r := int(ch.get("row"))
			if is_wp:
				(ch as Node2D).position = WaterUnitVisualHelper.get_mower_pos(r)
			if grid.get_terrain_at(r, 0) == TerrainRule.TerrainType.WATER:
				SecretSeedVisuals.apply_pool_cleaner(ch)
				if is_wp:
					var sp := ch.get_node_or_null("AnimSprite") as Node2D
					if sp != null:
						sp.scale = Vector2(0.82, 0.82)


static func sanitize_spawn_entry(grid: Node, entry: Dictionary) -> Dictionary:
	if not SecretSeedService.has_rule("waterworld") or grid == null:
		return entry
	var full := bool(grid.get_meta("waterworld_full_pool", false))
	var zid := str(entry.get("id", "basic"))
	if bool(entry.get("boss", false)):
		var bcopy := entry.duplicate(true)
		bcopy["waterworld_boss_float"] = true
		return bcopy
	if not full or zid == "yeti_treasure" or zid == "flag":
		return entry
	if zid in AQUATIC_ZOMBIES_LIGHT or zid in AQUATIC_ZOMBIES_MID or zid in AQUATIC_ZOMBIES_HEAVY or zid == "balloon":
		return entry
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	var zd := dr.call("get_zombie", zid) as ZombieData if dr != null else null
	var tc := zd.threat_cost if zd != null else 10
	var pool: Array[String] = AQUATIC_ZOMBIES_LIGHT
	if tc >= 35:
		pool = AQUATIC_ZOMBIES_HEAVY
	elif tc >= 20:
		pool = AQUATIC_ZOMBIES_MID
	var out := entry.duplicate(true)
	out["id"] = pool[randi() % pool.size()]
	return out


static func get_aquatic_speed_mult(plant: Node) -> float:
	if plant == null or not SecretSeedService.has_rule("waterworld"):
		return 1.0
	var pd := plant.get("plant_data") as PlantData
	var m := 1.0
	if pd != null and pd.plant_id in AQUATIC_PLANTS:
		m *= 1.30 if SecretSeedService.has_upgrade("water_aquatic_surge") else 1.15
	if SecretSeedService.has_upgrade("water_lily_bloom") and plant.is_inside_tree():
		var grid := plant.get_tree().get_first_node_in_group("grid_manager") as GridManager
		if grid != null and plant.get("grid_pos") is Vector2i:
			var gp := plant.get("grid_pos") as Vector2i
			var c := grid.get_cell(gp.y, gp.x)
			if c != null and c.has_carrier() and pd != null and pd.plant_id != "lily_pad":
				m *= 1.12
	return m


static func get_aquatic_damage_mult(plant: Node) -> float:
	if plant == null or not SecretSeedService.has_rule("waterworld") or not SecretSeedService.has_upgrade("water_aquatic_surge"):
		return 1.0
	var pd := plant.get("plant_data") as PlantData
	return 1.20 if (pd != null and pd.plant_id in AQUATIC_PLANTS) else 1.0


static func get_lily_cost() -> int:
	return 15


static func get_lily_cd_mult() -> float:
	return 0.60 if SecretSeedService.has_rule("waterworld") else 1.0


static func on_zombie_died(gm: Node, zb: Node) -> Dictionary:
	if gm == null or zb == null or not SecretSeedService.has_rule("waterworld"):
		return {}
	var cap := BOTTLE_CAP_UPG if SecretSeedService.has_upgrade("water_drift_treasure") else BOTTLE_CAP_BASE
	if _wave_bottles >= cap:
		return {}
	var grid := gm.get("grid_manager") as GridManager
	if grid == null or not (zb is Node2D):
		return {}
	var col := RoofLayoutHelper.world_col(grid, (zb as Node2D).position.x)
	var row := int(zb.get("row"))
	if grid.get_terrain_at(row, clampi(col, 0, GridManager.COLS - 1)) != TerrainRule.TerrainType.WATER:
		return {}
	var chance := BOTTLE_CHANCE_UPG if SecretSeedService.has_upgrade("water_drift_treasure") else BOTTLE_CHANCE_BASE
	if randf() > chance:
		return {}
	_wave_bottles += 1
	var roll := randf()
	var zpos := (zb as Node2D).position
	if roll < 0.45:
		var ml := Engine.get_main_loop() as SceneTree
		var eb := ml.root.get_node_or_null("EventBus") if ml != null else null
		if eb != null:
			eb.emit_signal("sun_collected", 25)
		SecretSeedVisuals.spawn_drift_bottle(gm, zpos, "+25☀")
		return {"reward": "sun", "amount": 25}
	elif roll < 0.80:
		var ml2 := Engine.get_main_loop() as SceneTree
		var rd := ml2.root.get_node_or_null("RunData") if ml2 != null else null
		if rd != null and rd.has_method("add_gold"):
			rd.call("add_gold", 4)
		SecretSeedVisuals.spawn_drift_bottle(gm, zpos, "+4G")
		return {"reward": "gold", "amount": 4}
	else:
		var hud := gm.get("hud") as Node
		if hud != null:
			var tray := hud.get_node_or_null("SecretSeedBattleTray")
			if tray != null and tray.has_method("push_temp_card"):
				tray.call("push_temp_card", {"kind": "temp_plant", "plant_id": "lily_pad", "star": 1})
		SecretSeedVisuals.spawn_drift_bottle(gm, zpos, "+1 睡莲")
		return {"reward": "lily", "amount": 1}


static func get_drift_merchant_event() -> Dictionary:
	return {
		"id": DRIFT_EVENT_ID,
		"title": "漂流商船",
		"icon": "res://assets/plants/lily_pad/icon.png",
		"teaser": "一艘挂满泳圈与睡莲叶的小船漂进后院运河！",
		"desc": "商船掌柜拍着鸭子救生圈喊道：“水世界特供，上船挑一样！”",
		"choices": [
			{"label": "免费扩建睡莲苗床", "effect_desc": "获得 1 张睡莲并令睡莲 +1 阶", "effect_type": "grant_cards", "cards": [{"plant_id": "lily_pad", "star": 2}]},
			{"label": "打捞漂流财宝箱", "effect_desc": "立即获得 +50 金币", "effect_type": "add_gold", "amount": 50},
			{"label": "水上水兵补给", "effect_desc": "免费获得 1 张 2 阶水兵菇", "effect_type": "grant_cards", "cards": [{"plant_id": "sea_shroom", "star": 2}]},
			{"label": "修满全部泳池清洁船", "effect_desc": "修复所有受损清洁船并恢复 1 点生命", "effect_type": "waterworld_repair_all"},
		],
	}
