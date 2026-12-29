extends RefCounted
class_name ZombiePansidongFx

## 盘丝洞场域与生态特效助手（粘网禁种/丝茧封植/捕弹丝帘/待孵蛛卵/空降靶心；零 Autoload 静态引用）

class StickyWebTile extends Node2D:
	var cell_ref: Node = null
	var rem_time: float = 10.0
	var _pulse: float = 0.0
	func _ready() -> void:
		name = "StickyWebTile"
		add_to_group("pansidong_web_tiles")
		z_index = 1
	func _exit_tree() -> void:
		if cell_ref != null and is_instance_valid(cell_ref):
			cell_ref.remove_meta("pansidong_web_active")
	func _process(delta: float) -> void:
		_pulse += delta * 4.5
		rem_time -= delta
		if rem_time <= 0.0:
			queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var a: float = clampf(rem_time / 2.0, 0.30, 1.0)
		var c: Color = Color(0.84, 0.72, 0.96, 0.72 * a)
		var rim: Color = Color(0.32, 0.16, 0.46, 0.56 * a)
		var p_a: float = (0.34 + 0.22 * sin(_pulse)) * a
		draw_arc(Vector2.ZERO, 30.0 + sin(_pulse) * 3.0, 0.0, TAU, 20, Color(0.86, 0.48, 1.0, p_a), 2.2)
		for i in range(6):
			var ang: float = float(i) * (TAU / 6.0)
			var end_pt: Vector2 = Vector2(cos(ang) * 40.0, sin(ang) * 34.0)
			draw_line(Vector2.ZERO, end_pt, rim, 3.0)
			draw_line(Vector2.ZERO, end_pt, c, 1.6)
		for frac in [0.40, 0.76]:
			var pts: PackedVector2Array = PackedVector2Array()
			for i in range(7):
				var ang: float = float(i % 6) * (TAU / 6.0)
				pts.append(Vector2(cos(ang) * 40.0 * frac, sin(ang) * 34.0 * frac))
			draw_polyline(pts, c, 1.5)

class SilkCocoonOverlay extends Node2D:
	var plant_ref: Node2D = null
	var rem_time: float = 4.5
	var phase: float = 0.0
	func _ready() -> void:
		name = "SilkCocoonOverlay"
		add_to_group("pansidong_silk_cocoons")
		z_index = 6
	func _process(delta: float) -> void:
		phase += delta * 5.0
		rem_time -= delta / ElementStatusHelper.control_duration_mult(plant_ref)
		if rem_time <= 0.0 or plant_ref == null or not is_instance_valid(plant_ref) or not bool(plant_ref.get("is_active")):
			queue_free(); return
		var at: float = float(plant_ref.get("attack_timer"))
		if at < 0.35:
			plant_ref.set("attack_timer", 0.35)
		queue_redraw()
	func _draw() -> void:
		var a: float = clampf(rem_time / 1.0, 0.35, 1.0)
		var pulse: float = 1.0 + sin(phase) * 0.04
		var c: Color = Color(0.92, 0.84, 1.0, 0.78 * a)
		var fill_c: Color = Color(0.68, 0.44, 0.86, 0.28 * a)
		draw_circle(Vector2(0.0, -10.0), 26.0 * pulse, fill_c)
		for k in range(-2, 3):
			var oy: float = float(k) * 9.0 - 10.0
			draw_line(Vector2(-24.0, oy - 8.0), Vector2(24.0, oy + 8.0), c, 2.0)
			draw_line(Vector2(-24.0, oy + 8.0), Vector2(24.0, oy - 8.0), Color(0.76, 0.50, 0.96, 0.72 * a), 1.7)

