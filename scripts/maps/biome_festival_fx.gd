extends RefCounted
class_name BiomeFestivalFx

## 节日战场绘制、爆竹结算与魂火牵引/吞噬辅助（配合 BiomeFestivalHelper，严守 <=300 行）

const CRACKER_RADIUS_PX := 80.0
const CRACKER_WARN_SEC := 1.5
const MAX_RED_PACKET_GOLD := 40
const SOUL_ABSORB_PX := 200.0


static func draw_festival(canvas: CanvasItem, grid: GridManager, f: BiomeFestivalHelper) -> void:
	if f.festival_id == "silk_loom" and grid != null and not f.loom_rows.is_empty():
		var col := Color(0.95, 0.78, 1.0, 0.65 if f.is_active else 0.25)
		for r in f.loom_rows:
			var y := grid.grid_to_world(r, 0).y
			if f.is_active: canvas.draw_line(Vector2(150.0, y), Vector2(1070.0, y), col, 3.0)
			else: canvas.draw_dashed_line(Vector2(150.0, y), Vector2(1070.0, y), col, 2.0, 10.0)
	elif f.festival_id == "soul_lantern":
		for s in f.souls:
			var p := s["pos"] as Vector2
			canvas.draw_circle(p, 16.0, Color(0.32, 0.90, 1.0, 0.24))
			canvas.draw_circle(p, 8.0, Color(0.70, 0.98, 1.0, 0.85))
	elif f.festival_id == "firecracker_fest":
		for c in f.crackers:
			var p := c["pos"] as Vector2
			var prog := 1.0 - clampf(float(c["t"]) / CRACKER_WARN_SEC, 0.0, 1.0)
			canvas.draw_circle(p, CRACKER_RADIUS_PX * prog, Color(1.0, 0.28, 0.16, 0.20))
			canvas.draw_arc(p, CRACKER_RADIUS_PX, 0.0, TAU, 24, Color(1.0, 0.76, 0.24, 0.82), 2.5)


static func queue_cracker_volley(f: BiomeFestivalHelper, rt: Node2D, grid: GridManager) -> int:
	if grid == null: return 0
	var tree := rt.get_tree() if rt != null else null
	var z_cells: Array[Dictionary] = []
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z := zv as ZombieBase
			if z != null and is_instance_valid(z) and z.is_active and z.position.x >= GridManager.GRID_START_X + 4.0 * GridManager.CELL_SIZE.x:
				var gp := grid.world_to_grid(z.position + Vector2(-50.0, 0.0))
				gp.x = clampi(gp.x, 4, 8); gp.y = clampi(gp.y, 0, 4)
				z_cells.append({"cell": gp, "pos": Vector2(clampf(z.position.x - 50.0, 480.0, 1080.0), z.position.y)})
	z_cells.shuffle()
	var chosen: Array[Dictionary] = []
	for i in range(mini(2, z_cells.size())): chosen.append(z_cells[i])
	while chosen.size() < 3:
		var r := randi_range(0, 4); var col := randi_range(4, 8)
		chosen.append({"cell": Vector2i(col, r), "pos": grid.grid_to_world(r, col)})
	for d in chosen: f.crackers.append({"cell": d["cell"], "pos": d["pos"], "t": CRACKER_WARN_SEC})
	grant_red_packets(f, rt, grid)
	return chosen.size()


