extends RefCounted
class_name LastStandService

const BATTLE_FLAG: StringName = &"last_stand_active"
const STEADY_SECONDS: float = 0.45
const DAMAGE_MULT: float = 1.22
const CRIT_BONUS: float = 0.1
const COOLDOWN_MULT: float = 0.85
const REWARD_MULT: float = 1.2
const EMERGENCY_PLANTS: Array[String] = ["cherry_bomb", "jalapeno", "squash", "ice_shroom", "doom_shroom", "blover"]


static func is_active(rd: Node) -> bool:
	return rd != null and int(rd.get("run_lives")) == 1


static func get_combat_mods(rd: Node) -> Dictionary:
	return {"damage_mult": DAMAGE_MULT, "crit_bonus": CRIT_BONUS, "card_cd_mult": COOLDOWN_MULT, "reward_mult": REWARD_MULT} if is_active(rd) else {}


static func is_latched(gm: Node) -> bool:
	return is_instance_valid(gm) and bool(gm.get_meta(BATTLE_FLAG, false))


static func is_battle_active(rd: Node) -> bool:
	return rd != null and rd.is_inside_tree() and is_latched(rd.get_tree().get_first_node_in_group("game_manager"))


static func is_jitter_exempt(data: PlantData, can_stack: bool) -> bool:
	return data == null or can_stack or data.cell_slot == "carrier" or data.plant_type in ["carrier", "bomber"] or data.plant_id in EMERGENCY_PLANTS


static func get_steady_progress(elapsed: float) -> float:
	return clampf(elapsed / STEADY_SECONDS, 0.0, 1.0)


static func get_neighbor_candidates(grid: Node, environment: Node, target: Vector2i, data: PlantData) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	if grid == null or data == null:
		return candidates
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		for sign_value: int in [-1, 1]:
			var cell_pos: Vector2i = target + axis * sign_value
			var check: Dictionary = grid.call("check_placement_footprint", cell_pos.y, cell_pos.x, data, environment)
			if bool(check["ok"]) and check["anchor"] == cell_pos and _is_empty_footprint(grid, check["coords"]):
				candidates.append(cell_pos)
		if not candidates.is_empty():
			break
	return candidates


static func resolve_jitter_target(grid: Node, environment: Node, target: Vector2i, data: PlantData, elapsed: float, rng: RandomNumberGenerator) -> Vector2i:
	if elapsed >= STEADY_SECONDS or rng == null or is_jitter_exempt(data, false):
		return target
	var candidates: Array[Vector2i] = get_neighbor_candidates(grid, environment, target, data)
	return target if candidates.is_empty() else candidates[rng.randi_range(0, candidates.size() - 1)]


static func _is_empty_footprint(grid: Node, coords: Array[Vector2i]) -> bool:
	for pos: Vector2i in coords:
		var cell: Node = grid.call("get_cell", pos.y, pos.x) as Node
		if bool(cell.get("is_occupied")):
			return false
	return true