class SilkBulletCurtain extends Node2D:
	var row: int = 0
	var hp: int = 3
	var rem_time: float = 5.0
	var sway_t: float = 0.0
	var hit_flash: float = 0.0
	func _ready() -> void:
		add_to_group("pansidong_silk_curtains")
		z_index = 4
	func _process(delta: float) -> void:
		sway_t += delta * 4.0
		if hit_flash > 0.0: hit_flash = maxf(0.0, hit_flash - delta * 6.0)
		rem_time -= delta
		if rem_time <= 0.0 or hp <= 0:
			queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var a: float = clampf(rem_time / 1.2, 0.30, 1.0)
		var c: Color = Color(1.0, 1.0, 1.0, 0.95) if hit_flash > 0.1 else Color(0.94, 0.90, 0.98, 0.82 * a)
		var rim: Color = Color(0.46, 0.28, 0.62, 0.58 * a)
		var sw: float = sin(sway_t) * 4.0
		for sx in [-10.0, 0.0, 10.0]:
			var pts: PackedVector2Array = PackedVector2Array([Vector2(sx, -54.0), Vector2(sx + sw, -20.0), Vector2(sx - sw * 0.5, 16.0), Vector2(sx, 38.0)])
			draw_polyline(pts, rim, 4.0)
			draw_polyline(pts, c, 2.2)
		for sy in [-38.0, -12.0, 14.0]:
			draw_line(Vector2(-14.0, sy), Vector2(14.0 + sw * 0.6, sy + 2.0), c, 1.6)
		for i in range(hp):
			draw_circle(Vector2(-8.0 + float(i) * 8.0, -60.0), 3.0, Color(0.94, 0.78, 1.0, 0.90 * a))

class SpiderEggNode extends Node2D:
	var hatch_row: int = 0
	var hatch_count: int = 1
	var rem_time: float = 2.5
	var custom_hp_mult: float = 1.0
	var custom_speed_mult: float = 1.0
	var custom_dmg_mult: float = 1.0
	var burned: bool = false
	var _phase: float = 0.0
	func _ready() -> void:
		add_to_group("pansidong_eggs")
		z_index = 2
	func destroy_by_fire() -> void:
		if burned: return
		burned = true
		if get_parent() != null:
			FeedbackFX.spawn_hit_spark(get_parent(), position + Vector2(0.0, -10.0), Color(1.0, 0.56, 0.16))
			FeedbackFX.spawn_ring_burst(get_parent(), position + Vector2(0.0, -10.0), Color(1.0, 0.48, 0.18, 0.85), 36.0, 0.24)
		queue_free()
	func _process(delta: float) -> void:
		if burned: return
		_phase += delta * 7.0
		rem_time -= delta
		if rem_time <= 0.0:
			_hatch()
			queue_free(); return
		queue_redraw()
	func _hatch() -> void:
		var tree: SceneTree = get_tree()
		var parent: Node = get_parent()
		if tree == null or parent == null: return
		var dr: Node = tree.root.get_node_or_null("DataRegistry")
		var ps_path: String = "res://scenes/zombies/pansidong_spiderling.tscn"
		var zd: ZombieData = dr.call("get_zombie", "pansidong_spiderling") as ZombieData if (dr and dr.has_method("get_zombie")) else null
		if zd == null or not ResourceLoader.exists(ps_path): return
		var ps: PackedScene = load(ps_path) as PackedScene
		if ps == null: return
		var eb: Node = tree.root.get_node_or_null("EventBus")
		var spawner: Node = tree.get_first_node_in_group("zombie_spawner")
		var owner_id: int = int(get_meta("boss_egg_owner", 0))
		var spawn_cnt: int = hatch_count
		var sp_hp_cap: float = custom_hp_mult * 0.65
		if owner_id != 0:
			var live_own: int = 0
			for zv: Variant in tree.get_nodes_in_group("zombies"):
				var oz: Node = zv as Node
				if oz != null and is_instance_valid(oz) and bool(oz.get("is_active")) and int(oz.get_meta("boss_summon_owner", 0)) == owner_id: live_own += 1
			spawn_cnt = mini(spawn_cnt, maxi(0, BossPatrolHelper.MAX_SUMMONS_PER_BOSS - live_own))
			if spawner != null and spawner.get("hp_mult") != null: sp_hp_cap = minf(sp_hp_cap, float(spawner.get("hp_mult")) * 0.85)
		for i in range(spawn_cnt):
			var m: Node2D = ps.instantiate() as Node2D
			m.set("custom_hp_mult", sp_hp_cap)
			m.set("custom_speed_mult", custom_speed_mult)
			m.set("custom_dmg_mult", custom_dmg_mult)
			if owner_id != 0:
				m.set_meta("boss_summon_owner", owner_id); m.set_meta("boss_summon_no_farm", true)
			m.call("setup", zd)
			m.set("row", hatch_row)
			m.position = Vector2(clampf(position.x - 16.0 - float(i) * 26.0, 120.0, 1180.0), position.y)
			parent.add_child(m)
			if spawner != null and spawner.get("total_spawn_count") != null:
				spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
				spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
			if eb != null: eb.emit_signal("zombie_spawned", m)
		FeedbackFX.spawn_ring_burst(parent, position + Vector2(0.0, -8.0), Color(0.92, 0.80, 0.56, 0.86), 44.0, 0.28)
	func _draw() -> void:
		var pulse: float = 1.0 + sin(_phase) * (0.14 if rem_time < 0.9 else 0.06)
		var rx: float = 14.0 * pulse
		var ry: float = 17.0 * pulse
		draw_circle(Vector2(0.0, -6.0), ry, Color(0.24, 0.14, 0.30, 0.92))
		draw_circle(Vector2(0.0, -6.0), rx, Color(0.94, 0.88, 0.72, 0.96))
		draw_circle(Vector2(-4.0, -10.0), rx * 0.35, Color(1.0, 1.0, 0.94, 0.85))
		draw_arc(Vector2(0.0, -6.0), rx, 0.0, TAU, 12, Color(0.56, 0.28, 0.72, 0.85), 1.8)