static func grant_red_packets(f: BiomeFestivalHelper, rt: Node2D, grid: GridManager) -> void:
	var solars: Array[Node2D] = []
	for pv in grid.get_all_plants():
		var p := pv as Node2D
		if p != null and is_instance_valid(p) and bool(p.get("is_active")) and BiomeEnvCatalog.plant_has_tag(p.get("plant_data"), "solar"):
			solars.append(p)
	solars.shuffle()
	var tree := rt.get_tree() if rt != null else null
	var eb := tree.root.get_node_or_null("EventBus") if tree != null else null
	var rd := tree.root.get_node_or_null("RunData") if tree != null else null
	for i in range(mini(3, solars.size())):
		if eb != null: eb.emit_signal("sun_collected", 25)
		if f.red_packet_gold < MAX_RED_PACKET_GOLD and randf() < 0.35:
			var amt := mini(10, MAX_RED_PACKET_GOLD - f.red_packet_gold)
			f.red_packet_gold += amt
			if rd != null and rd.has_method("add_gold"): rd.call("add_gold", amt)
			if rt != null and rt.get_parent() != null and DisplayServer.get_name() != "headless":
				FeedbackFX.spawn_floating_text(rt.get_parent(), solars[i].position + Vector2(0, -32), "+%dG红包" % amt, Color(1.0, 0.84, 0.24), 13)


static func detonate_cracker(rt: Node2D, grid: GridManager, gp: Vector2i, pos: Vector2) -> void:
	var tree := rt.get_tree() if rt != null else null
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z := zv as ZombieBase
			if z == null or not is_instance_valid(z) or not z.is_active: continue
			if z.position.distance_to(pos) <= CRACKER_RADIUS_PX:
				z.take_damage(randf_range(95.0, 120.0) * (0.5 if z.is_boss else 1.0), "explosion")
				if is_instance_valid(z) and z.is_active:
					z.apply_wind_pushback(70.0, 0.0); z.apply_stun(1.2, "firecracker")
					if z.zombie_data != null and z.zombie_data.trait_id == "stilt_walker" and randf() < 0.55:
						ZombieAcrobatTraits.break_stilts_external(z, "爆竹断跷!")
	if grid != null:
		var until_ms := BattleClock.now_ms() + 1200
		for pv in grid.get_all_plants():
			var p := pv as Node
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")) or BiomeEnvCatalog.is_defender_plant(p): continue
			var pgp: Vector2i = p.get("grid_pos") as Vector2i
			if absi(pgp.x - gp.x) <= 1 and absi(pgp.y - gp.y) <= 1:
				var cell := grid.get_cell(pgp.y, pgp.x)
				var sheltered := (EcoAuraHelper.find_covering_umbrella(grid, pgp.y, pgp.x) != null) or (cell != null and cell.shell_plant != null and is_instance_valid(cell.shell_plant))
				if not sheltered: p.set_meta("_fc_startle_until", until_ms)
	if rt != null and rt.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(rt.get_parent(), pos, Color(1.0, 0.36, 0.20, 0.88), CRACKER_RADIUS_PX, 0.30)


static func consume_soul_by_zombie(tree: SceneTree, pos: Vector2) -> void:
	if tree == null: return
	var best: ZombieBase = null; var best_d := SOUL_ABSORB_PX
	for zv in tree.get_nodes_in_group("zombies"):
		var z := zv as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active: continue
		var d := z.position.distance_to(pos)
		if d <= best_d: best_d = d; best = z
	if best == null: return
	var max_hp := best.zombie_data.max_health * best.custom_hp_mult if best.zombie_data != null else best.current_health
	best.current_health = minf(max_hp, best.current_health + max_hp * (0.03 if best.is_boss else 0.15))
	best.set_meta("_soul_frenzy_until", BattleClock.now_ms() + 6000); best._update_health_bar()


static func pull_soul_by_bone_leader(f: BiomeFestivalHelper, tree: SceneTree) -> void:
	if f.souls.is_empty(): return
	var has_leader := false; var target_pos := Vector2.ZERO
	for zv in tree.get_nodes_in_group("zombies"):
		var z := zv as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active or z.zombie_data == null: continue
		if z.zombie_data.zombie_id in ["baiguling_banner", "baiguling_lord"]: has_leader = true
		if "baiguling" in z.zombie_data.theme_tags and (target_pos == Vector2.ZERO or z.position.x < target_pos.x):
			target_pos = z.position
	if has_leader and target_pos != Vector2.ZERO:
		f.souls[0]["pos"] = (f.souls[0]["pos"] as Vector2).lerp(target_pos, 0.55)
