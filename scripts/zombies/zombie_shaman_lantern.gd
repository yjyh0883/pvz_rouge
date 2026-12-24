extends RefCounted
class_name ZombieShamanLantern

## 盘丝灯巫专属「引魂幽灯」：取代招小鬼/小僵尸。无伤员时放出可被子弹击破、火焰秒净、三叶草吹散的幽紫纸灯笼，
## 飞向前方植物悬停照亮，盗光灼烧并为附近友军赋予幽灯护体(25%减伤免减速)与冲锋加速。零 Autoload 静态引用。

const GROUP_NAME := "pansidong_lantern_wisps"
const WISP_SPEED := 112.0
const WISP_BASE_HP := 60.0
const WISP_ATTACH_DUR := 4.0
const WISP_PULSE_INTERVAL := 1.0
const WISP_PULSE_DMG := 18.0
const WISP_SUN_DRAIN := 5
const WISP_AURA_RADIUS := 260.0
const WISP_HIT_RADIUS := 28.0
const WISP_RUSH_MULT := 1.20
const MAX_SEARCH_RANGE := 520.0


class LanternWisp extends Node2D:
	var owner_ref: WeakRef = null
	var target_ref: WeakRef = null
	var row: int = 0
	var max_hp: float = WISP_BASE_HP
	var current_hp: float = WISP_BASE_HP
	var dmg_mult: float = 1.0
	var is_active: bool = true
	var attached: bool = false
	var rem_time: float = WISP_ATTACH_DUR
	var _pulse_t: float = WISP_PULSE_INTERVAL
	var _anim_t: float = 0.0
	var _fly_life: float = 6.5
	var _hit_proj_ids: Dictionary = {}
	var _rushed_refs: Array[WeakRef] = []
	var _flash_t: float = 0.0

	func _ready() -> void:
		name = "LanternWisp"; add_to_group(GROUP_NAME); z_index = 7

	func _exit_tree() -> void:
		_clear_all_rush()

	func _clear_all_rush() -> void:
		for wr: WeakRef in _rushed_refs:
			var obj: Object = wr.get_ref() if wr != null else null
			if obj != null and is_instance_valid(obj):
				var sf: Variant = obj.get("speed_factors")
				if sf is FactorComposer: (sf as FactorComposer).clear_factor("lantern_rush")
				var ts: Variant = obj.get("trait_state")
				if ts is Dictionary: (ts as Dictionary).erase("lantern_rush_by")
		_rushed_refs.clear()

	func extinguish(label: String = "", col: Color = Color(1.0, 0.72, 0.28)) -> void:
		if not is_active: return
		is_active = false; remove_from_group(GROUP_NAME); _clear_all_rush()
		if get_parent() != null and DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_ring_burst(get_parent(), position, Color(col.r, col.g, col.b, 0.88), 44.0, 0.26)
			if label != "": FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0.0, -34.0), label, col, 14)
		queue_free()

	func take_wisp_damage(amount: float, is_fire: bool = false) -> void:
		if not is_active: return
		if is_fire: extinguish("焚灯净化!", Color(1.0, 0.52, 0.18)); return
		current_hp = maxf(0.0, current_hp - amount); _flash_t = 0.12
		if current_hp <= 0.0: extinguish("破灯!", Color(0.92, 0.74, 1.0))

	func _process(delta: float) -> void:
		if not is_active: return
		_anim_t += delta * 5.2
		if _flash_t > 0.0: _flash_t = maxf(0.0, _flash_t - delta)
		_check_projectile_hits()
		if not is_active: return
		if not attached: _tick_fly(delta)
		else: _tick_attached(delta)
		if DisplayServer.get_name() != "headless": queue_redraw()

	func _tick_fly(delta: float) -> void:
		_fly_life -= delta
		if _fly_life <= 0.0 or position.x < 90.0: extinguish(); return
		var tgt: Node2D = target_ref.get_ref() as Node2D if target_ref != null else null
		if tgt != null and is_instance_valid(tgt) and bool(tgt.get("is_active")):
			var dest: Vector2 = tgt.position + Vector2(0.0, -24.0)
			var to_d: Vector2 = dest - position
			if to_d.length() <= WISP_SPEED * delta + 10.0:
				position = dest; _begin_attach(); return
			position += to_d.normalized() * WISP_SPEED * delta
		else:
			position.x -= WISP_SPEED * delta
			var found: Node2D = ZombieShamanLantern.find_target_plant(get_tree(), row, position.x)
			if found != null: target_ref = weakref(found)

	func _begin_attach() -> void:
		attached = true; rem_time = WISP_ATTACH_DUR; _pulse_t = WISP_PULSE_INTERVAL * 0.5; _pulse_aura()
		if get_parent() != null and DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_ring_burst(get_parent(), position + Vector2(0.0, 14.0), Color(0.84, 0.46, 1.0, 0.85), 52.0, 0.30)
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0.0, -32.0), "幽灯照阵!", Color(1.0, 0.78, 0.36), 14)

	func _tick_attached(delta: float) -> void:
		var tgt: Node2D = target_ref.get_ref() as Node2D if target_ref != null else null
		if tgt == null or not is_instance_valid(tgt) or not bool(tgt.get("is_active")): extinguish(); return
		position = tgt.position + Vector2(0.0, -26.0 + sin(_anim_t) * 4.0)
		rem_time -= delta; _pulse_t -= delta
		if _pulse_t <= 0.0:
			_pulse_t = WISP_PULSE_INTERVAL; _pulse_hex(tgt); _pulse_aura()
		if rem_time <= 0.0: extinguish()

	func _pulse_hex(tgt: Node2D) -> void:
		if tgt == null or not is_instance_valid(tgt) or not bool(tgt.get("is_active")): return
		var owner_z: Node = owner_ref.get_ref() as Node if owner_ref != null else null
		if tgt.has_method("take_damage"):
			tgt.call("take_damage", WISP_PULSE_DMG * dmg_mult, owner_z if is_instance_valid(owner_z) else null)
		var pd: PlantData = tgt.get("plant_data") as PlantData
		if pd != null and pd.sun_production > 0 and get_tree() != null:
			var gm: Node = get_tree().get_first_node_in_group("game_manager")
			if gm != null and gm.get("current_sun") != null:
				var cur_sun: int = int(gm.get("current_sun"))
				var stolen: int = mini(WISP_SUN_DRAIN, maxi(0, cur_sun))
				if stolen > 0:
					gm.set("current_sun", cur_sun - stolen)
					var eb: Node = get_tree().root.get_node_or_null("EventBus")
					if eb != null: eb.emit_signal("sun_changed", cur_sun - stolen, -stolen)
					if get_parent() != null and DisplayServer.get_name() != "headless":
						FeedbackFX.spawn_floating_text(get_parent(), tgt.position + Vector2(18.0, -48.0), "-%d☀" % stolen, Color(1.0, 0.72, 0.30), 13)

	func _pulse_aura() -> void:
		var tree: SceneTree = get_tree()
		if tree == null: return
		for zv in ZombieSpatialCache.get_near_rows(tree, row, 1):
			var oz: ZombieBase = zv as ZombieBase
			if oz == null or not is_instance_valid(oz) or not oz.is_active or absf(oz.position.x - position.x) > WISP_AURA_RADIUS: continue
			oz.trait_state["lantern_buff_t"] = maxf(float(oz.trait_state.get("lantern_buff_t", 0.0)), 2.5)
			oz.tint_comp.set_factor("lantern_buff", Color(1.16, 1.04, 0.72), oz.anim_sprite)
			if int(oz.trait_state.get("lantern_rush_by", 0)) != get_instance_id():
				oz.trait_state["lantern_rush_by"] = get_instance_id(); _rushed_refs.append(weakref(oz))
			oz.speed_factors.set_factor("lantern_rush", WISP_RUSH_MULT)

	func _check_projectile_hits() -> void:
		var tree: SceneTree = get_tree()
		if tree == null: return
		for pv: Variant in tree.get_nodes_in_group("projectiles").duplicate():
			var p: Node2D = pv as Node2D
			if p == null or not is_instance_valid(p) or p.is_queued_for_deletion(): continue
			var pid: int = p.get_instance_id()
			if _hit_proj_ids.has(pid) or p.position.distance_to(position) > WISP_HIT_RADIUS: continue
			_hit_proj_ids[pid] = true
			var dmg: float = float(p.get("damage")) if p.get("damage") != null else 20.0
			var dtype: String = str(p.get("damage_type_override")) if p.get("damage_type_override") != null else ""
			var is_fire: bool = (dtype == "burn") or bool(p.get_meta("is_fireball", false))
			var pierce: int = int(p.get("pierce_remaining")) if p.get("pierce_remaining") != null else 0
			if pierce > 0: p.set("pierce_remaining", pierce - 1)
			else: p.queue_free()
			take_wisp_damage(dmg, is_fire)
			if not is_active: return

	func _draw() -> void:
		var c := Vector2(0.0, 0.0 if attached else sin(_anim_t) * 5.0)
		var pulse := 0.88 + 0.12 * sin(_anim_t * 1.4)
		draw_circle(c, 24.0 * pulse, Color(1.0, 0.96, 0.82, 0.95) if _flash_t > 0.0 else Color(0.84, 0.42, 1.0, 0.30 * pulse))
		if attached: draw_arc(Vector2(0.0, 26.0), 34.0 * pulse, 0.0, TAU, 24, Color(0.96, 0.72, 0.28, 0.52), 2.4)
		draw_line(c + Vector2(0.0, -19.0), c + Vector2(0.0, -13.0), Color(0.30, 0.18, 0.14), 2.0)
		draw_rect(Rect2(c + Vector2(-7.0, -14.0), Vector2(14.0, 3.0)), Color(0.28, 0.16, 0.14))
		draw_rect(Rect2(c + Vector2(-6.0, 10.0), Vector2(12.0, 3.0)), Color(0.28, 0.16, 0.14))
		draw_circle(c, 12.0, Color(1.0, 0.95, 0.85) if _flash_t > 0.0 else Color(0.56, 0.20, 0.70, 0.94))
		draw_circle(c + Vector2(0.0, 1.0), 6.5 * pulse, Color(1.0, 0.82, 0.30, 0.96))
		draw_line(c + Vector2(-11.0, -3.0), c + Vector2(11.0, -3.0), Color(0.30, 0.12, 0.36, 0.75), 1.4)
		draw_line(c + Vector2(-11.0, 4.0), c + Vector2(11.0, 4.0), Color(0.30, 0.12, 0.36, 0.75), 1.4)
		draw_line(c + Vector2(0.0, 13.0), c + Vector2(sin(_anim_t) * 2.5, 22.0), Color(1.0, 0.62, 0.22), 2.2)
		if current_hp < max_hp:
			var bw := 30.0
			draw_rect(Rect2(c.x - bw * 0.5 - 1.0, c.y - 26.0, bw + 2.0, 6.0), Color(0.08, 0.05, 0.10, 0.88))
			draw_rect(Rect2(c.x - bw * 0.5, c.y - 25.0, bw * clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0), 4.0), Color(0.96, 0.66, 0.24))