class RapplerReticle extends Node2D:
	var spin: float = 0.0
	func _ready() -> void:
		z_index = 2
	func _process(delta: float) -> void:
		spin += delta * 2.8
		queue_redraw()
	func _draw() -> void:
		var p: float = 0.88 + 0.12 * sin(spin * 2.5)
		var r: float = 34.0 * p
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 18, Color(0.84, 0.48, 1.0, 0.88), 3.0)
		draw_arc(Vector2.ZERO, r * 0.55, spin, spin + PI * 1.4, 12, Color(1.0, 0.84, 0.38, 0.92), 2.4)
		for i in range(4):
			var a: float = spin * 0.5 + float(i) * (PI * 0.5)
			draw_line(Vector2(cos(a) * r * 0.68, sin(a) * r * 0.68), Vector2(cos(a) * r * 1.22, sin(a) * r * 1.22), Color(1.0, 0.84, 0.38, 0.90), 2.6)

static func apply_web_tile(cell: Node, duration: float = 10.0) -> void:
	if cell == null or not is_instance_valid(cell): return
	cell.set_meta("pansidong_web_active", true)
	var ex: StickyWebTile = cell.get_node_or_null("StickyWebTile") as StickyWebTile
	if ex != null:
		ex.rem_time = maxf(ex.rem_time, duration); return
	var ov: StickyWebTile = StickyWebTile.new()
	ov.cell_ref = cell; ov.rem_time = duration
	cell.add_child(ov)

static func is_cell_webbed(cell: Node) -> bool:
	return cell != null and is_instance_valid(cell) and bool(cell.get_meta("pansidong_web_active", false))

static func is_pos_on_web(tree: SceneTree, world_pos: Vector2) -> bool:
	if tree == null: return false
	for wv in tree.get_nodes_in_group("pansidong_web_tiles"):
		var w: Node2D = wv as Node2D
		if w != null and is_instance_valid(w) and w.global_position.distance_to(world_pos) <= 56.0:
			return true
	return false

static func clear_webs_by_wind(tree: SceneTree) -> int:
	if tree == null: return 0
	var cnt: int = 0
	for wv in tree.get_nodes_in_group("pansidong_web_tiles"):
		if is_instance_valid(wv):
			wv.queue_free(); cnt += 1
	cnt += ZombieShamanLantern.clear_by_wind(tree)
	return cnt

static func wrap_plant(plant: Node2D, duration: float = 4.5) -> void:
	if plant == null or not is_instance_valid(plant): return
	var ex: SilkCocoonOverlay = plant.get_node_or_null("SilkCocoonOverlay") as SilkCocoonOverlay
	if ex != null:
		ex.rem_time = maxf(ex.rem_time, duration); return
	var ov: SilkCocoonOverlay = SilkCocoonOverlay.new()
	ov.plant_ref = plant; ov.rem_time = duration
	plant.add_child(ov)

