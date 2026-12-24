extends Node2D
class_name EndingBattleFX

## 结局终局专属战场机制控制器（挂载于 GameManager，空闲时关闭 _process）
## - 盘丝洞幽谷（Act 3 spider_egg）：千丝蛛网减速 + 火系/爆破邻接焚丝清除
## - 白骨岭荒冢（Act 3 bone_banner）：旗帜波自场上墓碑破土起尸（baiguling_skull）
## - 月夜终顶（Act 4 scorch_tile）：开局点燃 2 格余烬砖 + 旗帜波焚瓦余烬雨（保护伞可挡）

const WEB_CD_MULT := 1.28
const EMBER_WARN_SEC := 1.1
const EMBER_ZOMBIE_DMG := 95.0
const EMBER_PLANT_DMG := 55.0
const FIRE_CLEAR_IDS: Array[String] = ["torchwood", "jalapeno", "cherry_bomb"]

var game_manager: Node = null
var active_route_id: String = ""
var webbed_cells: Dictionary = {} # Vector2i -> true
var _pending_embers: Array[Dictionary] = [] # {cell: Vector2i, pos: Vector2, t: float}
var _ember_count_this_battle: int = 0
var _grave_rises_this_battle: int = 0


func _ready() -> void:
	z_index = 2
	add_to_group("ending_battle_fx")
	set_process(false)


func setup_for_battle(gm: Node, rd: Node) -> void:
	game_manager = gm
	webbed_cells.clear()
	_pending_embers.clear()
	_ember_count_this_battle = 0
	_grave_rises_this_battle = 0
	active_route_id = ""
	set_process(false)
	if gm == null or rd == null:
		queue_redraw()
		return
	var act_i := int(rd.get("current_act"))
	var ov := EndingRouteCatalog.resolve_act_override(act_i, {}, rd)
	active_route_id = str(ov.get("ending_route_id", ""))
	if active_route_id == "spider_egg":
		spawn_silk_webs(4)
		set_process(true)
	elif active_route_id == "scorch_tile":
		_scorch_initial_tiles(2)
	queue_redraw()


static func get_plant_cooldown_mult(plant: Node) -> float:
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
		return 1.0
	var fx := plant.get_tree().get_first_node_in_group("ending_battle_fx") as EndingBattleFX
	if fx == null or fx.webbed_cells.is_empty():
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	if not fx.webbed_cells.has(gp) or EndingBiomeRules.is_web_immune(plant, fx._grid()):
		return 1.0
	var pd := plant.get("plant_data") as PlantData
	if pd != null and (pd.plant_id in FIRE_CLEAR_IDS):
		fx.burn_webs_near(gp)
		return 1.0
	return 1.0 + (WEB_CD_MULT - 1.0) * ElementStatusHelper.control_duration_mult(plant)


static func on_ash_exploded(bomb: Node2D, mode: String, dmg_range: float) -> int:
	if bomb == null or not bomb.is_inside_tree():
		return 0
	var fx := bomb.get_tree().get_first_node_in_group("ending_battle_fx") as EndingBattleFX
	return EndingBiomeFxOps.on_ash_exploded(fx, bomb, mode, dmg_range) if fx != null else 0


static func burn_webs_in_row_ahead(plant: Node, gp: Vector2i) -> int:
	if plant == null or not plant.is_inside_tree():
		return 0
	var fx := plant.get_tree().get_first_node_in_group("ending_battle_fx") as EndingBattleFX
	return EndingBiomeFxOps.burn_webs_in_row_ahead(fx, fx._grid(), gp) if fx != null else 0


func on_plant_placed(plant: Node, gp: Vector2i) -> void:
	if (active_route_id != "spider_egg" and webbed_cells.is_empty()) or plant == null:
		return
	var pd := plant.get("plant_data") as PlantData
	if pd != null and (pd.plant_id in FIRE_CLEAR_IDS):
		burn_webs_near(gp)


func burn_webs_near(center: Vector2i) -> int:
	return EndingBiomeFxOps.burn_webs_near(self, _grid(), center)


func spawn_silk_webs(count: int) -> int:
	return EndingBiomeFxOps.spawn_silk_webs(self, _grid(), count)


