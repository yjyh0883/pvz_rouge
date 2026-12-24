extends RefCounted
class_name ZombieCanalNetter

## 拖网渔夫僵尸（canal_netter）重设计：
## - 越盾撒湿网连绳：优先绕过前排坚果/防御植物，锁定前方 1~3 格最近功能植物，拉起棕麻绳+橙浮球
## - 湿网拖累：降速 45%（不停火）+ 禁禅境手套移位；不怕火/风，击杀/击退/冰晕瞬间断绳解网
## - 3 咬周期连招：第 1~2 咬「拽绳啃咬」（拉伤后排并迟滞），第 3 咬「甩网兜砸」（1.8x 重砸 + 溅射后 1 格 + 泼浅水洼）
## 零 Autoload 静态引用，兼容 validate_data.gd 独立编译边界。

const WALL_PLANT_IDS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut"]
const NET_CAST_CD: float = 7.5
const NET_BIND_DUR: float = 5.5
const NET_TICK_MULT: float = 0.55
const NET_CATCH_DELAY: float = 1.2
const NET_MIN_DIST: float = 40.0
const NET_MAX_DIST: float = 280.0
const TUG_DAMAGE: float = 18.0
const TUG_DELAY: float = 0.35
const SMASH_BONUS_MULT: float = 0.80
const SMASH_SPLASH_DMG: float = 35.0
const SMASH_SPLASH_DELAY: float = 1.0
const PUDDLE_WETNESS: float = 1.18
const KNOCKBACK_SNAP_DX: float = 18.0

