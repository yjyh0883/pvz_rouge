extends RefCounted
class_name BiomeWeatherHelper

## 三大主题专属天气运行时（悬丝毒瘴 / 蚀骨阴风 / 烟雨桂岚；零 Autoload 静态引用）

const SILK_BIND_INTERVAL := 6.0
const SILK_BIND_DUR := 4.0
const SILK_BURNOUT_MS := 6000
const SILK_BLAST_RADIUS := 110.0
const SILK_BLAST_DMG := 75.0
const SILK_BURN_DPS := 20.0
const GALE_TICK_SEC := 2.0
const GALE_HP_RATIO := 0.024

var silk_binds: Dictionary = {}
var silk_burnout_until: Dictionary = {}
var _bind_timer: float = 3.0
var _gale_timer: float = GALE_TICK_SEC
var _bone_heal_timer: float = 3.0
var _mist_heal_timer: float = 1.0
var _particles: Array[Dictionary] = []
var _petal_tex: Texture2D = null
var _petal_loaded: bool = false

func reset() -> void:
	silk_binds.clear(); silk_burnout_until.clear(); _particles.clear()
	_bind_timer = 3.0; _gale_timer = GALE_TICK_SEC; _bone_heal_timer = 3.0; _mist_heal_timer = 1.0

func tick(rt: Node2D, grid: GridManager, primary: String, delta: float) -> void:
	_tick_particles(primary, delta)
	if primary != "silk_miasma" and not silk_binds.is_empty(): silk_binds.clear()
	match primary:
		"silk_miasma":
			for k_v in silk_binds.keys():
				var k := k_v as Vector2i; var d := silk_binds[k] as Dictionary
				d["rem"] = float(d["rem"]) - delta
				if float(d["rem"]) <= 0.0: silk_binds.erase(k)
			_bind_timer -= delta
			if _bind_timer <= 0.0 and grid != null: _bind_timer = SILK_BIND_INTERVAL; spawn_silk_binds(grid, randi_range(2, 3))
		"bone_gale":
			_gale_timer -= delta
			if _gale_timer <= 0.0: _gale_timer = GALE_TICK_SEC; apply_bone_gale_tick(grid)
			_bone_heal_timer -= delta
			if _bone_heal_timer <= 0.0: _bone_heal_timer = 3.0; _heal_baiguling_armor(rt.get_tree())
		"osmanthus_mist":
			_mist_heal_timer -= delta
			if _mist_heal_timer <= 0.0: _mist_heal_timer = 1.0; _heal_mist_plants(grid)

func spawn_silk_binds(grid: GridManager, count: int) -> int:
	if grid == null: return 0
	var now_ms := BattleClock.now_ms(); var cands: Array[Vector2i] = []
	for pv in grid.get_all_plants():
		var p := pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd := p.get("plant_data") as PlantData
		if pd == null or BiomeEnvCatalog.plant_has_tag(pd, "flame"): continue
		var gp: Vector2i = p.get("grid_pos") as Vector2i
		if silk_binds.has(gp) or now_ms < int(silk_burnout_until.get(gp, 0)) or _has_plant_in_range(grid, gp, "torchwood", 1): continue
		cands.append(gp)
	cands.shuffle()
	var added := 0
	for i in range(mini(count, cands.size())):
		var gp := cands[i]
		var dur := SILK_BIND_DUR * (0.5 if _has_plant_in_range(grid, gp, "plantern", 1) else 1.0)
		silk_binds[gp] = {"rem": dur, "max_dur": dur}; added += 1
	return added

func is_cell_bound(gp: Vector2i) -> bool: return silk_binds.has(gp)

func try_ignite_cell(rt: Node2D, grid: GridManager, gp: Vector2i) -> bool:
	if not silk_binds.has(gp): return false
	silk_binds.erase(gp); silk_burnout_until[gp] = BattleClock.now_ms() + SILK_BURNOUT_MS
	if grid == null or rt == null: return true
	var wpos := grid.grid_to_world(gp.y, gp.x); var tree := rt.get_tree()
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(wpos) <= SILK_BLAST_RADIUS:
				z.call("take_damage", SILK_BLAST_DMG, "fire")
				if is_instance_valid(z) and bool(z.get("is_active")):
					z.set_meta("element_scorch_damage", SILK_BURN_DPS); z.set_meta("element_scorch_ticks", 3)
					if not z.has_meta("element_scorch_next"): z.set_meta("element_scorch_next", BattleClock.now_ms() + 1000)
	if rt.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(rt.get_parent(), wpos, Color(1.0, 0.52, 0.16, 0.85), 68.0, 0.30)
		FeedbackFX.spawn_floating_text(rt.get_parent(), wpos + Vector2(0.0, -34.0), "燃丝爆燃!", Color(1.0, 0.64, 0.22), 14)
	return true