func place_silk_web(gp: Vector2i) -> bool:
	if webbed_cells.has(gp):
		return false
	webbed_cells[gp] = true
	set_process(true)
	queue_redraw()
	return true


func on_major_wave_banner(is_final: bool) -> void:
	match active_route_id:
		"spider_egg":
			var n := spawn_silk_webs(2 if is_final else 1)
			if n > 0:
				_toast("千丝网降临 ×%d" % n, Color(0.84, 0.52, 1.0))
		"bone_banner":
			var raised := trigger_grave_eruption(2 if is_final else 1)
			if raised > 0:
				_toast("骷髅先锋钻出 ×%d" % raised, Color(0.45, 0.96, 1.0))
		"scorch_tile":
			var drops := queue_ember_shower(3 if is_final else 2)
			if drops > 0:
				_toast("焚瓦余烬坠落 ×%d" % drops, Color(1.0, 0.56, 0.22))


func trigger_grave_eruption(max_count: int) -> int:
	var grid := _grid()
	if grid == null or game_manager == null:
		return 0
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml else null
	var zid := ZombieNaturalPool.resolve_id("baiguling_skull")
	var path := "res://scenes/zombies/%s.tscn" % zid
	var zd := dr.call("get_zombie", zid) as ZombieData if dr else null
	var ps := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if zd == null or ps == null:
		return 0
	var graves: Array[Cell] = []
	for c_v in grid.cells:
		var c := c_v as Cell
		if c != null and c.terrain_type == TerrainRule.TerrainType.GRAVE:
			graves.append(c)
	if graves.is_empty():
		return 0
	graves.shuffle()
	var spawner := game_manager.get("zombie_spawner") as Node
	var spawned := 0
	for i in range(mini(max_count, graves.size())):
		var cell := graves[i]
		var zb := ps.instantiate() as ZombieBase
		zb.custom_hp_mult = float(spawner.get("hp_mult")) if spawner != null else 1.0
		zb.custom_speed_mult = float(spawner.get("speed_mult")) if spawner != null else 1.0
		zb.custom_dmg_mult = float(spawner.get("dmg_mult")) if spawner != null else 1.0
		zb.row = cell.grid_pos.y
		zb.position = grid.grid_to_world(cell.grid_pos.y, cell.grid_pos.x)
		zb.setup(zd)
		game_manager.add_child(zb)
		if spawner != null:
			spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
			spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
		if DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_ring_burst(self, zb.position, Color(0.36, 0.96, 0.98, 0.85), 54.0, 0.35)
		spawned += 1
		_grave_rises_this_battle += 1
	if spawned > 0:
		Sfx.play("grave_rumble", 0.05, -2.0)
	return spawned


func _scorch_initial_tiles(count: int) -> void:
	var grid := _grid()
	if grid == null:
		return
	var have := 0
	var cands: Array[Cell] = []
	for c_v in grid.cells:
		var c := c_v as Cell
		if c != null and c.terrain_type == TerrainRule.TerrainType.LAVA_TILE:
			have += 1
		elif c != null and c.grid_pos.x >= 4 and c.grid_pos.x <= 7 and c.terrain_type == TerrainRule.TerrainType.GRASS:
			cands.append(c)
	cands.shuffle()
	for i in range(mini(maxi(0, count - have), cands.size())):
		cands[i].set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)


func queue_ember_shower(count: int) -> int:
	var grid := _grid()
	if grid == null:
		return 0
	var cands: Array[Vector2i] = []
	for c_v in grid.cells:
		var c := c_v as Cell
		if c != null and c.grid_pos.x >= 1 and c.grid_pos.x <= 7:
			cands.append(c.grid_pos)
	cands.shuffle()
	var added := 0
	for i in range(mini(count, cands.size())):
		var k := cands[i]
		_pending_embers.append({"cell": k, "pos": grid.grid_to_world(k.y, k.x), "t": EMBER_WARN_SEC})
		added += 1
	if added > 0:
		set_process(true)
		queue_redraw()
	return added


var _spider_tick: float = 0.0