class _NetTetherNode extends Node2D:
	var caster: ZombieBase = null; var target: Node2D = null
	var duration: float = NET_BIND_DUR; var elapsed: float = 0.0; var tug_flash: float = 0.0
	var last_caster_x: float = 0.0; var snapped: bool = false; var snap_t: float = 0.0
	var snap_from: Vector2 = Vector2.ZERO; var snap_to: Vector2 = Vector2.ZERO

	func attach(p_caster: ZombieBase, p_target: Node2D) -> void:
		caster = p_caster; target = p_target
		last_caster_x = p_caster.position.x; z_index = 16
		p_target.set_meta("canal_net_bound", true)
		p_target.set_meta("canal_net_tether_id", get_instance_id())
		p_caster.trait_state["net_tether_id"] = get_instance_id()

	func trigger_tug() -> void:
		tug_flash = 1.0
		if target == null or not is_instance_valid(target): return
		if DisplayServer.get_name() != "headless" and target.is_inside_tree():
			var sp: Node2D = target.get("anim_sprite") as Node2D
			if sp != null and is_instance_valid(sp):
				var bx: float = sp.position.x
				var tw: Tween = target.create_tween()
				tw.tween_property(sp, "position:x", bx + 5.0, 0.045)
				tw.tween_property(sp, "position:x", bx - 3.0, 0.045)
				tw.tween_property(sp, "position:x", bx, 0.05)
		if get_parent() != null and (caster == null or not is_instance_valid(caster) or not caster.is_hidden_in_fog()):
			FeedbackFX.spawn_hit_spark(get_parent(), target.position + Vector2(0.0, -14.0), Color(0.56, 0.90, 1.0))

	func _clear_links() -> void:
		if target != null and is_instance_valid(target) and int(target.get_meta("canal_net_tether_id", 0)) == get_instance_id():
			target.set_meta("canal_net_bound", false)
			target.remove_meta("canal_net_tether_id")
		if caster != null and is_instance_valid(caster) and int(caster.trait_state.get("net_tether_id", 0)) == get_instance_id():
			caster.trait_state["net_tether_id"] = 0

	func snap_release(play_fx: bool) -> void:
		if snapped: return
		if caster != null and is_instance_valid(caster):
			snap_from = caster.position + Vector2(-18.0, -10.0)
		if target != null and is_instance_valid(target):
			snap_to = target.position + Vector2(6.0, -12.0)
		_clear_links()
		snapped = true; snap_t = 0.0
		if play_fx and DisplayServer.get_name() != "headless" and is_inside_tree():
			Sfx.play("newspaper_rip", 0.10, -5.0)
			if get_parent() != null:
				FeedbackFX.spawn_ring_burst(get_parent(), snap_from.lerp(snap_to, 0.5), Color(0.95, 0.52, 0.18, 0.85), 34.0, 0.24)
		else:
			queue_free()

	func _exit_tree() -> void:
		_clear_links()

	func _process(delta: float) -> void:
		if snapped:
			snap_t += delta
			if snap_t >= 0.36: queue_free(); return
			queue_redraw(); return
		elapsed += delta / ElementStatusHelper.control_duration_mult(target)
		if tug_flash > 0.0: tug_flash = maxf(0.0, tug_flash - delta * 2.8)
		if caster == null or not is_instance_valid(caster) or not caster.is_active or caster.is_stunned or caster.position.x > last_caster_x + KNOCKBACK_SNAP_DX:
			snap_release(true); return
		if target == null or not is_instance_valid(target) or not bool(target.get("is_active")) or elapsed >= duration:
			snap_release(false); return
		last_caster_x = minf(last_caster_x, caster.position.x)
		queue_redraw()

	func _draw() -> void:
		if snapped:
			var k: float = clampf(snap_t / 0.36, 0.0, 1.0)
			var a: float = 1.0 - k
			var mid: Vector2 = snap_from.lerp(snap_to, 0.5)
			var rc: Color = Color(0.55, 0.38, 0.18, a)
			draw_line(snap_from, snap_from.lerp(mid, 0.55 * (1.0 - k * 0.6)) + Vector2(0.0, k * 14.0), rc, 2.6)
			draw_line(snap_to, snap_to.lerp(mid, 0.55 * (1.0 - k * 0.6)) + Vector2(-k * 10.0, k * 16.0), rc, 2.6)
			var fb: Vector2 = snap_to + Vector2(12.0 + k * 24.0, -14.0 - sin(k * PI) * 20.0 + k * 18.0)
			draw_circle(fb, 5.5, Color(0.95, 0.44, 0.14, a))
			return
		if caster == null or not is_instance_valid(caster) or target == null or not is_instance_valid(target): return
		var p0: Vector2 = caster.position + Vector2(-18.0, -10.0)
		var p1: Vector2 = target.position + Vector2(6.0, -12.0)
		var sag: float = lerpf(16.0, 1.5, tug_flash)
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(9):
			var u: float = float(i) / 8.0
			pts.append(p0.lerp(p1, u) + Vector2(0.0, sin(u * PI) * sag))
		var rim_col: Color = Color(0.24, 0.15, 0.06, 0.92)
		var rope_col: Color = Color(0.55, 0.39, 0.18, 0.96).lerp(Color(1.0, 0.86, 0.40, 1.0), tug_flash)
		draw_polyline(pts, rim_col, 4.4)
		draw_polyline(pts, rope_col, 2.3)
		var nc: Vector2 = target.position + Vector2(0.0, -12.0)
		var net_c: Color = Color(0.58, 0.41, 0.19, 0.90).lerp(Color(0.98, 0.80, 0.34, 0.95), tug_flash * 0.5)
		for k in range(-2, 3):
			var o: float = float(k) * 8.5
			draw_line(nc + Vector2(-21.0, o - 11.0), nc + Vector2(21.0, o + 11.0), Color(0.23, 0.15, 0.06, 0.65), 2.8)
			draw_line(nc + Vector2(-21.0, o - 11.0), nc + Vector2(21.0, o + 11.0), net_c, 1.6)
			draw_line(nc + Vector2(-21.0, o + 11.0), nc + Vector2(21.0, o - 11.0), net_c, 1.6)
		var bob: float = sin(elapsed * 5.2) * 2.2
		var fpos: Vector2 = nc + Vector2(18.0, -18.0 + bob)
		draw_circle(fpos, 7.2, Color(0.22, 0.10, 0.04, 0.94))
		draw_circle(fpos, 5.6, Color(0.95, 0.43, 0.13, 0.98))
		draw_circle(fpos + Vector2(-1.8, -1.8), 1.8, Color(1.0, 0.86, 0.62, 0.92))

class _NetSmashFxNode extends Node2D:
	var front_pos: Vector2 = Vector2.ZERO
	var back_pos: Vector2 = Vector2.ZERO
	var elapsed: float = 0.0
	const DUR: float = 0.42

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= DUR: queue_free(); return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / DUR, 0.0, 1.0)
		var a: float = 1.0 - t
		var r: float = 18.0 + t * 44.0
		draw_arc(front_pos + Vector2(0.0, 10.0), r, 0.0, TAU, 18, Color(0.34, 0.84, 0.96, 0.82 * a), 2.8)
		draw_arc(front_pos + Vector2(0.0, 10.0), r * 0.62, 0.0, TAU, 14, Color(0.62, 0.44, 0.20, 0.72 * a), 2.2)
		for i in range(6):
			var ang: float = float(i) * (TAU / 6.0) + 0.4
			var dp: Vector2 = front_pos + Vector2(cos(ang), sin(ang) * 0.55) * (12.0 + t * 38.0) - Vector2(0.0, sin(t * PI) * 20.0)
			var is_weed: bool = i % 2 == 0
			draw_circle(dp, 4.2 if is_weed else 3.2, Color(0.18, 0.44, 0.17, a) if is_weed else Color(0.35, 0.85, 0.95, a))
		var arc_p: Vector2 = front_pos.lerp(back_pos, t) + Vector2(0.0, -48.0 * sin(t * PI))
		draw_line(arc_p + Vector2(-7.0, 0.0), arc_p + Vector2(7.0, 0.0), Color(0.95, 0.95, 0.92, a), 2.2)
		draw_line(arc_p + Vector2(-3.0, -4.0), arc_p + Vector2(-3.0, 4.0), Color(0.95, 0.95, 0.92, a), 1.4)
		draw_line(arc_p + Vector2(2.0, -4.0), arc_p + Vector2(2.0, 4.0), Color(0.95, 0.95, 0.92, a), 1.4)
		draw_rect(Rect2(arc_p + Vector2(-5.0, 5.0), Vector2(8.0, 6.0)), Color(0.62, 0.30, 0.18, a * 0.9))
		draw_circle(arc_p + Vector2(6.0, -5.0), 4.0, Color(0.95, 0.43, 0.13, a))

