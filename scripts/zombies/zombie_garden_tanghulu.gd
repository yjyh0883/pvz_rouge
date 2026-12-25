extends RefCounted
class_name ZombieGardenTanghulu

## 冰糖葫芦僵尸（garden_tanghulu）：
## - 5 串糖葫芦标枪抛射中后排（糖浆减速 45% 上限 5s / 暖源与火焰植物 4x 速融 / 保护伞 3x3 弹飞）
## - 投完 5 串后用空稻草靶长棍重敲（1.5x 伤害）
## - 受火焰伤害立即烧毁草靶提前缴械（+45 焦灼伤，切换徒手啃咬 eat_alt）
## 零 Autoload 与零 ZombieBase 静态引用，兼容独立 --script 数据校验。

const MAX_AMMO: int = 5
const THROW_CD: float = 3.8
const THROW_WINDUP: float = 0.55
const THROW_MIN_DX: float = 85.0
const THROW_MAX_DX: float = 620.0
const THROW_DMG: float = 28.0
const SYRUP_DUR: float = 5.0
const SYRUP_TICK_MULT: float = 0.55
const WARM_MELT_MULT: float = 4.0
const POLE_BONUS_DMG: float = 25.0
const BURN_DISARM_DMG: float = 45.0
const WALL_IDS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut"]
const FIRE_TYPES: Array[String] = ["burn", "fire", "explosion", "ash"]
const WARM_PLANT_IDS: Array[String] = ["torchwood", "snapdragon", "fire_dragon", "fire_peashooter", "jalapeno"]

class _SugarCoatOverlay extends Node2D:
	var target: Node2D = null
	var rem: float = SYRUP_DUR
	var max_dur: float = SYRUP_DUR
	var melting: bool = false

	func attach(p_target: Node2D, p_dur: float) -> void:
		target = p_target; rem = p_dur; max_dur = p_dur; z_index = 6
		p_target.set_meta("tanghulu_syrup", true)
		p_target.set_meta("tanghulu_syrup_id", get_instance_id())

	func _exit_tree() -> void:
		if target != null and is_instance_valid(target) and int(target.get_meta("tanghulu_syrup_id", 0)) == get_instance_id():
			target.set_meta("tanghulu_syrup", false)
			target.remove_meta("tanghulu_syrup_id")

	func _process(delta: float) -> void:
		if target == null or not is_instance_valid(target) or not bool(target.get("is_active")):
			queue_free(); return
		position = Vector2.ZERO
		melting = ZombieGardenTanghulu._is_plant_warmed(target)
		rem -= delta * (WARM_MELT_MULT if melting else 1.0) / ElementStatusHelper.control_duration_mult(target)
		if rem <= 0.0:
			queue_free(); return
		queue_redraw()

	func _draw() -> void:
		var k: float = clampf(rem / maxf(0.1, max_dur), 0.0, 1.0)
		var col: Color = Color(1.0, 0.84, 0.36, 0.72 * k) if melting else Color(0.88, 0.22, 0.14, 0.78 * k)
		var gloss: Color = Color(1.0, 0.94, 0.78, 0.70 * k)
		draw_arc(Vector2(0.0, -6.0), 23.0, -0.3, PI + 0.3, 14, col, 4.5)
		draw_arc(Vector2(0.0, -8.0), 20.0, 0.2, 2.1, 10, gloss, 2.0)
		for i in range(3):
			var off := Vector2(-13.0 + float(i) * 13.0, 10.0 - float(i % 2) * 8.0)
			draw_circle(off, 4.5 * k + 1.5, col)
			draw_circle(off + Vector2(-1.2, -1.2), 1.4, gloss)

