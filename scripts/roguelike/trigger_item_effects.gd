extends RefCounted
class_name TriggerItemEffects

## Batch 4 触发器饰品核心状态与规则（零 Autoload 静态引用）

const FAST_ROOTS_ID := "fast_roots"; const FAST_ROOTS_SUN := 225; const FAST_ROOTS_REBATE := 25
const FAST_ROOTS_DUR_MS := 5000; const FAST_ROOTS_SPD := 0.18
const NOZZLE_ID := "pressure_nozzle"; const NOZZLE_SUN := 250
const SUN_TRIGGER_ICD_MS := 4000; const QUICK_SHOVEL_WINDOW_MS := 6000
const IRON_POT_ID := "iron_pot"; const IRON_POT_DMG_MULT := 1.16; const IRON_POT_SPD_MULT := 1.08; const IRON_POT_BITE_MULT := 0.85
const SEED_POUCH_ID := "seed_pouch"; const SEED_POUCH_SPD_MULT := 1.12; const SEED_POUCH_SUN_MULT := 1.12
const CLOVER_ID := "lucky_clover"; const CLOVER_DUR_MS := 8000; const CLOVER_CRIT := 0.15
const RACK_ID := "tactical_rack"; const RACK_DUR_MS := 5000; const RACK_DMG := 0.16; const RACK_SPD := 0.12
const HEAVY_PEA_ID := "heavy_pea"; const HEAVY_PEA_PERIOD := 5; const HEAVY_PEA_STACK_PERIOD := 4
const HEAVY_PEA_DMG_MULT := 1.35; const HEAVY_PEA_KB_PX := 20.0
const WISDOM_ID := "tree_wisdom_food"; const WISDOM_UP_GOLD := 18; const WISDOM_UP_CELLS := 20
const WISDOM_SUN_PER_UP := 25; const WISDOM_SUN_CAP := 75; const WISDOM_SUN_KEY := "wisdom_upgrade_next_sun"

static var _sun_spent_acc: Dictionary = {}
static var _icd_until_ms: Dictionary = {}
static var _buff_until_ms: Dictionary = {}


static func _tree() -> SceneTree:
	var ml: MainLoop = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var t: SceneTree = _tree()
	return t.root.get_node_or_null("RunData") if (t != null and t.root != null) else null


static func _has(item_id: String, rd: Node = null) -> bool:
	return ItemRelicBonusHelper.has_item(item_id, rd)


static func _count(item_id: String, rd: Node = null) -> int:
	if IZombieMode.is_active():
		return 0
	var r: Node = _rd(rd)
	if r == null:
		return 0
	var items_v: Variant = r.get("owned_items")
	if not (items_v is Array):
		return 0
	var cnt: int = 0
	for ov: Variant in (items_v as Array):
		if str(ov) == item_id:
			cnt += 1
	return cnt


static func reset_wave_counters() -> void:
	_sun_spent_acc.clear(); _icd_until_ms.clear(); _buff_until_ms.clear()


static func is_icd_ready(key: String, now_ms: int = -1) -> bool:
	return (BattleClock.now_ms() if now_ms < 0 else now_ms) >= int(_icd_until_ms.get(key, -1))


static func stamp_icd(key: String, dur_ms: int, now_ms: int = -1) -> void:
	_icd_until_ms[key] = (BattleClock.now_ms() if now_ms < 0 else now_ms) + dur_ms


static func set_buff_until(key: String, dur_ms: int, now_ms: int = -1) -> void:
	_buff_until_ms[key] = (BattleClock.now_ms() if now_ms < 0 else now_ms) + dur_ms


static func get_sun_spent_acc(item_id: String) -> int:
	return int(_sun_spent_acc.get(item_id, 0))


