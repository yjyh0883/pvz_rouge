extends RefCounted
class_name IZombieLabRuntime

const INJECTION_COST: int = 125
const INJECTION_SUN: int = 35
const FUSION_COST: int = 180
const FUSION_SUN: int = 135
const FUSION_ID: String = "iz_vault_shield"
const MATERIALS: Array[String] = ["polevault", "screendoor"]

static var injection_stage: int = 0
static var injection_spent: bool = false
static var experiment_id: String = ""
static var experiment_stage: int = 0
static var culture_penalty_pending: bool = false
static var fused: bool = false
static var fused_id: String = ""


static func reset() -> void:
	injection_stage = 0
	injection_spent = false
	experiment_id = ""
	experiment_stage = 0
	culture_penalty_pending = false
	fused = false
	fused_id = ""


static func snapshot() -> Dictionary:
	return {
		"injection_stage": injection_stage,
		"experiment_id": experiment_id,
		"experiment_stage": experiment_stage,
		"fused": fused,
		"fused_id": fused_id,
	}


static func restore(data: Variant) -> void:
	reset()
	if not (data is Dictionary):
		return
	var d: Dictionary = data as Dictionary
	var leg_stage: int = int(d.get("injection_stage", 0))
	var exp_stage: int = int(d.get("experiment_stage", leg_stage))
	var exp_id: String = str(d.get("experiment_id", IZombieLabCatalog.EXP_INJECTION if leg_stage > 0 else ""))
	if exp_stage in [5, 8] and exp_stage in [IZombieMode.stage_index, IZombieMode.stage_index + 1] and not IZombieLabCatalog.get_experiment(exp_id).is_empty():
		experiment_id = exp_id
		experiment_stage = exp_stage
		if exp_id == IZombieLabCatalog.EXP_INJECTION:
			injection_stage = exp_stage
	fused = d.get("fused", false) == true
	if fused:
		var fid: String = str(d.get("fused_id", FUSION_ID))
		fused_id = fid if IZombieLabCatalog.is_fusion_id(fid) else FUSION_ID


static func is_experiment_active(exp_id: String) -> bool:
	return experiment_id == exp_id and experiment_stage == IZombieMode.stage_index


static func active() -> bool:
	return is_experiment_active(IZombieLabCatalog.EXP_INJECTION)


static func is_doctrine_suppressed() -> bool:
	return is_experiment_active(IZombieLabCatalog.EXP_ADVANCE_LINE)


static func get_white_line_col(board: Dictionary) -> int:
	var base_col: int = int(board.get("white_line_col", IZombieMode.WHITE_LINE_COL))
	return maxi(4, base_col - 1) if is_experiment_active(IZombieLabCatalog.EXP_ADVANCE_LINE) else base_col


static func begin_stage() -> int:
	injection_spent = false
	culture_penalty_pending = is_experiment_active(IZombieLabCatalog.EXP_CULTURE)
	if is_experiment_active(IZombieLabCatalog.EXP_INJECTION):
		return INJECTION_SUN
	if is_experiment_active(IZombieLabCatalog.EXP_BERSERK):
		return -35
	return 0


static func consume_first_brain_coin_penalty() -> int:
	if not culture_penalty_pending:
		return 0
	culture_penalty_pending = false
	return 20


static func potion_limit() -> int:
	return (1 if active() else 2) + IZombieRogueRuntime.get_potion_limit_bonus()


static func injection_open() -> bool:
	return IZombieMode.stage_index in [4, 7] and not IZombieMode.supply_offers.is_empty()


static func can_buy_experiment(exp_id: String, extra_potion_id: String = "") -> bool:
	var def: Dictionary = IZombieLabCatalog.get_experiment(exp_id)
	if def.is_empty() or not injection_open() or experiment_stage == IZombieMode.stage_index + 1:
		return false
	if IZombieMode.zomboss_coins < int(def["cost"]):
		return false
	if exp_id == IZombieLabCatalog.EXP_CULTURE:
		var found: bool = false
		for offer: Variant in (IZombieMode.supply_offers.get("potions", []) as Array):
			if offer is Dictionary and str((offer as Dictionary).get("id", "")) == extra_potion_id:
				found = true
				break
		if not found or not IZombiePotionRuntime.can_store(extra_potion_id):
			return false
	return true