class _TanghuluProjectile extends Node2D:
	var from_pos: Vector2 = Vector2.ZERO
	var target: Node2D = null
	var last_target_pos: Vector2 = Vector2.ZERO
	var dmg: float = THROW_DMG
	var caster_ref: Node = null
	var elapsed: float = 0.0
	const DUR: float = 0.42
	const ARC_H: float = 84.0

	func _process(delta: float) -> void:
		if target != null and is_instance_valid(target):
			last_target_pos = target.position + Vector2(0.0, -10.0)
		elapsed += delta
		var t: float = clampf(elapsed / DUR, 0.0, 1.0)
		position = from_pos.lerp(last_target_pos, t) + Vector2(0.0, -ARC_H * sin(t * PI))
		rotation = lerpf(-0.9, -2.5, t)
		if elapsed >= DUR:
			_on_arrive(); queue_free(); return
		queue_redraw()

	func _draw() -> void:
		draw_line(Vector2(-24.0, 0.0), Vector2(20.0, 0.0), Color(0.76, 0.58, 0.30, 0.96), 3.0)
		for i in range(4):
			var bx := -10.0 + float(i) * 9.5
			draw_circle(Vector2(bx, 0.0), 5.6, Color(0.32, 0.06, 0.04, 0.96))
			draw_circle(Vector2(bx, 0.0), 4.4, Color(0.88, 0.16, 0.12, 0.98))
			draw_circle(Vector2(bx - 1.3, -1.4), 1.4, Color(1.0, 0.92, 0.84, 0.92))

	func _on_arrive() -> void:
		if target == null or not is_instance_valid(target) or not bool(target.get("is_active")): return
		var tree := get_tree()
		var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
		if grid != null and target.get("grid_pos") is Vector2i:
			var gp: Vector2i = target.get("grid_pos") as Vector2i
			var cell := grid.get_cell(gp.y, gp.x)
			if cell != null:
				var umb := UmbrellaLeaf.find_protector_for_cell(tree, gp)
				if umb != null and is_instance_valid(umb):
					if umb.has_method("play_deflect_anim"): umb.call("play_deflect_anim")
					if get_parent() != null:
						FeedbackFX.spawn_ring_burst(get_parent(), last_target_pos, Color(0.45, 0.96, 0.50, 0.88), 44.0, 0.24)
						FeedbackFX.spawn_floating_text(get_parent(), last_target_pos + Vector2(0.0, -34.0), "伞弹糖串!", Color(0.55, 1.0, 0.58), 14)
					Sfx.play("lob_throw", 0.08, -2.0); return
		if target.has_method("take_damage"):
			target.call("take_damage", dmg, caster_ref if (caster_ref != null and is_instance_valid(caster_ref)) else null)
		if is_instance_valid(target) and bool(target.get("is_active")):
			ZombieGardenTanghulu.apply_syrup(target, SYRUP_DUR)

static func _state(zb: Node) -> Dictionary:
	var raw: Variant = zb.get("trait_state")
	if raw is Dictionary: return raw as Dictionary
	var created: Dictionary = {}; zb.set("trait_state", created); return created

static func _play_anim(zb: Node, anim_name: String) -> void:
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp == null or sp.sprite_frames == null: return
	var target := anim_name + "_armless" if (bool(zb.get("arm_dropped")) and sp.sprite_frames.has_animation(anim_name + "_armless")) else anim_name
	if sp.sprite_frames.has_animation(target): sp.play(target)

static func _popup(zb: Node2D, text: String, col: Color) -> void:
	if zb == null or zb.get_parent() == null: return
	if zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog")): return
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), text, col, 15)

static func on_spawn(zb: Node) -> void:
	var st := _state(zb)
	st["tanghulu_ammo"] = MAX_AMMO
	st["tanghulu_target_intact"] = true
	st["tanghulu_pole_hits"] = 4
	st["tanghulu_cd"] = 1.6
	st["tanghulu_windup"] = 0.0
	st["tanghulu_aim_id"] = 0