static func on_plant_placed(gm: Node, plant: Node, _plant_pd: Resource, anchor: Vector2i, eff_cost: int, rd: Node = null) -> Dictionary:
	if IZombieMode.is_active() or eff_cost <= 0 or plant == null or not is_instance_valid(plant) or EnvAdaptItemEffects.is_temp_carrier(plant):
		return {}
	var now_ms: int = BattleClock.now_ms()
	plant.set_meta("trigger_sun_spent", eff_cost); plant.set_meta("trigger_placed_ms", now_ms)
	var res: Dictionary = {}
	for pair_v: Variant in [[FAST_ROOTS_ID, FAST_ROOTS_SUN], [NOZZLE_ID, NOZZLE_SUN]]:
		var pair: Array = pair_v as Array; var iid: String = str(pair[0]); var thresh: int = int(pair[1])
		if not _has(iid, rd): continue
		var acc: int = int(_sun_spent_acc.get(iid, 0)) + eff_cost
		if acc >= thresh:
			if is_icd_ready(iid, now_ms):
				_sun_spent_acc[iid] = mini(acc - thresh, thresh - 1); stamp_icd(iid, SUN_TRIGGER_ICD_MS, now_ms)
				if iid == FAST_ROOTS_ID:
					set_buff_until(FAST_ROOTS_ID, FAST_ROOTS_DUR_MS, now_ms)
					TriggerItemCombat.fire_fast_roots_surge(gm, anchor, FAST_ROOTS_REBATE); res["fast_roots"] = true
				elif iid == NOZZLE_ID:
					res["pressure_nozzle"] = true; res["nozzle_hits"] = TriggerItemCombat.fire_pressure_nozzle_wave(gm, anchor)
			else:
				_sun_spent_acc[iid] = mini(acc, thresh)
		else:
			_sun_spent_acc[iid] = acc
	return res


static func on_plant_shoveled(_gm: Node, plant: Node, _grid_pos: Vector2i, refund: int = 0) -> int:
	if IZombieMode.is_active() or plant == null or not is_instance_valid(plant):
		return 0
	var spent: int = int(plant.get_meta("trigger_sun_spent", 0))
	var placed_ms: int = int(plant.get_meta("trigger_placed_ms", -999999))
	var deduct: int = spent if (spent > 0 and (BattleClock.now_ms() - placed_ms) < QUICK_SHOVEL_WINDOW_MS) else maxi(0, refund)
	if deduct <= 0:
		return 0
	for k: Variant in _sun_spent_acc.keys():
		var ks: String = str(k)
		_sun_spent_acc[ks] = maxi(0, int(_sun_spent_acc[ks]) - deduct)
	return deduct


static func _plant_occupies_cell(cell: Node, plant: Node) -> bool:
	if cell == null:
		return false
	return cell.get("current_plant") == plant or cell.get("carrier_plant") == plant or cell.get("shell_plant") == plant


static func _has_orthogonal_neighbor(plant: Node, wanted_tags: Array[String], any_other: bool = false) -> bool:
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var grid: Node = plant.get_tree().get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("get_cell"):
		return false
	var gp: Vector2i = gp_v as Vector2i
	if not _plant_occupies_cell(grid.call("get_cell", gp.y, gp.x) as Node, plant):
		return false
	var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for d: Vector2i in dirs:
		var nc: Node = grid.call("get_cell", gp.y + d.y, gp.x + d.x) as Node
		if nc == null:
			continue
		var occupants: Array = [nc.get("current_plant"), nc.get("carrier_plant"), nc.get("shell_plant")]
		for nv: Variant in occupants:
			if nv == null or not is_instance_valid(nv) or nv == plant:
				continue
			var n: Node = nv as Node
			if n == null or not bool(n.get("is_active")):
				continue
			if any_other:
				return true
			var npd: Resource = n.get("plant_data") as Resource
			var tags_v: Variant = npd.get("tags") if npd != null else null
			if tags_v is Array:
				var tags: Array = tags_v as Array
				for wt: String in wanted_tags:
					if wt in tags:
						return true
	return false


static func get_plant_stat_mult(plant: Node, stat: String, rd: Node = null) -> float:
	if IZombieMode.is_active() or plant == null or not plant.is_inside_tree():
		return 1.0
	var m: float = 1.0
	if _has(IRON_POT_ID, rd) and (stat in ["attack_damage", "explosion_damage", "attack_cooldown"]):
		if _has_orthogonal_neighbor(plant, ["defender", "carrier"] as Array[String], false):
			if stat == "attack_cooldown":
				m /= IRON_POT_SPD_MULT
			else:
				m *= IRON_POT_DMG_MULT
	if _has(SEED_POUCH_ID, rd) and (stat in ["attack_cooldown", "sun_production"]):
		var pd: Resource = plant.get("plant_data") as Resource
		var tags_v: Variant = pd.get("tags") if pd != null else null
		var is_prod: bool = (tags_v is Array) and ("producer" in (tags_v as Array))
		if stat == "sun_production" and is_prod:
			if _has_orthogonal_neighbor(plant, [] as Array[String], true):
				m *= SEED_POUCH_SUN_MULT
		elif stat == "attack_cooldown" and not is_prod:
			if _has_orthogonal_neighbor(plant, ["producer"] as Array[String], false):
				m /= SEED_POUCH_SPD_MULT
	return m


