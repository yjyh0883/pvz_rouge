extends RefCounted
class_name SeasonalGraftHelper

## 四季嫁接针（史诗）独立运行时助手（零 Autoload 静态引用）

const GRAFT_MAX_PLANTS := 4
const GRAFT_PENALTY_REDUCTION := 0.45
const GRAFT_ADV_DMG_MULT := 1.15
const GRAFT_ADV_SPD_MULT := 1.10
const GRAFT_ANCHOR_REFUND_SUN := 50
const GRAFT_HEAT_DELAY := 10.0
const GRAFT_MOD_KEY := "seasonal_graft_plant_id"
const GRAFT_NEIGHBOR_IDS: Array[String] = ["torchwood", "snow_pea", "winter_melon", "ice_shroom", "umbrella_leaf", "plantern"]
const ADVERSE_PRESETS: Array[String] = [
	"pool", "pool_canal", "roof", "scorch_roof", "ice_lanes", "frost_basin", "frozen_lake",
	"lava_rift", "graves", "cursed_crypt", "pansidong_cavern", "baiguling_ridge",
]

static var wave_graft_count: int = 0
static var wave_graft_anchor_used: bool = false


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _rd(rd: Node = null) -> Node:
	if rd != null and is_instance_valid(rd):
		return rd
	var t := _tree()
	return t.root.get_node_or_null("RunData") if t != null else null


static func _dr() -> Node:
	var t := _tree()
	return t.root.get_node_or_null("DataRegistry") if t != null else null


static func reset_wave_counters() -> void:
	wave_graft_count = 0
	wave_graft_anchor_used = false


static func is_graft_eligible_plant(pd: Resource) -> bool:
	if pd == null:
		return false
	var pid := str(pd.get("plant_id"))
	var ptype := str(pd.get("plant_type"))
	if pid == "" or pid == "imitater" or ptype in ["bomber", "mimic"]:
		return false
	var p_data := pd as PlantData
	if p_data == null:
		return false
	return not CarrierHelper.is_carrier_data(p_data) and not CellSlotHelper.is_shell_data(p_data)


static func get_eligible_graft_ids(rd: Node = null, allowed_ids: Array = []) -> Array[String]:
	var r := _rd(rd)
	var dr := _dr()
	var out: Array[String] = []
	if r == null or dr == null:
		return out
	var src: Array = allowed_ids if not allowed_ids.is_empty() else (r.get("deck") as Array if r.get("deck") is Array else [])
	for item in src:
		var pid := str((item as Dictionary).get("plant_id", "")) if item is Dictionary else str(item)
		if pid == "" or (pid in out):
			continue
		var pd := dr.call("get_plant", pid) as PlantData
		if is_graft_eligible_plant(pd):
			out.append(pid)
	return out


static func get_graft_target_id(rd: Node = null, allowed_ids: Array = []) -> String:
	var r := _rd(rd)
	if r == null:
		return ""
	var cands := get_eligible_graft_ids(r, allowed_ids)
	if cands.is_empty():
		return ""
	var saved := str(RunModifierHelper.get_mods(r).get(GRAFT_MOD_KEY, ""))
	if saved in cands:
		return saved
	var dr := _dr()
	var pick := cands[0]
	for cid in cands:
		var pd := dr.call("get_plant", cid) as PlantData if dr != null else null
		if pd != null and pd.plant_type == "attacker":
			pick = cid
			break
	RunModifierHelper.set_mod(r, GRAFT_MOD_KEY, pick)
	return pick


static func cycle_graft_target(rd: Node = null, allowed_ids: Array = []) -> String:
	var r := _rd(rd)
	var cands := get_eligible_graft_ids(r, allowed_ids)
	if r == null or cands.is_empty():
		return ""
	var cur := get_graft_target_id(r, allowed_ids)
	var nxt := cands[(cands.find(cur) + 1) % cands.size()]
	RunModifierHelper.set_mod(r, GRAFT_MOD_KEY, nxt)
	return nxt


static func is_grafted_plant(plant: Node) -> bool:
	return plant != null and is_instance_valid(plant) and bool(plant.get_meta("_seasonal_grafted", false))


