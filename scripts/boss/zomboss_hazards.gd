extends RefCounted
class_name ZombossHazards

## 僵王博士战场灾害执行器（压毁格子 / 房车投掷 / 巨足踩踏 / 投放僵尸 / 蹦极空降）
## 零 Autoload 静态引用（通过 SceneTree.root.get_node_or_null 动态访问单例）

const MAX_ALIVE_SUMMONS := 14

class _RvDropNode extends Node2D:
	var grid: GridManager = null
	var cells: Array[Vector2i] = []
	var boss_ref: WeakRef = null
	var start_pos: Vector2 = Vector2.ZERO
	var target_pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	var fall_dur: float = 0.55
	var fade_dur: float = 1.15
	var impacted: bool = false
	var rv_sprite: Sprite2D = null

	func _ready() -> void:
		z_index = 9
		rv_sprite = Sprite2D.new()
		rv_sprite.texture = ZombossReanimPlayer.load_part_texture("zombie_boss_rv")
		rv_sprite.scale = Vector2(1.22, 1.22)
		var wheel_tex := ZombossReanimPlayer.load_part_texture("zombie_boss_rvwheel")
		for wx: float in [-90.0, 58.0]:
			var w := Sprite2D.new(); w.texture = wheel_tex; w.position = Vector2(wx, 56.0); rv_sprite.add_child(w)
		add_child(rv_sprite)
		position = start_pos

	func _process(delta: float) -> void:
		elapsed += delta
		if not impacted:
			var t := clampf(elapsed / maxf(0.05, fall_dur), 0.0, 1.0)
			position = start_pos.lerp(target_pos, t) + Vector2(0.0, -sin(t * PI) * 140.0)
			rotation = lerpf(-0.35, 0.06, t)
			if get_parent() != null: ZombossAttackFXEmitters.set_rv_shadow(get_parent(), target_pos, t)
			if t >= 1.0: resolve_impact()
		else:
			var ft := (elapsed - fall_dur) / maxf(0.05, fade_dur)
			modulate.a = clampf(1.0 - ft, 0.0, 1.0)
			if ft >= 1.0: queue_free()

	func resolve_impact() -> void:
		if impacted: return
		impacted = true; position = target_pos; rotation = 0.04
		var cracked := ZombossReanimPlayer.load_part_texture("zombie_boss_rv2")
		if rv_sprite != null and cracked != null: rv_sprite.texture = cracked
		var boss_obj: Object = boss_ref.get_ref() if boss_ref != null else null
		var zb := boss_obj as Node if (boss_obj != null and is_instance_valid(boss_obj)) else null
		ZombossHazards.resolve_rv_cells_impact(get_parent(), grid, cells, target_pos, zb)

class _BungeeDropNode extends Node2D:
	var grid: GridManager = null
	var cell_pos: Vector2i = Vector2i(4, 2)
	var zombie_id: String = "cone"
	var boss_ref: WeakRef = null
	var elapsed: float = 0.0
	var drop_dur: float = 1.05
	var resolved: bool = false
	var target_sprite: Sprite2D = null
	var cord_sprite: Sprite2D = null

	func _ready() -> void:
		z_index = 8
		target_sprite = Sprite2D.new()
		target_sprite.texture = ZombossReanimPlayer.load_part_texture("bungee_target")
		target_sprite.scale = Vector2(0.95, 0.95)
		add_child(target_sprite)
		cord_sprite = Sprite2D.new()
		cord_sprite.texture = ZombossReanimPlayer.load_part_texture("bungee_cord")
		cord_sprite.position = Vector2(0.0, -480.0)
		cord_sprite.scale = Vector2(0.95, 1.35)
		add_child(cord_sprite)

	func _process(delta: float) -> void:
		if resolved:
			return
		elapsed += delta
		var t := clampf(elapsed / maxf(0.05, drop_dur), 0.0, 1.0)
		if cord_sprite != null:
			cord_sprite.position.y = lerpf(-480.0, -24.0, t)
		if target_sprite != null:
			var pulse := 0.92 + sin(elapsed * 12.0) * 0.10
			target_sprite.scale = Vector2(pulse, pulse)
		if t >= 1.0:
			resolve_drop()

	func resolve_drop() -> void:
		if resolved:
			return
		resolved = true
		var parent := get_parent()
		var umb := UmbrellaLeaf.find_protector_for_cell(get_tree(), cell_pos) if get_tree() != null else null
		if umb != null:
			umb.on_hail_intercepted(position)
			if DisplayServer.get_name() != "headless" and parent != null:
				BossCinematicDirector.on_counter_parry(parent, position, cell_pos, "伞盾弹飞蹦极!")
		else:
			var boss_obj: Object = boss_ref.get_ref() if boss_ref != null else null
			var zb := boss_obj as ZombieBase if (boss_obj != null and is_instance_valid(boss_obj)) else null
			if zb != null and grid != null:
				ZombossHazards._instantiate_minion_at(zb, zombie_id, cell_pos.y, position.x)
		queue_free()

