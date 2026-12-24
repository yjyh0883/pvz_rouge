extends RefCounted
class_name EnvAdaptItemEffects

## V2 地形与天气适应饰品运行时（折叠栽培篮/根系加固带/气象护棚/四季嫁接针转发；零 Autoload 静态引用）

const ITEM_IDS: Array[String] = ["folding_planter", "root_brace_belt", "storm_canopy", "seasonal_graft_needle"]
const MAX_TRINKET_ENV_REDUCTION := 0.45
const PLANTER_MAX_CHARGES := 3
const PLANTER_SUN_COST := 25
const PLANTER_HP_RATIO := 0.75
const BRACE_REFUND_MAX := 2
const BRACE_REFUND_SUN := 15
const BRACE_SHIELD_HP := 180.0
const BRACE_ECO_REDUCTION := 0.35
const CANOPY_ECO_REDUCTION := 0.30
const CANOPY_MAX_TARGETS := 4
const CANOPY_DURATION_MS := 15000
const CANOPY_HEAL_RATIO := 0.15
const CANOPY_PENALTY_REDUCTION := 0.40
const GRAFT_MOD_KEY := SeasonalGraftHelper.GRAFT_MOD_KEY
const GRAFT_PENALTY_REDUCTION := SeasonalGraftHelper.GRAFT_PENALTY_REDUCTION

static var wave_planter_used: int = 0
static var wave_brace_refunds: int = 0
static var wave_canopy_count: int = 0
static var wave_graft_count: int:
	get: return SeasonalGraftHelper.wave_graft_count
	set(v): SeasonalGraftHelper.wave_graft_count = v
static var wave_graft_anchor_used: bool:
	get: return SeasonalGraftHelper.wave_graft_anchor_used
	set(v): SeasonalGraftHelper.wave_graft_anchor_used = v


static func _dr() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("DataRegistry") if t != null else null


static func is_env_adapt_item(iid: String) -> bool:
	return iid in ITEM_IDS


static func has_item(iid: String, rd: Node = null) -> bool:
	return ItemRelicBonusHelper.has_item(iid, rd)


static func is_temp_carrier(p: Node) -> bool:
	return p != null and is_instance_valid(p) and bool(p.get_meta("temp_carrier", false))


static func reset_wave_counters() -> void:
	wave_planter_used = 0
	wave_brace_refunds = 0
	wave_canopy_count = 0
	SeasonalGraftHelper.reset_wave_counters()


static func get_planter_remaining(rd: Node = null) -> int:
	return maxi(0, PLANTER_MAX_CHARGES - wave_planter_used) if has_item("folding_planter", rd) else 0