static func is_plant_syruped(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant) or not bool(plant.get_meta("tanghulu_syrup", false)): return false
	var sid: int = int(plant.get_meta("tanghulu_syrup_id", 0))
	if sid != 0:
		var obj: Object = instance_from_id(sid)
		if obj is _SugarCoatOverlay and is_instance_valid(obj): return true
	plant.set_meta("tanghulu_syrup", false); plant.remove_meta("tanghulu_syrup_id")
	return false

static func get_plant_tick_mult(plant: Node) -> float:
	return BiomeEnvCombatHooks.get_tanghulu_tick_mult(plant) if is_plant_syruped(plant) else 1.0

static func get_walk_anim(zb: Node) -> String:
	var st := _state(zb)
	return "walk_alt" if not bool(st.get("tanghulu_target_intact", true)) else ("walk_empty" if int(st.get("tanghulu_ammo", 0)) <= 0 else "walk")

static func get_eat_anim(zb: Node) -> String:
	return "eat" if bool(_state(zb).get("tanghulu_target_intact", true)) else "eat_alt"

static func apply_syrup(target: Node2D, dur: float = SYRUP_DUR) -> void:
	if target == null or not is_instance_valid(target) or not bool(target.get("is_active")): return
	var sid: int = int(target.get_meta("tanghulu_syrup_id", 0))
	if sid != 0:
		var existing: Object = instance_from_id(sid)
		if existing is _SugarCoatOverlay and is_instance_valid(existing):
			(existing as _SugarCoatOverlay).rem = maxf((existing as _SugarCoatOverlay).rem, dur); return
	var ov := _SugarCoatOverlay.new()
	target.add_child(ov); ov.attach(target, dur)

static func _is_plant_warmed(plant: Node2D) -> bool:
	var tree := plant.get_tree()
	if tree == null: return false
	var env := tree.get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_cell_eco") and plant.get("grid_pos") is Vector2i:
		var gp: Vector2i = plant.get("grid_pos") as Vector2i
		var eco: Dictionary = env.call("get_cell_eco", gp.y, gp.x) as Dictionary
		if bool(eco.get("warmed", false)): return true
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager
	if grid != null:
		for pv in grid.get_all_plants():
			var op := pv as Node2D
			if op == null or not is_instance_valid(op) or not bool(op.get("is_active")): continue
			var pd := op.get("plant_data") as PlantData
			if pd != null and (pd.plant_id in WARM_PLANT_IDS) and op.position.distance_to(plant.position) <= 155.0:
				return true
	return false

static func _find_throw_target(zb: Node2D) -> Node2D:
	var tree := zb.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
	if grid == null: return null
	var best_func: Node2D = null; var best_fdx: float = 99999.0
	var best_any: Node2D = null; var best_adx: float = 99999.0
	for pv in grid.get_plants_in_row(int(zb.get("row"))):
		var p := pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd := p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap": continue
		var dx := zb.position.x - p.position.x
		if dx < THROW_MIN_DX or dx > THROW_MAX_DX: continue
		if dx < best_adx: best_adx = dx; best_any = p
		var is_wall := pd != null and ((pd.plant_id in WALL_IDS) or ("defender" in pd.tags))
		if not is_wall and dx < best_fdx: best_fdx = dx; best_func = p
	return best_func if best_func != null else best_any

static func launch_skewer(zb: Node2D, target: Node2D) -> void:
	if zb == null or not is_instance_valid(zb) or target == null or not is_instance_valid(target) or zb.get_parent() == null: return
	var proj := _TanghuluProjectile.new()
	proj.from_pos = zb.position + Vector2(-18.0, -34.0)
	proj.position = proj.from_pos; proj.target = target
	proj.last_target_pos = target.position + Vector2(0.0, -10.0)
	proj.dmg = THROW_DMG * float(zb.get("custom_dmg_mult"))
	proj.caster_ref = zb; proj.z_index = 18
	zb.get_parent().add_child(proj)
	Sfx.play("lob_throw", 0.08, -2.0)