static func has_active_for(tree: SceneTree, shaman: ZombieBase) -> bool:
	if tree == null or shaman == null: return false
	for wv in tree.get_nodes_in_group(GROUP_NAME):
		var w := wv as LanternWisp
		if w != null and is_instance_valid(w) and w.is_active and w.owner_ref != null and w.owner_ref.get_ref() == shaman: return true
	return false


static func find_target_plant(tree: SceneTree, target_row: int, from_x: float) -> Node2D:
	if tree == null: return null
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager
	if grid == null: return null
	var best: Node2D = null; var best_dx := INF
	for pv in grid.get_plants_in_row(target_row):
		var p := pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd := p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap": continue
		var dx := from_x - p.position.x
		if dx >= 10.0 and dx <= MAX_SEARCH_RANGE and dx < best_dx:
			best_dx = dx; best = p
	return best


static func spawn_wisp(shaman: ZombieBase) -> Node2D:
	if shaman == null or not is_instance_valid(shaman) or shaman.get_parent() == null or shaman.get_tree() == null: return null
	var target := find_target_plant(shaman.get_tree(), shaman.row, shaman.position.x)
	var w := LanternWisp.new()
	w.owner_ref = weakref(shaman); w.target_ref = weakref(target) if target != null else null; w.row = shaman.row
	w.max_hp = maxf(40.0, WISP_BASE_HP * maxf(0.8, shaman.custom_hp_mult * 0.85)); w.current_hp = w.max_hp
	w.dmg_mult = maxf(0.5, shaman.custom_dmg_mult); w.position = shaman.position + Vector2(-24.0, -34.0)
	shaman.get_parent().add_child(w)
	return w