static func has_normal_carrier_under(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
		return false
	if str(plant.get("carrier_id")) == "":
		return false
	var grid := plant.get_tree().get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("get_cell"):
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var cell := grid.call("get_cell", (gp_v as Vector2i).y, (gp_v as Vector2i).x) as Node
	if cell == null:
		return false
	var car := cell.get("carrier_plant") as Node
	return car != null and is_instance_valid(car) and bool(car.get("is_active")) and car != plant and not is_temp_carrier(car)


static func resolve_emergency_carrier_id(grid: Node, env: Node, gp: Vector2i) -> String:
	if grid == null or not grid.has_method("get_cell") or gp.x < 0 or gp.y < 0:
		return ""
	var cell := grid.call("get_cell", gp.y, gp.x) as Node
	if cell == null or not bool(cell.get("is_available")) or bool(cell.call("has_carrier")):
		return ""
	var terrain := int(cell.get("terrain_type"))
	if terrain == TerrainRule.TerrainType.GRAVE:
		return ""
	var plv := int((env.call("get_cell_eco", gp.y, gp.x) as Dictionary).get("puddle_level", 0)) if (env != null and env.has_method("get_cell_eco")) else 0
	var cid := "lily_pad" if (terrain == TerrainRule.TerrainType.WATER or plv >= 2) else "flower_pot"
	var dr := _dr()
	var pd := dr.call("get_plant", cid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	return cid if (pd != null and CarrierHelper.can_place_in_cell(cell, pd)) else ""


static func try_deploy_temp_carrier(gm: Node, grid_pos: Vector2i, rd: Node = null) -> Dictionary:
	if gm == null or not has_item("folding_planter", rd):
		return {"ok": false, "reason": "未持有折叠栽培篮"}
	if get_planter_remaining(rd) <= 0:
		return {"ok": false, "reason": "本场栽培篮次数已用尽"}
	var grid := gm.get("grid_manager") as Node
	var cid := resolve_emergency_carrier_id(grid, gm.get("environment_controller") as Node, grid_pos)
	if cid == "":
		return {"ok": false, "reason": "该格无法放置临时载体"}
	var dr := _dr()
	var pd := dr.call("get_plant", cid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	var scene := load("res://scenes/plants/%s.tscn" % cid) as PackedScene
	if pd == null or scene == null:
		return {"ok": false, "reason": "载体资源加载失败"}
	if not bool(gm.call("spend_sun", PLANTER_SUN_COST)):
		return {"ok": false, "reason": "阳光不足（需要 %d）" % PLANTER_SUN_COST}
	var cell := grid.call("get_cell", grid_pos.y, grid_pos.x) as Node
	var plant := scene.instantiate() as Node2D
	plant.set_meta("temp_carrier", true)
	plant.call("setup", pd, 1, int(cell.get("terrain_type")) if cell != null else 0, 0)
	if not bool(grid.call("place_plant", plant, grid_pos.y, grid_pos.x)):
		BattleSunService.grant_refund(PLANTER_SUN_COST)
		plant.queue_free()
		return {"ok": false, "reason": "放置临时载体失败"}
	gm.add_child(plant)
	var scaled_hp := maxf(1.0, float(plant.get("max_effective_health")) * PLANTER_HP_RATIO)
	plant.set("max_effective_health", scaled_hp)
	plant.set("current_health", scaled_hp)
	if plant.has_method("_update_health_bar"): plant.call("_update_health_bar")
	if plant.has_method("set_tint_factor"): plant.call("set_tint_factor", "temp_carrier", Color(0.86, 0.96, 1.0))
	wave_planter_used += 1
	var cname := "临时浮筏" if cid == "lily_pad" else "临时花盆"
	FeedbackFX.spawn_ring_burst(gm, plant.position, Color(0.55, 0.92, 1.0, 0.85), 46.0, 0.25)
	FeedbackFX.spawn_floating_text(gm, plant.position + Vector2(0, -34), "%s (余%d)" % [cname, get_planter_remaining(rd)], Color(0.75, 0.95, 1.0), 14)
	Sfx.play("plant_place", 0.05)
	return {"ok": true, "carrier_id": cid, "plant": plant, "remaining": get_planter_remaining(rd)}


static func absorb_root_brace_shield(plant: Node, amount: float) -> float:
	if plant == null or not is_instance_valid(plant) or amount <= 0.0:
		return amount
	var sh := float(plant.get_meta("_root_brace_shield", 0.0))
	if sh <= 0.0:
		return amount
	var absorbed := minf(amount, sh)
	plant.set_meta("_root_brace_shield", sh - absorbed)
	return amount - absorbed


static func _grant_brace_shield(plant: Node, gm: Node) -> void:
	if plant == null or not is_instance_valid(plant) or not bool(plant.get("is_active")) or bool(plant.get_meta("_root_brace_shield_granted", false)):
		return
	var pd := plant.get("plant_data") as PlantData
	if pd == null or CarrierHelper.is_carrier_data(pd) or CellSlotHelper.is_shell_data(pd) or pd.plant_type == "bomber":
		return
	plant.set_meta("_root_brace_shield_granted", true)
	plant.set_meta("_root_brace_shield", BRACE_SHIELD_HP)
	if gm != null and plant is Node2D and plant.is_inside_tree():
		FeedbackFX.spawn_ring_burst(gm, (plant as Node2D).position, Color(0.45, 0.96, 0.62, 0.8), 44.0, 0.24)
		FeedbackFX.spawn_floating_text(gm, (plant as Node2D).position + Vector2(0, -40), "+%d根盾" % int(BRACE_SHIELD_HP), Color(0.58, 1.0, 0.68), 13)


static func is_canopy_active(plant: Node) -> bool:
	return plant != null and is_instance_valid(plant) and int(plant.get_meta("_storm_canopy_until_ms", -1)) > BattleClock.now_ms()


static func tick_plant(plant: Node) -> void:
	if plant != null and is_instance_valid(plant) and plant.has_meta("_storm_canopy_until_ms") and not is_canopy_active(plant):
		plant.remove_meta("_storm_canopy_until_ms")
		if plant.has_method("clear_tint_factor"):
			plant.call("clear_tint_factor", "storm_canopy")


static func resolve_eco_damage(plant: Node, raw_amount: float, kind: String, rd: Node = null) -> float:
	if plant == null or raw_amount <= 0.0:
		return raw_amount
	var is_dot := kind in ["water", "heat", "cold", "eco"]
	if is_canopy_active(plant) and is_dot:
		return 0.0
	if has_item("storm_canopy", rd) and not bool(plant.get_meta("_storm_canopy_triggered", false)) and wave_canopy_count < CANOPY_MAX_TARGETS:
		wave_canopy_count += 1
		plant.set_meta("_storm_canopy_triggered", true)
		plant.set_meta("_storm_canopy_until_ms", BattleClock.now_ms() + CANOPY_DURATION_MS)
		if plant.has_method("heal_eco"): plant.call("heal_eco", float(plant.get("max_effective_health")) * CANOPY_HEAL_RATIO)
		if plant.has_method("set_tint_factor"): plant.call("set_tint_factor", "storm_canopy", Color(0.84, 0.98, 0.94))
		if plant is Node2D and plant.get_parent() != null:
			FeedbackFX.spawn_ring_burst(plant.get_parent(), (plant as Node2D).position, Color(0.42, 0.95, 0.85, 0.85), 50.0, 0.28)
			FeedbackFX.spawn_floating_text(plant.get_parent(), (plant as Node2D).position + Vector2(0, -48), "气象护棚 15s!", Color(0.55, 1.0, 0.88), 14)
		if is_dot: return 0.0
	var keep := 1.0
	if has_item("storm_canopy", rd): keep *= (1.0 - CANOPY_ECO_REDUCTION)
	if has_item("root_brace_belt", rd) and has_normal_carrier_under(plant): keep *= (1.0 - BRACE_ECO_REDUCTION)
	return raw_amount * maxf(1.0 - MAX_TRINKET_ENV_REDUCTION, keep)


static func _get_penalty_reduction(plant: Node, kind: String) -> float:
	var keep := 1.0
	if is_canopy_active(plant) and kind in ["cold", "heat"]: keep *= (1.0 - CANOPY_PENALTY_REDUCTION)
	if is_grafted_plant(plant) and kind in ["cold", "heat", "puddle"]: keep *= (1.0 - GRAFT_PENALTY_REDUCTION)
	return minf(MAX_TRINKET_ENV_REDUCTION, 1.0 - keep)


static func adjust_penalty_mult(plant: Node, raw_mult: float, kind: String) -> float:
	return raw_mult if raw_mult >= 1.0 else (1.0 - (1.0 - raw_mult) * (1.0 - _get_penalty_reduction(plant, kind)))


static func adjust_cold_speed_mult(plant: Node, raw_mult: float) -> float:
	return WeatherTrinketHelper.adjust_cold_speed_mult(raw_mult) if WeatherTrinketHelper.has_item("frost_thermos") else adjust_penalty_mult(plant, raw_mult, "cold")


static func adjust_interval_penalty(plant: Node, raw_mult: float, kind: String) -> float:
	return raw_mult if raw_mult <= 1.0 else (1.0 + (raw_mult - 1.0) * (1.0 - _get_penalty_reduction(plant, kind)))


static func get_frostbite_delay(plant: Node) -> float:
	return WeatherTrinketHelper.get_frostbite_delay() * (2.0 if is_grafted_plant(plant) else 1.0)


static func on_plant_placed(gm: Node, plant: Node, plant_pd: Resource, cell: Node, rd: Node = null) -> Dictionary:
	var out := {"halve_card_cd": false}
	if gm == null or plant == null or plant_pd == null or is_temp_carrier(plant):
		return out
	var pd := plant_pd as PlantData
	var is_carrier := pd != null and CarrierHelper.is_carrier_data(pd)
	var is_shell := pd != null and CellSlotHelper.is_shell_data(pd)
	var top := cell.get("current_plant") as Node if cell != null else null
	var on_normal := has_normal_carrier_under(plant)
	if has_item("root_brace_belt", rd):
		if is_carrier:
			if wave_brace_refunds < BRACE_REFUND_MAX:
				wave_brace_refunds += 1
				BattleSunService.grant_refund(BRACE_REFUND_SUN)
				if plant is Node2D:
					FeedbackFX.spawn_floating_text(gm, (plant as Node2D).position + Vector2(0, -32), "+%d☀" % BRACE_REFUND_SUN, Color(0.65, 1.0, 0.58), 14)
			if top != null and top != plant: _grant_brace_shield(top, gm)
		elif not is_shell and on_normal:
			_grant_brace_shield(plant, gm)
	if has_item("seasonal_graft_needle", rd):
		out["halve_card_cd"] = SeasonalGraftHelper.on_plant_placed(gm, plant, pd, is_carrier, top, on_normal, rd)
	return out


static func is_graft_eligible_plant(pd: Resource) -> bool: return SeasonalGraftHelper.is_graft_eligible_plant(pd)
static func get_eligible_graft_ids(rd: Node = null, allowed_ids: Array = []) -> Array[String]: return SeasonalGraftHelper.get_eligible_graft_ids(rd, allowed_ids)
static func get_graft_target_id(rd: Node = null, allowed_ids: Array = []) -> String: return SeasonalGraftHelper.get_graft_target_id(rd, allowed_ids)
static func cycle_graft_target(rd: Node = null, allowed_ids: Array = []) -> String: return SeasonalGraftHelper.cycle_graft_target(rd, allowed_ids)
static func is_grafted_plant(plant: Node) -> bool: return SeasonalGraftHelper.is_grafted_plant(plant)
static func is_adverse_env_for_graft(plant: Node) -> bool: return SeasonalGraftHelper.is_adverse_env_for_graft(plant)
static func get_plant_stat_mult(plant: Node, stat: String) -> float: return SeasonalGraftHelper.get_plant_stat_mult(plant, stat)
static func adjust_scorch_dps(plant: Node, burn_dps: float, dt: float) -> float: return SeasonalGraftHelper.adjust_scorch_dps(plant, burn_dps, dt)
