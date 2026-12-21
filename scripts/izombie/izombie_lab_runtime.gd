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
static var fused: bool = false


static func reset() -> void :
	injection_stage = 0
	injection_spent = false
	fused = false


static func snapshot() -> Dictionary:
	return {"injection_stage": injection_stage, "fused": fused}


static func restore(data: Variant) -> void :
	reset()
	if not data is Dictionary:
		return
	var stage: = int(data.get("injection_stage", 0))
	if stage in [5, 8] and stage in [IZombieMode.stage_index, IZombieMode.stage_index + 1]:
		injection_stage = stage
	fused = data.get("fused", false) == true


static func active() -> bool:
	return injection_stage == IZombieMode.stage_index


static func begin_stage() -> int:
	injection_spent = false
	return INJECTION_SUN if active() else 0


static func potion_limit() -> int:
	return 1 if active() else 2


static func injection_open() -> bool:
	return IZombieMode.stage_index in [4, 7] and not IZombieMode.supply_offers.is_empty()


static func buy_injection() -> bool:
	if not injection_open() or injection_stage == IZombieMode.stage_index + 1 or IZombieMode.zomboss_coins < INJECTION_COST:
		return false
	var old: int = injection_stage
	injection_stage = IZombieMode.stage_index + 1
	IZombieMode.zomboss_coins -= INJECTION_COST
	if _save():
		return true
	injection_stage = old
	IZombieMode.zomboss_coins += INJECTION_COST
	return false


static func on_paid_deploy(zombie: Node, cost: int) -> void :
	if zombie == null or not active() or injection_spent or cost <= 0:
		return
	var factors: Variant = zombie.get("speed_factors")
	if factors == null:
		return
	injection_spent = true
	factors.call("set_factor", "iz_injection", 1.25)
	var timer: Tween = zombie.create_tween()
	timer.tween_interval(4.0)
	timer.tween_callback( func() -> void :
		factors.call("clear_factor", "iz_injection"))


static func hand_after_fusion(hand: Array[String]) -> Array[String]:
	var result: Array[String] = hand.duplicate()
	for material: String in MATERIALS:
		result.erase(material)
	if FUSION_ID not in result:
		result.append(FUSION_ID)
	return result


static func can_fuse(hand: Array[String]) -> bool:
	if fused or IZombieMode.stage_index < 4 or IZombieMode.supply_offers.is_empty() or IZombieMode.zomboss_coins < FUSION_COST:
		return false
	for material: String in MATERIALS:
		if material not in hand:
			return false
	var result: = hand_after_fusion(hand)
	var low_cost: = false
	for id: String in result:
		if id != FUSION_ID and IZombieRogueCatalog.get_base_cost(id) <= 50:
			low_cost = true
			break
	if not low_cost:
		return false
	var planner: = load("res://scripts/izombie/izombie_route_planner.gd") as Script
	return bool(planner.call("preserves_offers", result, IZombieMode.stage_index + 1))


static func buy_fusion(hand: Array[String]) -> bool:
	if not can_fuse(hand):
		return false
	fused = true
	IZombieMode.zomboss_coins -= FUSION_COST
	if _save():
		return true
	fused = false
	IZombieMode.zomboss_coins += FUSION_COST
	return false


static func _save() -> bool:

	var service: = load("res://scripts/izombie/izombie_save_service.gd") as Script
	return bool(service.call("save_checkpoint"))


static func get_card() -> Dictionary:
	return {"zombie_id": FUSION_ID, "short_name": "跃垒铁门", "cost": FUSION_SUN, 
		"role": "翻越护甲", "preview": "vault", "desc": "跳过普通植物，落地获得 180 金属护甲，可被磁力菇吸走。"}