func on_projectile_step(rt: Node2D, proj: Node2D, seg_start: Vector2) -> int:
	if silk_binds.is_empty() or proj == null or rt == null: return 0
	var is_fire := (str(proj.get("damage_type_override")) in ["burn", "fire"]) or bool(proj.get_meta("element_scorched", false))
	var grid := rt.get_tree().get_first_node_in_group("grid_manager") as GridManager if is_fire else null
	if grid == null: return 0
	var prow := int(proj.get("row")); var x0 := minf(seg_start.x, proj.position.x) - 18.0; var x1 := maxf(seg_start.x, proj.position.x) + 18.0
	var ignited := 0
	for k_v in silk_binds.keys():
		var gp := k_v as Vector2i
		if gp.y == prow:
			var cx := grid.grid_to_world(gp.y, gp.x).x
			if cx >= x0 and cx <= x1 and try_ignite_cell(rt, grid, gp): ignited += 1
	return ignited

func on_ash_exploded(rt: Node2D, bomb: Node2D, mode: String, dmg_range: float) -> int:
	if mode == "global_freeze" or silk_binds.is_empty() or rt == null or bomb == null: return 0
	var grid := rt.get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null: return 0
	var gp_b: Vector2i = bomb.get("grid_pos") as Vector2i; var cleared := 0
	for k_v in silk_binds.keys():
		var gp := k_v as Vector2i
		var hit := (gp.y == gp_b.y) if mode == "row_flame" else (grid.grid_to_world(gp.y, gp.x).distance_to(bomb.position) <= dmg_range + 24.0)
		if hit and try_ignite_cell(rt, grid, gp): cleared += 1
	return cleared

func on_blover_gust(rt: Node2D) -> void:
	silk_binds.clear()
	var env := rt.get_tree().get_first_node_in_group("environment_controller") if (rt != null and rt.get_tree() != null) else null
	if env != null and str(env.get("current_primary")) == "silk_miasma" and env.has_method("shorten_phase_timer"):
		env.call("shorten_phase_timer", 0.5)

func find_wind_victim(grid: GridManager, row: int) -> Node:
	if grid == null: return null
	for col in range(GridManager.COLS - 1, -1, -1):
		var cell := grid.get_cell(row, col)
		if cell == null: continue
		var sh := cell.shell_plant as Node
		if sh != null and is_instance_valid(sh) and bool(sh.get("is_active")): return sh
		var cur := cell.current_plant as Node
		if cur != null and is_instance_valid(cur) and bool(cur.get("is_active")) and not BiomeEnvCatalog.is_ground_hugger(cur): return cur
	return null

func apply_bone_gale_tick(grid: GridManager) -> int:
	if grid == null: return 0
	var hits := 0
	for r in range(GridManager.ROWS):
		var victim := find_wind_victim(grid, r)
		if victim == null: continue
		var pd := victim.get("plant_data") as PlantData
		if pd != null and (pd.plant_id in ["flower_pot", "lily_pad"]): continue
		var gp: Vector2i = victim.get("grid_pos") as Vector2i
		var sheltered := (str(victim.get("carrier_id")) == "flower_pot") or _has_plant_in_range(grid, gp, "torchwood", 1)
		if victim.has_method("take_biome_wind_damage"):
			victim.call("take_biome_wind_damage", float(victim.get("max_effective_health")) * GALE_HP_RATIO * (0.5 if sheltered else 1.0))
			hits += 1
	return hits

func _heal_baiguling_armor(tree: SceneTree) -> void:
	if tree == null: return
	for zv in tree.get_nodes_in_group("zombies"):
		var z := zv as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active or z.zombie_data == null or not ("baiguling" in z.zombie_data.theme_tags): continue
		var max_a := z.zombie_data.armor_health * z.custom_hp_mult
		if max_a > 0.0 and z.current_armor_health > 0.0 and z.current_armor_health < max_a:
			z.current_armor_health = minf(max_a, z.current_armor_health + (max_a - z.current_armor_health) * 0.06); z._update_health_bar()

