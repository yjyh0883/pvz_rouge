extends RefCounted
class_name MapEventWeightHelper



const DISABLED_NATURAL_EVENT_IDS: Array[String] = ["ending_omen_spider", "ending_omen_roof"]
const CATEGORY_ORDER: Array[String] = ["supply", "upgrade", "risk", "condition", "interactive", "chain_start", "ending_omen"]

const EVENT_CATEGORIES: = {
	"abandoned_lab": "supply", 
	"lost_cart": "supply", 
	"gold_gambler": "supply", 
	"dave_pod": "upgrade", 
	"star_sunfield": "upgrade", 
	"fungal_cellar": "upgrade", 
	"star_greenhouse": "upgrade", 
	"gene_anvil": "upgrade", 
	"gene_mutation": "upgrade", 
	"fungal_residue": "upgrade", 
	"ancient_grave": "risk", 
	"seed_slot_workshop": "risk", 
	"star_align": "risk", 
	"frozen_chest": "condition", 
	"mech_wreckage": "condition", 
	"moonlit_greenhouse": "condition", 
	"dave_minigame": "interactive", 
	"frozen_lake_expedition": "interactive", 
	"dave_slot_machine": "interactive", 
	"vase_breaker": "interactive", 
	"mystery_seed_1": "chain_start", 
	"ending_omen_spider": "ending_omen", 
	"ending_omen_bone": "ending_omen", 
	"ending_omen_roof": "ending_omen", 
	"time_sundial": "condition", 
	"blood_furnace": "risk", 
	"blood_altar_covenant": "risk", 
	"crimson_black_market": "risk", 
	"midnight_pact": "risk", 
	"black_market_pact": "risk", 
	"dave_secret_vault": "risk", 
}

const ACT_WEIGHTS: = {
	1: {"supply": 21.0, "upgrade": 30.0, "risk": 15.0, "condition": 10.0, "interactive": 18.0, "chain_start": 6.0, "ending_omen": 0.0}, 
	2: {"supply": 16.0, "upgrade": 24.0, "risk": 16.0, "condition": 13.0, "interactive": 17.0, "chain_start": 0.0, "ending_omen": 14.0}, 
	3: {"supply": 12.0, "upgrade": 35.0, "risk": 20.0, "condition": 15.0, "interactive": 18.0, "chain_start": 0.0, "ending_omen": 0.0}, 
}


static func has_explicit_category(event_id: String) -> bool:
	return EVENT_CATEGORIES.has(event_id)


static func get_category(event_id: String) -> String:
	return str(EVENT_CATEGORIES.get(event_id, "supply"))


static func get_act_weights(act_index: int) -> Dictionary:
	var act: = clampi(act_index, 1, 3)
	return (ACT_WEIGHTS[act] as Dictionary).duplicate(true)


static func pick_weighted_from_pool(pool: Array[String], act_index: int, rng: RandomNumberGenerator) -> String:
	if pool.is_empty():
		return ""
	if pool.size() == 1 or rng == null:
		return pool[0]

	var buckets: Dictionary = {}
	for eid: String in pool:
		var cat: = get_category(eid)
		if not buckets.has(cat):
			var arr: Array[String] = []
			buckets[cat] = arr
		(buckets[cat] as Array[String]).append(eid)

	var weights: = get_act_weights(act_index)
	var active_cats: Array[String] = []
	var total_w: = 0.0
	for cat: String in CATEGORY_ORDER:
		if not buckets.has(cat):
			continue
		var w: = float(weights.get(cat, 0.0))
		if w > 0.0:
			active_cats.append(cat)
			total_w += w

	if total_w <= 0.0 or active_cats.is_empty():
		return pool[rng.randi() % pool.size()]

	var roll: = rng.randf() * total_w
	var chosen_cat: = active_cats[active_cats.size() - 1]
	var acc: = 0.0
	for cat: String in active_cats:
		acc += float(weights.get(cat, 0.0))
		if roll < acc:
			chosen_cat = cat
			break

	var items: Array[String] = buckets[chosen_cat] as Array[String]
	return items[rng.randi() % items.size()]
