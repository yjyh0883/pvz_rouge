extends RefCounted
class_name MinimalistCombatHelper

## 极简主义大脑（精英分队）战斗与空位精锐辅助类（严守 <=300 行且零 Autoload 静态引用）

const EMPTY_SLOT_CAP: int = 6
const EMPTY_SLOT_CRIT: float = 0.025
const EMPTY_SLOT_SPEED: float = 0.03

const SHOCKWAVE_BASE_RADIUS: float = 95.0
const SHOCKWAVE_ENH_RADIUS: float = 135.0
const SHOCKWAVE_BASE_RATIO: float = 0.45
const SHOCKWAVE_ENH_RATIO: float = 0.60
const SHOCKWAVE_MAX_TARGETS: int = 4
const SHOCKWAVE_ICD_MS: int = 150
const SHOCKWAVE_FX_ICD_MS: int = 100
const SHOCKWAVE_SLOW_AMT: float = 0.25
const SHOCKWAVE_SLOW_DUR: float = 0.6

const CLEAVE_RADIUS: float = 110.0
const CLEAVE_RATIO: float = 0.70
const CLEAVE_MIN_DMG: float = 30.0
const CLEAVE_MAX_DMG: float = 260.0
const CLEAVE_MAX_TARGETS: int = 3
const CLEAVE_FX_ICD_MS: int = 90

const T3_STACK_CRIT: float = 0.04
const T3_STACK_CRIT_DMG: float = 0.08


static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if (t and t.root) else null


static func _gm(gm: Node = null, rt: Node = null) -> Node:
	if gm != null and is_instance_valid(gm):
		return gm
	if rt != null and is_instance_valid(rt):
		var rgm: Node = rt.get("game_manager") as Node
		if rgm != null and is_instance_valid(rgm):
			return rgm
	var t: = _tree()
	return t.get_first_node_in_group("game_manager") if t else null


static func get_non_carrier_count(gm: Node) -> int:
	if gm == null or not is_instance_valid(gm) or gm.get("grid_manager") == null:
		return 0
	var grid: Node = gm.get("grid_manager") as Node
	if grid == null or not grid.has_method("get_all_plants"):
		return 0
	var cnt: int = 0
	for p_v in (grid.call("get_all_plants") as Array):
		var p: Node = p_v as Node
		if p == null or not is_instance_valid(p):
			continue
		var active_v: Variant = p.get("is_active")
		if active_v != null and not bool(active_v):
			continue
		if not CarrierHelper.is_carrier_plant(p):
			cnt += 1
	return cnt


static func get_empty_slots(gm: Node, rd: Node = null) -> int:
	if gm == null or not is_instance_valid(gm) or gm.get("grid_manager") == null:
		return 0
	var cap: int = BrainLevelTraitService.get_minimalist_plant_cap(_rd(rd))
	return clampi(cap - get_non_carrier_count(gm), 0, EMPTY_SLOT_CAP)


static func get_empty_slot_crit_bonus(gm: Node, rd: Node = null) -> float:
	return float(get_empty_slots(gm, rd)) * EMPTY_SLOT_CRIT


static func get_empty_slot_speed_bonus(gm: Node, rd: Node = null) -> float:
	return float(get_empty_slots(gm, rd)) * EMPTY_SLOT_SPEED


static func get_plant_stack_crit_bonus(plant: Node, rd: Node = null) -> float:
	var r: Node = _rd(rd)
	if plant == null or not is_instance_valid(plant):
		return 0.0
	if BrainTraitService.get_active_brain_id(r) != "minimalist":
		return 0.0
	if not BrainLevelTraitService.has_special(r, "minimalist_cap_plus"):
		return 0.0
	return float(PlantStackService.get_stack_level(plant)) * T3_STACK_CRIT


static func get_plant_stack_crit_dmg_bonus(plant: Node, rd: Node = null) -> float:
	var r: Node = _rd(rd)
	if plant == null or not is_instance_valid(plant):
		return 0.0
	if BrainTraitService.get_active_brain_id(r) != "minimalist":
		return 0.0
	if not BrainLevelTraitService.has_special(r, "minimalist_cap_plus"):
		return 0.0
	return float(PlantStackService.get_stack_level(plant)) * T3_STACK_CRIT_DMG


static func tag_projectile(plant: Node, proj: Node, rd: Node = null) -> void:
	if plant == null or not is_instance_valid(plant) or proj == null or not is_instance_valid(proj):
		return
	var r: Node = _rd(rd)
	if BrainTraitService.get_active_brain_id(r) != "minimalist":
		return
	var st: int = PlantStackService.get_stack_level(plant)
	if st <= 0:
		return
	proj.set_meta("minimalist_stack_lv", st)
	if BrainLevelTraitService.has_special(r, "minimalist_cap_plus"):
		proj.set_meta("bonus_crit", float(proj.get_meta("bonus_crit", 0.0)) + float(st) * T3_STACK_CRIT)
		proj.set_meta("bonus_crit_dmg", float(proj.get_meta("bonus_crit_dmg", 0.0)) + float(st) * T3_STACK_CRIT_DMG)


static func _collect_nearest_targets(tree: SceneTree, origin: Vector2, exclude: Node, radius: float, max_count: int, now_ms: int, icd_meta: String) -> Array[Node2D]:
	var r_sq: float = radius * radius
	var candidates: Array[Dictionary] = []
	for z_v in tree.get_nodes_in_group("zombies"):
		var z: Node2D = z_v as Node2D
		if z == null or not is_instance_valid(z) or z == exclude:
			continue
		if not bool(z.get("is_active")):
			continue
		if icd_meta != "" and int(z.get_meta(icd_meta, 0)) > now_ms:
			continue
		var d_sq: float = z.position.distance_squared_to(origin)
		if d_sq <= r_sq:
			candidates.append({"node": z, "dist_sq": d_sq})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist_sq"]) < float(b["dist_sq"])
	)
	var out: Array[Node2D] = []
	var lim: int = mini(max_count, candidates.size())
	for i: int in range(lim):
		out.append(candidates[i]["node"] as Node2D)
	return out