func _heal_mist_plants(grid: GridManager) -> void:
	if grid == null: return
	for pv in grid.get_all_plants():
		var p := pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")) or not p.has_method("heal_eco"): continue
		var pd := p.get("plant_data") as PlantData
		if pd != null and (BiomeEnvCatalog.plant_has_tag(pd, "lobbed") or BiomeEnvCatalog.plant_has_tag(pd, "solar") or BiomeEnvCatalog.plant_has_tag(pd, "hardy")):
			p.call("heal_eco", float(p.get("max_effective_health")) * 0.015)

static func _has_plant_in_range(grid: GridManager, center: Vector2i, pid: String, rad: int) -> bool:
	for pv in grid.get_all_plants():
		var p := pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd := p.get("plant_data") as PlantData
		if pd != null and pd.plant_id == pid:
			var gp: Vector2i = p.get("grid_pos") as Vector2i
			if absi(gp.x - center.x) <= rad and absi(gp.y - center.y) <= rad: return true
	return false

func _tick_particles(primary: String, delta: float) -> void:
	if not BiomeEnvCatalog.is_biome_weather(primary): _particles.clear(); return
	var target_n := 48 if primary == "osmanthus_mist" else 38
	if _particles.size() < target_n:
		while _particles.size() < target_n:
			_particles.append({"pos": Vector2(randf_range(-340.0, 1860.0), randf_range(40.0, 820.0)), "spd": randf_range(42.0, 108.0), "phase": randf_range(0.0, TAU)})
	for pt in _particles:
		var pos := pt["pos"] as Vector2; var spd := float(pt["spd"])
		if primary == "bone_gale":
			pos.x -= spd * 4.0 * delta
			if pos.x < -360.0: pos = Vector2(randf_range(1600.0, 1900.0), randf_range(60.0, 810.0))
		elif primary == "osmanthus_mist":
			pos += Vector2(-spd * 0.85 * delta, spd * 0.60 * delta)
			if pos.y > 830.0 or pos.x < -360.0: pos = Vector2(randf_range(-80.0, 1880.0), randf_range(20.0, 90.0))
		else:
			pt["phase"] = float(pt["phase"]) + delta * 1.5
			pos += Vector2(sin(float(pt["phase"])) * 18.0 * delta, spd * 0.38 * delta)
			if pos.y > 820.0: pos = Vector2(randf_range(-320.0, 1840.0), randf_range(30.0, 95.0))
		pt["pos"] = pos

func draw_fx(canvas: CanvasItem, grid: GridManager, primary: String) -> void:
	if not BiomeEnvCatalog.is_biome_weather(primary): return
	if not _petal_loaded:
		_petal_loaded = true
		if ResourceLoader.exists("res://assets/weather/petal_flake.png"):
			_petal_tex = load("res://assets/weather/petal_flake.png") as Texture2D
	if primary == "silk_miasma":
		for i in range(9):
			var tx := -80.0 + float(i) * 195.0
			canvas.draw_line(Vector2(tx, 20.0), Vector2(tx + 12.0, 190.0 + float((i * 23) % 55)), Color(0.62, 0.98, 0.66, 0.48), 2.2)
		for pt in _particles: canvas.draw_circle(pt["pos"] as Vector2, 4.2, Color(0.68, 1.0, 0.58, 0.52))
		if grid != null:
			for k_v in silk_binds:
				var gp := k_v as Vector2i; var wp := grid.grid_to_world(gp.y, gp.x)
				canvas.draw_arc(wp, 32.0, 0.0, TAU, 18, Color(0.68, 1.0, 0.62, 0.62), 2.8)
				canvas.draw_line(wp + Vector2(-24, -18), wp + Vector2(24, 18), Color(0.76, 1.0, 0.72, 0.54), 2.2)
	elif primary == "bone_gale":
		for pt in _particles:
			var p := pt["pos"] as Vector2
			canvas.draw_line(p, p + Vector2(96.0, 4.0), Color(0.46, 0.98, 0.74, 0.54), 2.6)
	elif primary == "osmanthus_mist":
		for pt in _particles:
			var p := pt["pos"] as Vector2
			if _petal_tex != null:
				canvas.draw_texture_rect(_petal_tex, Rect2(p - Vector2(9.0, 9.0), Vector2(18.0, 18.0)), false, Color(1.0, 0.90, 0.46, 0.72))
			else:
				canvas.draw_circle(p, 4.6, Color(1.0, 0.86, 0.36, 0.64))