static func is_adverse_env_for_graft(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if int(plant.get("cell_terrain")) in [TerrainRule.TerrainType.WATER, TerrainRule.TerrainType.ICE, TerrainRule.TerrainType.LAVA_TILE]:
		return true
	if not plant.is_inside_tree():
		return false
	var t := plant.get_tree()
	var env := t.get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_weather_state"):
		var ws := env.call("get_weather_state") as Dictionary
		if str(ws.get("primary", "clear")) != "clear" or str(ws.get("overlay", "none")) != "none":
			return true
	var gm := t.get_first_node_in_group("game_manager")
	return gm != null and (str(gm.get_meta("active_terrain_preset", "")) in ADVERSE_PRESETS)


static func get_plant_stat_mult(plant: Node, stat: String) -> float:
	if not is_grafted_plant(plant):
		return 1.0
	var m := 1.0
	if is_adverse_env_for_graft(plant):
		if stat in ["attack_damage", "explosion_damage"]:
			m *= GRAFT_ADV_DMG_MULT
		elif stat == "attack_cooldown":
			m /= GRAFT_ADV_SPD_MULT
	if stat == "attack_cooldown" and int(plant.get("cell_terrain")) == TerrainRule.TerrainType.ICE and str(plant.get("carrier_id")) != "flower_pot":
		m *= 0.90 / (1.0 - 0.10 * (1.0 - GRAFT_PENALTY_REDUCTION))
	return m


static func adjust_scorch_dps(plant: Node, burn_dps: float, dt: float) -> float:
	if not is_grafted_plant(plant):
		return burn_dps
	var exp_t := float(plant.get_meta("_eco_heat_exposure", 0.0)) + dt
	plant.set_meta("_eco_heat_exposure", exp_t)
	return burn_dps if exp_t >= GRAFT_HEAT_DELAY else 0.0


static func _has_graft_neighbor(gm: Node, plant: Node) -> bool:
	var grid := gm.get("grid_manager") as Node if gm != null else null
	if grid == null or not grid.has_method("get_all_plants"):
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var gp := gp_v as Vector2i
	for pv in (grid.call("get_all_plants") as Array):
		var p := pv as Node
		if p == null or p == plant or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd := p.get("plant_data") as PlantData
		if pd == null or not (pd.plant_id in GRAFT_NEIGHBOR_IDS):
			continue
		var op_v: Variant = p.get("grid_pos")
		if op_v is Vector2i and absi((op_v as Vector2i).x - gp.x) <= 1 and absi((op_v as Vector2i).y - gp.y) <= 1:
			return true
	return false


static func _halve_hud_card_cd(gm: Node, plant_id: String) -> void:
	var hud := gm.get("hud") as Node if gm != null else null
	var cards_v: Variant = hud.get("plant_cards") if hud != null else null
	if not (cards_v is Array):
		return
	for cv in (cards_v as Array):
		var c := cv as Node
		if c != null and is_instance_valid(c) and str(c.get("plant_id")) == plant_id and bool(c.get("is_on_cooldown")):
			c.set("cooldown_remaining", maxf(0.05, float(c.get("cooldown_remaining")) * 0.5))
			return


static func on_plant_placed(gm: Node, plant: Node, pd: PlantData, is_carrier: bool, top: Node, has_normal_carrier: bool, rd: Node = null) -> bool:
	if is_carrier and not wave_graft_anchor_used and top != null and top != plant and is_grafted_plant(top):
		wave_graft_anchor_used = true
		BattleSunService.grant_refund(GRAFT_ANCHOR_REFUND_SUN)
		var tpd := top.get("plant_data") as PlantData
		if tpd != null:
			_halve_hud_card_cd(gm, tpd.plant_id)
		if plant is Node2D:
			FeedbackFX.spawn_floating_text(gm, (plant as Node2D).position + Vector2(0, -48), "嫁接定植 +%d☀" % GRAFT_ANCHOR_REFUND_SUN, Color(1.0, 0.90, 0.36), 15)
		return false
	if pd != null and pd.plant_id == get_graft_target_id(rd) and wave_graft_count < GRAFT_MAX_PLANTS:
		wave_graft_count += 1
		plant.set_meta("_seasonal_grafted", true)
		if plant.has_method("set_tint_factor"):
			plant.call("set_tint_factor", "seasonal_graft", Color(1.04, 1.02, 0.90))
		if not wave_graft_anchor_used and (has_normal_carrier or _has_graft_neighbor(gm, plant)):
			wave_graft_anchor_used = true
			BattleSunService.grant_refund(GRAFT_ANCHOR_REFUND_SUN)
			if plant is Node2D:
				FeedbackFX.spawn_floating_text(gm, (plant as Node2D).position + Vector2(0, -48), "嫁接定植 +%d☀ 冷却减半" % GRAFT_ANCHOR_REFUND_SUN, Color(1.0, 0.90, 0.36), 15)
			return true
	return false
