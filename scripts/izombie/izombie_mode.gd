extends RefCounted
class_name IZombieMode

## 「我是僵尸」（僵王攻城）独立运行态与双轨经济结算（零 Autoload 静态引用）

const MAX_STAGES: int = 5
const CARRY_SUN_CAP: int = 150
const BRAIN_COIN_REWARD: int = 30
const WHITE_LINE_COL: int = 5
const STAGE_BASE_SUN: Array[int] = [250, 240, 230, 220, 210]
const STAGE_PLANT_MULT: Array[float] = [0.95, 1.00, 1.05, 1.10, 1.15]

static var active: bool = false
static var stage_index: int = 1
static var run_seed: int = 0
static var carry_sun: int = 0
static var zomboss_coins: int = 0
static var plant_stat_mult: float = 1.0
static var brains_eaten_total: int = 0
static var zombies_deployed_total: int = 0
static var _manager_ref: WeakRef = null


static func is_active() -> bool:
	return active


static func enter(start_stage: int = 1, seed_val: int = 0) -> void:
	active = true
	stage_index = clampi(start_stage, 1, MAX_STAGES)
	if seed_val != 0:
		run_seed = seed_val
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		run_seed = int(rng.randi())
	carry_sun = 0
	zomboss_coins = 0
	brains_eaten_total = 0
	zombies_deployed_total = 0
	plant_stat_mult = get_stage_plant_mult(stage_index)
	_manager_ref = null


static func advance_stage() -> void:
	stage_index = clampi(stage_index + 1, 1, MAX_STAGES)
	plant_stat_mult = get_stage_plant_mult(stage_index)


static func exit() -> void:
	active = false
	_manager_ref = null
	FactorComposer.clear_time_scale_factor("iz_speed")
	FactorComposer.clear_time_scale_factor("iz_harvest")


static func register_manager(mgr: Node) -> void:
	_manager_ref = weakref(mgr) if mgr != null else null


static func get_manager() -> Node:
	if _manager_ref == null:
		return null
	var obj: Object = _manager_ref.get_ref()
	if obj is Node and is_instance_valid(obj):
		return obj as Node
	return null


static func get_stage_base_sun(stage: int) -> int:
	var idx := clampi(stage - 1, 0, STAGE_BASE_SUN.size() - 1)
	return STAGE_BASE_SUN[idx]


static func get_stage_plant_mult(stage: int) -> float:
	var idx := clampi(stage - 1, 0, STAGE_PLANT_MULT.size() - 1)
	return STAGE_PLANT_MULT[idx]


static func settle_stage_economy(remaining_sun: int) -> Dictionary:
	var safe_rem := maxi(0, remaining_sun)
	var next_carry := mini(safe_rem, CARRY_SUN_CAP)
	var overflow := maxi(0, safe_rem - CARRY_SUN_CAP)
	var stage_bonus := 25 + stage_index * 5
	var overflow_coins := int(overflow / 5)
	var coins_gained := stage_bonus + overflow_coins
	carry_sun = next_carry
	zomboss_coins += coins_gained
	return {
		"carry": next_carry,
		"overflow": overflow,
		"overflow_coins": overflow_coins,
		"stage_bonus": stage_bonus,
		"coins_gained": coins_gained,
		"total_coins": zomboss_coins,
	}