static func get_bite_taken_mult(plant: Node, rd: Node = null) -> float:
	if IZombieMode.is_active() or plant == null or not plant.is_inside_tree() or not _has(IRON_POT_ID, rd):
		return 1.0
	return IRON_POT_BITE_MULT if _has_orthogonal_neighbor(plant, ["defender", "carrier"] as Array[String], false) else 1.0


static func get_live_stat_bonuses(rd: Node = null) -> Dictionary:
	var dmg: float = 0.0
	var spd: float = 0.0
	var crit: float = 0.0
	if not IZombieMode.is_active():
		var now_ms: int = BattleClock.now_ms()
		if int(_buff_until_ms.get(FAST_ROOTS_ID, -1)) > now_ms and _has(FAST_ROOTS_ID, rd):
			spd += FAST_ROOTS_SPD
		if int(_buff_until_ms.get(CLOVER_ID, -1)) > now_ms and _has(CLOVER_ID, rd):
			crit += CLOVER_CRIT
		if int(_buff_until_ms.get(RACK_ID, -1)) > now_ms and _has(RACK_ID, rd):
			dmg += RACK_DMG
			spd += RACK_SPD
	return {"damage_pct": dmg, "attack_speed_pct": spd, "crit_chance": crit}


static func tag_shot_projectile(plant: Node, proj: Node, rd: Node = null) -> bool:
	if IZombieMode.is_active() or plant == null or proj == null:
		return false
	var copies: int = _count(HEAVY_PEA_ID, rd)
	if copies <= 0:
		return false
	var period: int = HEAVY_PEA_STACK_PERIOD if copies >= 2 else HEAVY_PEA_PERIOD
	var cnt: int = int(plant.get_meta("heavy_pea_shot_cnt", 0)) + 1
	plant.set_meta("heavy_pea_shot_cnt", cnt)
	if cnt % period != 0:
		return false
	proj.set("damage", float(proj.get("damage")) * HEAVY_PEA_DMG_MULT)
	proj.set_meta("heavy_pea_empower", true)
	if proj is Node2D:
		var p2d: Node2D = proj as Node2D
		p2d.scale *= 1.16
		p2d.modulate = Color(1.22, 1.06, 0.72, 1.0)
	return true


static func on_projectile_hit(proj: Node, zombie: Node) -> void:
	if IZombieMode.is_active() or proj == null or zombie == null or not is_instance_valid(zombie):
		return
	if not bool(proj.get_meta("heavy_pea_empower", false)):
		return
	if bool(zombie.get("is_active")):
		var zch: Script = load("res://scripts/zombies/zombie_control_helper.gd") as Script
		if zch != null:
			zch.call("apply_controlled_knockback", zombie, HEAVY_PEA_KB_PX)
	if proj.get_parent() != null and zombie is Node2D:
		FeedbackFX.spawn_hit_spark(proj.get_parent(), (zombie as Node2D).position + Vector2(0.0, -14.0), Color(1.0, 0.84, 0.34))


static func on_plant_tier_upgraded(rd: Node, plant_id: String = "") -> Dictionary:
	var r: Node = _rd(rd)
	if r == null or not _has(WISDOM_ID, r):
		return {}
	if r.has_method("add_gold"):
		r.call("add_gold", WISDOM_UP_GOLD)
	var bc_added: int = 0
	if r.has_method("add_brain_cells"):
		var bc_res: Variant = r.call("add_brain_cells", WISDOM_UP_CELLS)
		bc_added = int((bc_res as Dictionary).get("added", WISDOM_UP_CELLS)) if bc_res is Dictionary else WISDOM_UP_CELLS
	var mods: Dictionary = RunModifierHelper.get_mods(r)
	var prev_sun: int = int(mods.get(WISDOM_SUN_KEY, 0))
	var next_sun: int = mini(WISDOM_SUN_CAP, prev_sun + WISDOM_SUN_PER_UP)
	mods[WISDOM_SUN_KEY] = next_sun
	return {"gold": WISDOM_UP_GOLD, "cells": bc_added, "stored_sun": next_sun, "plant_id": plant_id}


static func consume_wisdom_start_sun(rd: Node) -> int:
	var r: Node = _rd(rd)
	if r == null:
		return 0
	var mods: Dictionary = RunModifierHelper.get_mods(r)
	var bonus: int = int(mods.get(WISDOM_SUN_KEY, 0))
	if bonus > 0:
		mods[WISDOM_SUN_KEY] = 0
	return maxi(0, bonus)