static func on_spawn(zb: ZombieBase) -> void:
	zb.trait_state["net_cd"] = 1.0; zb.trait_state["net_bite_count"] = 0
	zb.trait_state["net_smash_primed"] = false; zb.trait_state["net_tether_id"] = 0

static func is_plant_net_bound(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant) or not bool(plant.get_meta("canal_net_bound", false)):
		return false
	var tid: int = int(plant.get_meta("canal_net_tether_id", 0))
	if tid != 0:
		var obj: Object = instance_from_id(tid)
		if obj is _NetTetherNode and is_instance_valid(obj) and not (obj as _NetTetherNode).snapped:
			return true
	plant.set_meta("canal_net_bound", false)
	plant.remove_meta("canal_net_tether_id")
	return false

static func get_plant_tick_mult(plant: Node) -> float:
	return NET_TICK_MULT if is_plant_net_bound(plant) else 1.0

static func get_active_tether(zb: ZombieBase) -> _NetTetherNode:
	if zb == null or not is_instance_valid(zb): return null
	var tid: int = int(zb.trait_state.get("net_tether_id", 0))
	if tid == 0: return null
	var obj: Object = instance_from_id(tid)
	if obj is _NetTetherNode and is_instance_valid(obj) and not (obj as _NetTetherNode).snapped:
		return obj as _NetTetherNode
	zb.trait_state["net_tether_id"] = 0
	return null

static func get_tether_target(zb: ZombieBase) -> Node2D:
	var th: _NetTetherNode = get_active_tether(zb)
	if th != null and th.target != null and is_instance_valid(th.target) and bool(th.target.get("is_active")):
		return th.target
	return null

static func release_tether(zb: ZombieBase, play_fx: bool = true) -> void:
	var th: _NetTetherNode = get_active_tether(zb)
	if th != null: th.snap_release(play_fx)

static func _find_net_target(zb: ZombieBase) -> Node2D:
	var grid: GridManager = zb._get_grid_manager()
	if grid == null: return null
	var best_func: Node2D = null; var best_fdx: float = 99999.0
	var best_wall: Node2D = null; var best_wdx: float = 99999.0
	for pv in grid.get_plants_in_row(zb.row):
		var p: Node2D = pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")) or is_plant_net_bound(p): continue
		var pd: PlantData = p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap": continue
		var dx: float = zb.position.x - p.position.x
		if dx < NET_MIN_DIST or dx > NET_MAX_DIST: continue
		var is_wall: bool = pd != null and ((pd.plant_id in WALL_PLANT_IDS) or ("defender" in pd.tags))
		if is_wall:
			if dx < best_wdx: best_wdx = dx; best_wall = p
		elif dx < best_fdx:
			best_fdx = dx; best_func = p
	return best_func if best_func != null else best_wall

static func process_state(zb: ZombieBase, delta: float) -> bool:
	ZombieMechanicAnimHelper.tick_transient_anim(zb, delta, ["net_cast", "net_smash"])
	if zb.is_stunned: release_tether(zb, true); return false
	if zb.is_eating: return false
	var cd: float = float(zb.trait_state.get("net_cd", 1.0)) - delta
	zb.trait_state["net_cd"] = cd
	if cd > 0.0 or get_active_tether(zb) != null: return false
	var target: Node2D = _find_net_target(zb)
	if target == null: zb.trait_state["net_cd"] = 0.8; return false
	zb.trait_state["net_cd"] = NET_CAST_CD
	target.set("attack_timer", float(target.get("attack_timer")) + NET_CATCH_DELAY * DlcItemEffects.get_delay_resist_mult())
	var parent: Node = zb.get_parent()
	if parent != null:
		var th: _NetTetherNode = _NetTetherNode.new()
		parent.add_child(th)
		th.attach(zb, target)
	ZombieMechanicAnimHelper.play_transient_anim(zb, "net_cast", 8.0 / 11.0)
	ZombieAttackFX.spawn_net_cast(zb, target)
	if not zb.is_hidden_in_fog() and parent != null:
		FeedbackFX.spawn_floating_text(parent, target.position + Vector2(0.0, -46.0), "湿网连绳!", Color(0.98, 0.72, 0.28), 15)
	return false

