extends RefCounted
class_name BossRelicChoiceService

const ROUTES: Dictionary = {
	"relic_butter_crown": "control", "relic_ash_core": "ash", "relic_bastion_heart": "fortress",
	"relic_barrage_storm": "barrage", "relic_star_emblem": "barrage",
	"relic_mycelium_heart": "swarm", "relic_sun_vault": "solar",
}


static func roll(catalog: Array, owned: Array, count: int, rng: RandomNumberGenerator, rd: Node) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var drawbacks: Array[Dictionary] = []
	var mechanisms: Array[Dictionary] = []
	var general: Array[Dictionary] = []
	for src: Dictionary in catalog:
		if str(src["id"]) in owned or not UnlockService.is_relic_unlocked(str(src["id"])):
			continue
		var relic: Dictionary = src.duplicate(true)
		pool.append(relic)
		if str(relic.get("category", "")) == "drawback":
			drawbacks.append(relic)
		elif ROUTES.has(str(relic["id"])):
			mechanisms.append(relic)
		else:
			general.append(relic)
	if pool.size() < count:
		for src: Dictionary in catalog:
			if str(src["id"]) in owned:
				pool.append(src.duplicate(true))
	var out: Array[Dictionary] = []
	if count >= 3:
		RunRngService.shuffle_array(drawbacks, rng)
		RunRngService.shuffle_array(general, rng)
		if not drawbacks.is_empty():
			out.append(drawbacks[0])
		if not mechanisms.is_empty():
			var primary: String = str(BuildArchetypeService.detect_archetype(rd)["primary_id"]) if rd != null else ""
			out.append(pick_mechanism(mechanisms, primary, rng))
		if not general.is_empty():
			out.append(general[0])
	RunRngService.shuffle_array(pool, rng)
	for relic: Dictionary in pool:
		if out.size() >= count:
			break
		var found: bool = false
		for chosen: Dictionary in out:
			if chosen["id"] == relic["id"]:
				found = true
				break
		if not found:
			out.append(relic)
	RunRngService.shuffle_array(out, rng)
	return out


static func pick_mechanism(pool: Array[Dictionary], primary: String, rng: RandomNumberGenerator) -> Dictionary:
	var groups: Dictionary = {}
	for relic: Dictionary in pool:
		var route: String = str(ROUTES[str(relic["id"])])
		if not groups.has(route):
			groups[route] = []
		(groups[route] as Array).append(relic)
	var total: float = 0.0
	for route: String in groups:
		total += 1.5 if route == primary else 1.0
	var ticket: float = rng.randf() * total
	var picked_route: String = str(groups.keys().back())
	for route: String in groups:
		ticket -= 1.5 if route == primary else 1.0
		if ticket < 0.0:
			picked_route = route
			break
	var candidates: Array = groups[picked_route]
	return (candidates[rng.randi_range(0, candidates.size() - 1)] as Dictionary).duplicate(true)