static func spawn_curtain(parent: Node, world_pos: Vector2, row: int, hp: int = 3) -> Node2D:
	if parent == null: return null
	var c: SilkBulletCurtain = SilkBulletCurtain.new()
	c.position = world_pos; c.row = row; c.hp = hp
	parent.add_child(c)
	return c

static func try_intercept_projectile(proj: Node) -> bool:
	if proj == null or not is_instance_valid(proj) or not proj.is_inside_tree(): return false
	if bool(proj.get("is_lobbed")) or bool(proj.get("is_focused")) or float(proj.get("max_travel")) > 0.0:
		return false
	var dt: String = str(proj.get("damage_type_override"))
	if dt in ["fume", "lob", "electric", "trap", "spike"]: return false
	var p2d: Node2D = proj as Node2D
	var p_row: int = int(proj.get("row"))
	for cv in proj.get_tree().get_nodes_in_group("pansidong_silk_curtains"):
		var cur: SilkBulletCurtain = cv as SilkBulletCurtain
		if cur == null or not is_instance_valid(cur) or cur.hp <= 0 or cur.row != p_row: continue
		if absf(p2d.position.x - cur.position.x) > 22.0: continue
		if dt == "burn":
			if cur.get_parent() != null:
				FeedbackFX.spawn_hit_spark(cur.get_parent(), cur.position + Vector2(0.0, -14.0), Color(1.0, 0.54, 0.18))
			cur.hp = 0; cur.queue_free()
			return false
		cur.hp -= 1; cur.hit_flash = 1.0
		if cur.hp <= 0:
			if cur.get_parent() != null:
				FeedbackFX.spawn_ring_burst(cur.get_parent(), cur.position + Vector2(0.0, -14.0), Color(0.92, 0.86, 1.0, 0.85), 32.0, 0.22)
			cur.queue_free()
		return true
	return false

static func spawn_egg(parent: Node, world_pos: Vector2, row: int, count: int = 1, delay: float = 2.5, hp_m: float = 1.0, spd_m: float = 1.0, dmg_m: float = 1.0) -> Node2D:
	if parent == null: return null
	var egg: SpiderEggNode = SpiderEggNode.new()
	egg.position = world_pos; egg.hatch_row = row; egg.hatch_count = count; egg.rem_time = delay * BiomeEnvCombatHooks.get_pansidong_spawn_cd_mult(null)
	egg.custom_hp_mult = hp_m; egg.custom_speed_mult = spd_m; egg.custom_dmg_mult = dmg_m
	parent.add_child(egg)
	return egg

static func burn_around(tree: SceneTree, world_pos: Vector2, radius: float = 140.0) -> void:
	if tree == null: return
	for wv in tree.get_nodes_in_group("pansidong_web_tiles"):
		var w: Node2D = wv as Node2D
		if w != null and is_instance_valid(w) and w.global_position.distance_to(world_pos) <= radius: w.queue_free()
	for cv in tree.get_nodes_in_group("pansidong_silk_cocoons"):
		var co: SilkCocoonOverlay = cv as SilkCocoonOverlay
		if co != null and is_instance_valid(co) and co.plant_ref != null and is_instance_valid(co.plant_ref) and co.plant_ref.global_position.distance_to(world_pos) <= radius:
			co.queue_free()
	for ev in tree.get_nodes_in_group("pansidong_eggs"):
		var egg: SpiderEggNode = ev as SpiderEggNode
		if egg != null and is_instance_valid(egg) and egg.global_position.distance_to(world_pos) <= radius:
			egg.destroy_by_fire()
	ZombieShamanLantern.burn_around(tree, world_pos, radius)

static func spawn_reticle(parent: Node, world_pos: Vector2) -> Node2D:
	if parent == null: return null
	var rt: RapplerReticle = RapplerReticle.new()
	rt.position = world_pos
	parent.add_child(rt)
	return rt