static func cancel_for(boss: ZombieBase) -> void:
	if boss == null or boss.get_parent() == null: return
	for child: Node in boss.get_parent().get_children():
		if child is _RvDropNode or child is _BungeeDropNode:
			var ref: WeakRef = child.boss_ref
			if ref != null and ref.get_ref() == boss:
				child.set_process(false); child.queue_free()
				if child is _RvDropNode: ZombossAttackFXEmitters.clear_rv_shadow(boss.get_parent())

static func crush_cell(grid: GridManager, row: int, col: int, attacker: Node, _cause: String = "crush") -> bool:
	if grid == null:
		return false
	var cell := grid.get_cell(row, col)
	if cell == null:
		return false
	var crushed := false
	for pair: Array in [[cell.shell_plant, "shell"], [cell.current_plant, "main"], [cell.carrier_plant, "carrier"]]:
		var p := pair[0] as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		crushed = true; p.call("take_damage", 99999.0, attacker)
		if is_instance_valid(p) and bool(p.get("is_active")):
			p.set("is_active", false)
			if str(pair[1]) == "shell": cell.remove_shell()
			elif str(pair[1]) == "carrier": cell.remove_carrier()
			else: grid.remove_plant(row, col, p)
			p.queue_free()
	return crushed

static func pick_rv_target_cells(grid: GridManager) -> Array[Vector2i]:
	var best_cells: Array[Vector2i] = []
	var best_score := -1
	if grid != null:
		for r0: int in range(GridManager.ROWS - 1):
			for c0: int in range(1, GridManager.COLS - 3):
				var score := 0
				var block: Array[Vector2i] = []
				for dr: int in range(2):
					for dc: int in range(3):
						var gp := Vector2i(c0 + dc, r0 + dr)
						block.append(gp)
						var c := grid.get_cell(gp.y, gp.x)
						if c != null and (c.is_occupied or c.has_shell() or c.has_carrier()):
							score += 1
				if score > best_score:
					best_score = score
					best_cells = block
	if best_cells.is_empty():
		for dr: int in range(2):
			for dc: int in range(3):
				best_cells.append(Vector2i(3 + dc, 1 + dr))
	return best_cells

static func compute_cells_center(grid: GridManager, cells: Array[Vector2i]) -> Vector2:
	if cells.is_empty(): return Vector2(640.0, 360.0)
	var sum_p := Vector2.ZERO
	for gp: Vector2i in cells:
		sum_p += grid.grid_to_world(gp.y, gp.x) if grid != null else Vector2(640.0, 360.0)
	return sum_p / float(cells.size())

static func resolve_rv_cells_impact(parent: Node, grid: GridManager, cells: Array[Vector2i], center: Vector2, zb: Node) -> int:
	var blocked := 0; var crushed := 0
	var tree := parent.get_tree() if parent != null else null
	for gpos: Vector2i in cells:
		var wpos := grid.grid_to_world(gpos.y, gpos.x) if grid != null else center
		var umb := UmbrellaLeaf.find_protector_for_cell(tree, gpos) if tree != null else null
		if umb != null:
			blocked += 1; umb.on_hail_intercepted(wpos)
			if DisplayServer.get_name() != "headless" and parent != null:
				BossCinematicDirector.on_counter_parry(parent, wpos, gpos, "伞盾挡车!")
			continue
		if grid != null and crush_cell(grid, gpos.y, gpos.x, zb, "rv"):
			crushed += 1
	Sfx.play("boss_boulder", 0.04, 0.0); Sfx.play("zomboni_crush", 0.04, 0.0)
	if parent != null:
		ZombossAttackFXEmitters.spawn_rv_impact(parent, center, cells, grid, (not cells.is_empty()) and blocked >= cells.size())
		if DisplayServer.get_name() != "headless":
			FeedbackFX.shake_node(parent as Node2D, 11.0, 0.32)
			var gfx := BossGroundFXLayer.ensure(parent)
			if gfx != null: gfx.spawn_crack(center + Vector2(0.0, 14.0), 1.3, "radial")
	return crushed

static func spawn_rv_drop(parent: Node, grid: GridManager, cells: Array[Vector2i], boss: ZombieBase) -> Node2D:
	if parent == null or cells.is_empty(): return null
	var center := compute_cells_center(grid, cells)
	var node := _RvDropNode.new(); node.name = "ZombossRvDrop"
	node.grid = grid; node.cells = cells.duplicate()
	node.boss_ref = weakref(boss) if boss != null else null
	node.start_pos = center + Vector2(360.0, -340.0); node.target_pos = center
	parent.add_child(node)
	return node