static func _resolve_front_col(target: Node) -> int:
	if target != null and is_instance_valid(target) and target.get("grid_pos") != null:
		return int((target.get("grid_pos") as Vector2i).x)
	var px: float = (target as Node2D).position.x if (target is Node2D and is_instance_valid(target)) else 0.0
	return clampi(int((px - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)

static func on_bite(zb: ZombieBase, target: Node) -> void:
	if zb == null or not is_instance_valid(zb) or zb.zombie_data == null: return
	var bite_n: int = int(zb.trait_state.get("net_bite_count", 0)) + 1
	zb.trait_state["net_bite_count"] = bite_n
	if bite_n % 3 != 0:
		zb.trait_state["net_smash_primed"] = false
		var th: _NetTetherNode = get_active_tether(zb)
		if th != null and th.target != null and is_instance_valid(th.target) and bool(th.target.get("is_active")):
			th.trigger_tug()
			var bt: Node2D = th.target
			if bt != target and bt.has_method("take_damage"):
				bt.call("take_damage", TUG_DAMAGE * zb.custom_dmg_mult, zb)
			if is_instance_valid(bt) and bool(bt.get("is_active")):
				bt.set("attack_timer", float(bt.get("attack_timer")) + TUG_DELAY * DlcItemEffects.get_delay_resist_mult())
		if bite_n % 3 == 2:
			zb.trait_state["net_smash_primed"] = true
			ZombieMechanicAnimHelper.play_transient_anim(zb, "net_smash", 0.80)
			ZombieMechanicAnimHelper.apply_nudge(zb, 6.0, 0.14)
		return
	# 第 3 咬：甩网兜砸（1.8x 重砸 + 溅射后 1 格 + 泼浅水洼）
	zb.trait_state["net_smash_primed"] = false
	if zb.anim_sprite != null and zb.anim_sprite.animation != "net_smash":
		ZombieMechanicAnimHelper.play_transient_anim(zb, "net_smash", 0.30, 5)
	if target != null and is_instance_valid(target) and bool(target.get("is_active")) and target.has_method("take_damage"):
		target.call("take_damage", zb.zombie_data.attack_damage * SMASH_BONUS_MULT * zb.custom_dmg_mult, zb)
	var front_col: int = _resolve_front_col(target if target != null else zb)
	var grid: GridManager = zb._get_grid_manager()
	var front_pos: Vector2 = (target as Node2D).position if (target is Node2D and is_instance_valid(target)) else (zb.position + Vector2(-32.0, 0.0))
	var back_pos: Vector2 = front_pos + Vector2(-GridManager.CELL_SIZE.x, 0.0)
	if grid != null and front_col - 1 >= 0:
		var back_p: Node2D = (grid.get_bite_target_at(zb.row, front_col - 1) if grid.has_method("get_bite_target_at") else grid.get_plant_at(zb.row, front_col - 1)) as Node2D
		if back_p != null and is_instance_valid(back_p) and bool(back_p.get("is_active")):
			var bpd: PlantData = back_p.get("plant_data") as PlantData
			if bpd == null or bpd.plant_type != "trap":
				back_pos = back_p.position
				if back_p.has_method("take_damage"): back_p.call("take_damage", SMASH_SPLASH_DMG * zb.custom_dmg_mult, zb)
				if is_instance_valid(back_p) and bool(back_p.get("is_active")):
					back_p.set("attack_timer", float(back_p.get("attack_timer")) + SMASH_SPLASH_DELAY * DlcItemEffects.get_delay_resist_mult())
	var env: Node = zb.get_tree().get_first_node_in_group("environment_controller") if zb.get_tree() != null else null
	if env != null and env.has_method("splash_puddle"):
		env.call("splash_puddle", zb.row, front_col, PUDDLE_WETNESS)
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.36, 0.88, 0.62, 0.90), 56.0, -16.0)
	Sfx.play("water_enter", 0.08, -1.0)
	var parent: Node = zb.get_parent()
	if parent != null and not zb.is_hidden_in_fog():
		var fx: _NetSmashFxNode = _NetSmashFxNode.new()
		fx.front_pos = front_pos; fx.back_pos = back_pos; fx.z_index = 15; parent.add_child(fx)
		FeedbackFX.shake_node(parent, 2.8, 0.14)
		FeedbackFX.spawn_floating_text(parent, front_pos + Vector2(0.0, -52.0), "甩网兜砸!", Color(0.42, 0.94, 0.72), 16)

static func on_death(zb: ZombieBase) -> void:
	release_tether(zb, true)