func _process(delta: float) -> void:
	var has_webs := not webbed_cells.is_empty()
	if has_webs:
		_spider_tick -= delta
		if _spider_tick <= 0.0:
			_spider_tick = 0.25
			EndingBiomeFxOps.refresh_spider_web_haste(self, _grid(), get_tree())
	if _pending_embers.is_empty():
		if active_route_id != "spider_egg" and not has_webs: set_process(false)
		return
	for i in range(_pending_embers.size() - 1, -1, -1):
		var em := _pending_embers[i]
		var t := float(em["t"]) - delta
		em["t"] = t
		if t <= 0.0:
			_pending_embers.remove_at(i)
			_detonate_ember(em["cell"] as Vector2i, em["pos"] as Vector2)
	if _pending_embers.is_empty() and active_route_id != "spider_egg" and webbed_cells.is_empty():
		set_process(false)
	queue_redraw()


func is_protected_by_umbrella(grid_pos: Vector2i) -> bool:
	var grid := _grid()
	if grid == null:
		return false
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := grid.get_cell(grid_pos.y + dy, grid_pos.x + dx)
			if c != null and c.current_plant != null and is_instance_valid(c.current_plant):
				var pd := c.current_plant.get("plant_data") as PlantData
				if pd != null and pd.plant_id == "umbrella_leaf":
					return true
	return false


func _detonate_ember(gp: Vector2i, pos: Vector2) -> void:
	_ember_count_this_battle += 1
	if is_protected_by_umbrella(gp):
		if DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_ring_burst(self, pos, Color(0.45, 0.96, 0.62, 0.9), 48.0, 0.25)
		return
	var grid := _grid()
	if grid != null:
		var c := grid.get_cell(gp.y, gp.x)
		if c != null and c.current_plant != null and is_instance_valid(c.current_plant) and bool(c.current_plant.get("is_active")):
			var pd := c.current_plant.get("plant_data") as PlantData
			if (pd == null or not (pd.plant_id in FIRE_CLEAR_IDS)) and not EndingBiomeRules.has_flower_pot_under(c.current_plant, grid):
				c.current_plant.call("take_damage", EMBER_PLANT_DMG, null)
	if get_tree() != null:
		for zv in get_tree().get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(pos) <= 72.0:
				z.call("take_damage", EMBER_ZOMBIE_DMG, "fire")
	if DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(self, pos, Color(1.0, 0.42, 0.14, 0.95), 72.0, 0.34)
		Sfx.play("boss_explosion", 0.08, -7.0)


func _draw() -> void:
	var grid := _grid()
	if grid != null and (active_route_id == "spider_egg" or not webbed_cells.is_empty()):
		for kv in webbed_cells:
			var vk := kv as Vector2i
			var c := grid.grid_to_world(vk.y, vk.x)
			draw_circle(c, 34.0, Color(0.56, 0.22, 0.78, 0.20))
			for a in range(6):
				var ang := float(a) * PI / 3.0
				draw_line(c, c + Vector2(cos(ang), sin(ang)) * 34.0, Color(0.92, 0.80, 1.0, 0.50), 1.4)
			draw_arc(c, 16.0, 0.0, TAU, 12, Color(0.94, 0.84, 1.0, 0.42), 1.2)
			draw_arc(c, 28.0, 0.0, TAU, 16, Color(0.86, 0.68, 0.98, 0.38), 1.2)
	for em in _pending_embers:
		var pos: Vector2 = em["pos"] as Vector2
		var prog := 1.0 - clampf(float(em["t"]) / EMBER_WARN_SEC, 0.0, 1.0)
		draw_circle(pos, 40.0 * prog, Color(1.0, 0.38, 0.10, 0.28))
		draw_arc(pos, 42.0, 0.0, TAU, 20, Color(1.0, 0.66, 0.20, 0.88), 2.5)


func _grid() -> GridManager:
	return game_manager.get("grid_manager") as GridManager if game_manager != null else null


func _toast(msg: String, col: Color) -> void:
	var hud_n := game_manager.get("hud") as Node if game_manager != null else null
	if hud_n != null and hud_n.has_method("show_toast"):
		hud_n.call("show_toast", msg, col)