static func process_state(zb: Node2D, delta: float) -> Variant:
	if zb == null: return null
	var st := _state(zb)
	var windup := float(st.get("tanghulu_windup", 0.0))
	if windup > 0.0:
		windup -= delta; st["tanghulu_windup"] = windup
		if windup <= 0.0:
			var aim_id: int = int(st.get("tanghulu_aim_id", 0))
			var tgt: Node2D = instance_from_id(aim_id) as Node2D if aim_id != 0 else null
			if tgt == null or not is_instance_valid(tgt) or not bool(tgt.get("is_active")):
				tgt = _find_throw_target(zb)
			if tgt != null and int(st.get("tanghulu_ammo", 0)) > 0:
				st["tanghulu_ammo"] = maxi(0, int(st.get("tanghulu_ammo", 0)) - 1)
				launch_skewer(zb, tgt)
			_play_anim(zb, get_eat_anim(zb) if bool(zb.get("is_eating")) else get_walk_anim(zb))
		return true
	if bool(zb.get("is_eating")) or not bool(st.get("tanghulu_target_intact", true)) or int(st.get("tanghulu_ammo", 0)) <= 0 or zb.position.x > 900.0:
		return null
	var cd := float(st.get("tanghulu_cd", THROW_CD)) - delta
	st["tanghulu_cd"] = cd
	if cd > 0.0: return null
	var tgt := _find_throw_target(zb)
	if tgt == null: st["tanghulu_cd"] = 0.7; return null
	st["tanghulu_cd"] = THROW_CD; st["tanghulu_windup"] = THROW_WINDUP
	st["tanghulu_aim_id"] = tgt.get_instance_id()
	_play_anim(zb, "throw"); _popup(zb, "糖衣标枪!", Color(1.0, 0.42, 0.30))
	return true

static func on_bite(zb: Node, target: Node) -> void:
	if zb == null or not is_instance_valid(zb) or target == null or not is_instance_valid(target): return
	var st := _state(zb)
	if not bool(st.get("tanghulu_target_intact", true)) or int(st.get("tanghulu_ammo", 0)) > 0: return
	if target.has_method("take_damage"):
		target.call("take_damage", POLE_BONUS_DMG * float(zb.get("custom_dmg_mult")), zb)
	st["tanghulu_pole_hits"] = maxi(0, int(st.get("tanghulu_pole_hits", 4)) - 1)
	if st["tanghulu_pole_hits"] == 0: st["tanghulu_target_intact"] = false; _play_anim(zb, "eat_alt")
	var z2d := zb as Node2D
	if z2d != null and z2d.get_parent() != null and (not z2d.has_method("is_hidden_in_fog") or not bool(z2d.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(z2d.get_parent(), (target as Node2D).position, Color(0.95, 0.78, 0.30, 0.85), 38.0, 0.22)
		_popup(z2d, "草靶重敲!", Color(1.0, 0.84, 0.34))

static func on_damaged(zb: Node, damage_type: String) -> void:
	if zb == null or not is_instance_valid(zb) or not (damage_type in FIRE_TYPES): return
	var st := _state(zb)
	if not bool(st.get("tanghulu_target_intact", true)): return
	st["tanghulu_target_intact"] = false
	st["tanghulu_ammo"] = 0
	st["tanghulu_windup"] = 0.0
	_play_anim(zb, "eat_alt" if bool(zb.get("is_eating")) else "walk_alt")
	var z2d := zb as Node2D
	if z2d != null and z2d.get_parent() != null and (not z2d.has_method("is_hidden_in_fog") or not bool(z2d.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(z2d.get_parent(), z2d.position + Vector2(0.0, -24.0), Color(1.0, 0.48, 0.14, 0.90), 58.0, 0.30)
		_popup(z2d, "草靶烧毁!", Color(1.0, 0.56, 0.18))
	if float(zb.get("current_health")) > 0.0 and zb.has_method("take_damage"):
		zb.call("take_damage", BURN_DISARM_DMG, "normal")