static func on_crit_hit(rt: Node, source: Node, zombie: Node) -> void:
	if rt == null or not is_instance_valid(rt) or str(rt.get("brain_id")) != "minimalist":
		return
	if zombie == null or not is_instance_valid(zombie) or not (zombie is Node2D):
		return
	var tree: SceneTree = rt.get_tree()
	if tree == null:
		return
	var rd: Node = _rd()
	var origin: Vector2 = (zombie as Node2D).position
	var stack_lv: int = 0
	var is_plant_src: bool = source != null and is_instance_valid(source) and source.has_method("get_effective_stat")
	if source != null and is_instance_valid(source):
		stack_lv = PlantStackService.get_stack_level(source) if is_plant_src else int(source.get_meta("minimalist_stack_lv", 0))
	var enhanced: bool = BrainLevelTraitService.has_special(rd, "minimalist_stack") and stack_lv >= 2
	var radius: float = SHOCKWAVE_ENH_RADIUS if enhanced else SHOCKWAVE_BASE_RADIUS
	var ratio: float = SHOCKWAVE_ENH_RATIO if enhanced else SHOCKWAVE_BASE_RATIO
	var base_hit: float = 40.0
	if is_plant_src:
		base_hit = float(source.call("get_effective_stat", "attack_damage")) * (BrainTraitService.get_crit_dmg_mult(true, rd) + get_plant_stack_crit_dmg_bonus(source, rd))
	elif source != null and is_instance_valid(source) and source.get("damage") != null:
		var crit_mult: float = 1.0 if bool(source.get_meta("gold_bullet", false)) else (BrainTraitService.get_crit_dmg_mult(true, rd) + float(source.get_meta("bonus_crit_dmg", 0.0)))
		base_hit = float(source.get("damage")) * crit_mult
	var splash_dmg: float = maxf(6.0, base_hit * ratio)
	var now_ms: int = BattleClock.now_ms()
	var targets: Array[Node2D] = _collect_nearest_targets(tree, origin, zombie, radius, SHOCKWAVE_MAX_TARGETS, now_ms, "_mini_crit_splash_ms")
	if targets.is_empty():
		return
	var apply_slow: bool = BrainLevelTraitService.has_special(rd, "minimalist_cap_plus")
	for z: Node2D in targets:
		z.set_meta("_mini_crit_splash_ms", now_ms + SHOCKWAVE_ICD_MS)
		z.call("take_damage", splash_dmg, "normal", false)
		if apply_slow and is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("apply_slow"):
			z.call("apply_slow", SHOCKWAVE_SLOW_AMT, SHOCKWAVE_SLOW_DUR, "tactical")
	if now_ms >= int(rt.get_meta("_mini_sw_fx_ms", 0)):
		rt.set_meta("_mini_sw_fx_ms", now_ms + SHOCKWAVE_FX_ICD_MS)
		var fx_parent: Node = _gm(null, rt)
		if fx_parent == null:
			fx_parent = rt.get_parent()
		if fx_parent != null:
			FeedbackFX.spawn_ring_burst(fx_parent, origin, Color(1.0, 0.86, 0.25, 0.82), radius, 0.22)


static func on_zombie_killed(rt: Node, gm: Node, zombie: Node) -> void:
	if rt == null or not is_instance_valid(rt) or str(rt.get("brain_id")) != "minimalist":
		return
	if zombie == null or not is_instance_valid(zombie) or not (zombie is Node2D):
		return
	if bool(rt.get_meta("_in_mini_cleave", false)):
		return
	var rd: Node = _rd()
	if not BrainLevelTraitService.has_special(rd, "minimalist_cap"):
		return
	var tree: SceneTree = rt.get_tree()
	if tree == null:
		return
	var overkill: float = maxf(0.0, -float(zombie.get("current_health")))
	var cleave_dmg: float = clampf(overkill * CLEAVE_RATIO, CLEAVE_MIN_DMG, CLEAVE_MAX_DMG)
	var origin: Vector2 = (zombie as Node2D).position
	var now_ms: int = BattleClock.now_ms()
	var targets: Array[Node2D] = _collect_nearest_targets(tree, origin, zombie, CLEAVE_RADIUS, CLEAVE_MAX_TARGETS, now_ms, "")
	if targets.is_empty():
		return
	rt.set_meta("_in_mini_cleave", true)
	for z: Node2D in targets:
		if not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var dmg: float = cleave_dmg * (0.5 if bool(z.get("is_boss")) else 1.0)
		z.call("take_damage", dmg, "normal", false)
	rt.set_meta("_in_mini_cleave", false)
	if now_ms >= int(rt.get_meta("_mini_cleave_fx_ms", 0)):
		rt.set_meta("_mini_cleave_fx_ms", now_ms + CLEAVE_FX_ICD_MS)
		var fx_parent: Node = _gm(gm, rt)
		if fx_parent == null:
			fx_parent = rt.get_parent()
		if fx_parent != null:
			FeedbackFX.spawn_ring_burst(fx_parent, origin, Color(1.0, 0.68, 0.22, 0.85), CLEAVE_RADIUS, 0.24)