static func extinguish_for(shaman: ZombieBase) -> int:
	if shaman == null or shaman.get_tree() == null: return 0
	var cnt := 0
	for wv in shaman.get_tree().get_nodes_in_group(GROUP_NAME).duplicate():
		var w := wv as LanternWisp
		if w != null and is_instance_valid(w) and w.owner_ref != null and w.owner_ref.get_ref() == shaman:
			w.extinguish("灯碎!", Color(0.86, 0.60, 1.0)); cnt += 1
	return cnt


static func clear_by_wind(tree: SceneTree) -> int:
	if tree == null: return 0
	var cnt := 0
	for wv in tree.get_nodes_in_group(GROUP_NAME).duplicate():
		var w := wv as LanternWisp
		if w != null and is_instance_valid(w):
			w.extinguish("吹灭!", Color(0.62, 0.96, 1.0)); cnt += 1
	return cnt


static func burn_around(tree: SceneTree, world_pos: Vector2, radius: float = 140.0) -> int:
	if tree == null: return 0
	var cnt := 0
	for wv in tree.get_nodes_in_group(GROUP_NAME).duplicate():
		var w := wv as LanternWisp
		if w != null and is_instance_valid(w) and w.global_position.distance_to(world_pos) <= radius:
			w.extinguish("焚灯净化!", Color(1.0, 0.52, 0.18)); cnt += 1
	return cnt
