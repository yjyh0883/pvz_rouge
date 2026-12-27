extends RefCounted
class_name CombatPoolHelper

## 《杀戮尖塔》式普通战 / 困难战分池与降级 T3 精英准入规则（零 Autoload 静态引用）

const EASY_POOL_LAST_COL := {1: 3, 2: 2, 3: 2}
const DEMOTED_ELITE_IDS: Array[String] = [
	"frontyard_bucket_breaker",
	"frontyard_tackle_captain",
	"frost_rime_guard",
	"frost_ice_roller",
]
const ELITE_MIN_LAYER := {1: 5, 2: 4, 3: 4}
const REST_MIN_LAYER := 5


static func resolve_combat_tier(act_index: int, col: int, node_type: int) -> String:
	if node_type == MapNode.NodeType.BOSS:
		return "boss"
	if node_type == MapNode.NodeType.ELITE:
		return "elite"
	if node_type != MapNode.NodeType.BATTLE:
		return ""
	if act_index >= 4:
		return "hard"
	var last_easy := int(EASY_POOL_LAST_COL.get(clampi(act_index, 1, 3), 2))
	return "easy" if col <= last_easy else "hard"


static func is_hard_battle(node: MapNode) -> bool:
	return node != null and node.node_type == MapNode.NodeType.BATTLE and str(node.wave_mod.get("combat_tier", "")) == "hard"


static func get_hard_pool_budget_mult(act_index: int, col: int, node_type: int) -> float:
	if resolve_combat_tier(act_index, col, node_type) != "hard":
		return 1.0
	if act_index <= 1:
		return 1.08
	if act_index == 2:
		return 1.06
	return 1.04


static func get_hard_pool_reward_mult(wave_mod: Dictionary) -> float:
	return 1.12 if bool(wave_mod.get("hard_pool", false)) else 1.0


static func get_elite_min_layer(act_index: int) -> int:
	return int(ELITE_MIN_LAYER.get(clampi(act_index, 1, 3), 4))


static func get_rest_min_layer() -> int:
	return REST_MIN_LAYER


static func is_demoted_elite(zid: String) -> bool:
	return zid in DEMOTED_ELITE_IDS


static func is_demoted_elite_legal(zid: String, act_index: int, col: int) -> bool:
	match zid:
		"frontyard_bucket_breaker":
			return act_index >= 2 or (act_index == 1 and col >= 4)
		"frontyard_tackle_captain":
			return act_index >= 2 or (act_index == 1 and col >= 5)
		"frost_rime_guard", "frost_ice_roller":
			return act_index >= 3 or (act_index == 2 and col >= 4)
	return true


static func get_demoted_elite_cap(zid: String, act_index: int, col: int, is_elite: bool, is_boss: bool) -> int:
	if not is_demoted_elite_legal(zid, act_index, col):
		return 0
	var high := is_elite or is_boss
	if act_index <= 1:
		return 2 if is_boss else 1
	if act_index == 2:
		return 2 if high else 1
	return (2 if high else 1) if col <= 5 else (3 if high else 2)