static func execute_stomp_impact(boss: ZombieBase, stomp_index: int) -> int:
	if boss == null:
		return 0
	var grid := boss._get_grid_manager()
	var parent := boss.get_parent()
	var r0 := clampi(stomp_index - 1, 0, GridManager.ROWS - 1)
	var rows: Array[int] = [r0]
	if r0 + 1 < GridManager.ROWS:
		rows.append(r0 + 1)
	var crushed := 0
	if grid != null:
		for r: int in rows:
			for c: int in [6, 7, 8]:
				if crush_cell(grid, r, c, boss, "stomp"):
					crushed += 1
	Sfx.play("gargantuar_thump", 0.04, 0.0)
	if DisplayServer.get_name() != "headless" and parent != null:
		var wy := grid.grid_to_world(r0, 7).y if grid != null else boss.position.y
		FeedbackFX.shake_node(parent as Node2D, 9.5, 0.28)
		FeedbackFX.spawn_ring_burst(parent, Vector2(900.0, wy), Color(0.88, 0.72, 0.42, 0.88), 115.0, 0.30)
		var gfx := BossGroundFXLayer.ensure(parent)
		if gfx != null:
			gfx.spawn_crack(Vector2(900.0, wy + 18.0), 1.1, "radial")
	return crushed

static func spawn_dropped_zombies(boss: ZombieBase, row: int, phase: int, count: int = 1) -> int:
	if boss == null or boss.get_tree() == null:
		return 0
	var alive := ZombieSpatialCache.count_alive(boss.get_tree())
	if alive >= MAX_ALIVE_SUMMONS:
		return 0
	var pool := ["cone", "bucket", "newspaper"] if phase <= 1 else (["bucket", "football", "screendoor", "pogo"] if phase == 2 else ["football", "ladder", "catapult", "gargantuar"])
	var made := 0
	for i: int in range(count):
		var zid := str(pool[randi() % pool.size()])
		if zid == "gargantuar" and phase < 3:
			zid = "football"
		var tx := 960.0 - float(i) * 44.0
		if _instantiate_minion_at(boss, zid, clampi(row, 0, GridManager.ROWS - 1), tx) != null:
			made += 1
	if made > 0:
		Sfx.play("dirt_rise", 0.05, -2.0)
	return made

static func launch_bungee_raid(boss: ZombieBase, phase: int) -> Array[Node]:
	var out: Array[Node] = []
	if boss == null or boss.get_parent() == null:
		return out
	var grid := boss._get_grid_manager()
	var picks := 3 if phase >= 3 else 2
	var pool := ["cone", "bucket", "football"] if phase >= 2 else ["cone", "bucket"]
	var used: Dictionary = {}
	for _i: int in range(picks):
		var c := Vector2i(randi_range(3, 7), randi_range(0, GridManager.ROWS - 1))
		var tries := 0
		while used.has(c) and tries < 10:
			c = Vector2i(randi_range(3, 7), randi_range(0, GridManager.ROWS - 1))
			tries += 1
		used[c] = true
		var bn := _BungeeDropNode.new()
		bn.name = "ZombossBungeeDrop"
		bn.grid = grid
		bn.cell_pos = c
		bn.zombie_id = str(pool[randi() % pool.size()])
		bn.boss_ref = weakref(boss)
		bn.position = grid.grid_to_world(c.y, c.x) if grid != null else Vector2(640.0, 360.0)
		boss.get_parent().add_child(bn)
		out.append(bn)
	Sfx.play("boss_siren", 0.05, -4.0)
	return out

static func _instantiate_minion_at(boss: ZombieBase, zid: String, row: int, world_x: float) -> ZombieBase:
	var tree := boss.get_tree()
	var parent := boss.get_parent()
	if tree == null or parent == null:
		return null
	var dr := tree.root.get_node_or_null("DataRegistry"); var eb := tree.root.get_node_or_null("EventBus")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData if dr != null else null
	var ps_path := "res://scenes/zombies/%s.tscn" % zid
	if zd == null or not ResourceLoader.exists(ps_path): return null
	var ps := load(ps_path) as PackedScene
	if ps == null: return null
	var m := ps.instantiate() as ZombieBase
	m.custom_hp_mult = maxf(0.55, boss.custom_hp_mult * 0.40)
	m.custom_speed_mult = boss.custom_speed_mult
	m.custom_dmg_mult = boss.custom_dmg_mult
	m.setup(zd)
	m.row = clampi(row, 0, GridManager.ROWS - 1)
	m.position = Vector2(world_x, GridManager.GRID_START_Y + float(m.row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
	parent.add_child(m)
	var spawner := tree.get_first_node_in_group("zombie_spawner")
	if spawner != null and spawner.get("total_spawn_count") != null:
		spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
		spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
	if eb != null:
		eb.emit_signal("zombie_spawned", m)
	return m