static func buy_experiment(exp_id: String, extra_potion_id: String = "") -> bool:
	if not can_buy_experiment(exp_id, extra_potion_id):
		return false
	var cost: int = int(IZombieLabCatalog.get_experiment(exp_id)["cost"])
	var old_inj: int = injection_stage
	var old_exp_id: String = experiment_id
	var old_exp_stage: int = experiment_stage
	var old_belt: Array[String] = IZombiePotionRuntime.belt.duplicate()
	experiment_id = exp_id
	experiment_stage = IZombieMode.stage_index + 1
	injection_stage = experiment_stage if exp_id == IZombieLabCatalog.EXP_INJECTION else 0
	IZombieMode.zomboss_coins -= cost
	if exp_id == IZombieLabCatalog.EXP_CULTURE:
		IZombiePotionRuntime.grant_experiment_potion(extra_potion_id)
	if _save():
		return true
	injection_stage = old_inj
	experiment_id = old_exp_id
	experiment_stage = old_exp_stage
	IZombieMode.zomboss_coins += cost
	IZombiePotionRuntime.belt = old_belt
	return false


static func buy_injection() -> bool:
	return buy_experiment(IZombieLabCatalog.EXP_INJECTION)


static func apply_stage_experiment_buffs(zb: Node) -> void:
	if zb == null or not is_experiment_active(IZombieLabCatalog.EXP_BERSERK):
		return
	var hp: float = float(zb.get("current_health")) * 1.22
	zb.set("current_health", hp)
	zb.set_meta("affix_max_hp", hp)
	var arm: float = float(zb.get("current_armor_health"))
	if arm > 0.0:
		zb.set("current_armor_health", arm * 1.22)
	if zb.has_method("_update_health_bar"):
		zb.call("_update_health_bar")


static func on_paid_deploy(zombie: Node, cost: int) -> void:
	if zombie == null or not active() or injection_spent or cost <= 0:
		return
	var factors: Variant = zombie.get("speed_factors")
	if factors == null:
		return
	injection_spent = true
	factors.call("set_factor", "iz_injection", 1.25)
	var timer: Tween = zombie.create_tween()
	timer.tween_interval(4.0)
	timer.tween_callback(func() -> void: factors.call("clear_factor", "iz_injection"))


static func hand_after_fusion(hand: Array[String], recipe_id: String = "") -> Array[String]:
	var rid: String = recipe_id if recipe_id != "" else (fused_id if fused_id != "" else FUSION_ID)
	var recipe: Dictionary = IZombieLabCatalog.get_fusion(rid)
	var result: Array[String] = hand.duplicate()
	var mats: Array = recipe.get("materials", MATERIALS) as Array if not recipe.is_empty() else MATERIALS
	for material: Variant in mats:
		result.erase(str(material))
	if not (rid in result):
		result.append(rid)
	return result


static func can_fuse_recipe(recipe_id: String, hand: Array[String]) -> bool:
	var recipe: Dictionary = IZombieLabCatalog.get_fusion(recipe_id)
	if recipe.is_empty() or fused or IZombieMode.stage_index < 4 or IZombieMode.supply_offers.is_empty():
		return false
	if IZombieMode.zomboss_coins < int(recipe["coin_cost"]):
		return false
	for material: Variant in (recipe["materials"] as Array):
		if not (str(material) in hand):
			return false
	var result: Array[String] = hand_after_fusion(hand, recipe_id)
	var low_cost: bool = false
	for id: String in result:
		if not IZombieLabCatalog.is_fusion_id(id) and IZombieRogueCatalog.get_base_cost(id) <= 50:
			low_cost = true
			break
	if not low_cost:
		return false
	var planner: Script = load("res://scripts/izombie/izombie_route_planner.gd") as Script
	return bool(planner.call("preserves_offers", result, IZombieMode.stage_index + 1))


static func buy_fusion_recipe(recipe_id: String, hand: Array[String]) -> bool:
	if not can_fuse_recipe(recipe_id, hand):
		return false
	var cost: int = int(IZombieLabCatalog.get_fusion(recipe_id)["coin_cost"])
	fused = true
	fused_id = recipe_id
	IZombieMode.zomboss_coins -= cost
	if _save():
		return true
	fused = false
	fused_id = ""
	IZombieMode.zomboss_coins += cost
	return false


static func can_fuse(hand: Array[String]) -> bool:
	return can_fuse_recipe(FUSION_ID, hand)


static func buy_fusion(hand: Array[String]) -> bool:
	return buy_fusion_recipe(FUSION_ID, hand)


static func get_template_id(zid: String) -> String:
	return IZombieLabCatalog.get_template_id(zid)


static func map_shortcut_id(zid: String, hand: Array[String]) -> String:
	if fused and fused_id != "" and (fused_id in hand):
		var mats: Array = IZombieLabCatalog.get_fusion(fused_id).get("materials", []) as Array
		if not mats.is_empty() and str(mats[0]) == zid:
			return fused_id
	return zid


static func _save() -> bool:
	var service: Script = load("res://scripts/izombie/izombie_save_service.gd") as Script
	return bool(service.call("save_checkpoint"))


static func get_card(fid: String = FUSION_ID) -> Dictionary:
	return IZombieLabCatalog.get_card_dict(fid)
