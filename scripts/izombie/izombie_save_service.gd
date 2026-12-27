extends RefCounted
class_name IZombieSaveService


const SAVE_FILE: String = "user://pvz_izombie_run.json"
const VERSION: int = 1
const SHOP_GROUPS: Array[String] = ["cards", "relics", "potions"]
const COUNTER_KEYS: Array[String] = ["carry_sun", "coins", "brains", "deployed", "swarm_count", "jack_count"]


static func save_checkpoint() -> bool:
	var checkpoint: Dictionary = {
		"version": VERSION, 
		"endless": IZombieMode.endless_mode, 
		"stage": IZombieMode.stage_index, 
		"seed": str(IZombieMode.run_seed), 
		"carry_sun": IZombieMode.carry_sun, 
		"coins": IZombieMode.zomboss_coins, 
		"brains": IZombieMode.brains_eaten_total, 
		"deployed": IZombieMode.zombies_deployed_total, 
		"doctrine": IZombieRogueRuntime.doctrine_id, 
		"relics": IZombieRogueRuntime.relics, 
		"recruits": IZombieRogueRuntime.unlocked_extra_cards, 
		"swarm_count": IZombieRogueRuntime.swarm_deploy_count, 
		"jack_count": IZombieRogueRuntime.jack_deploy_count, 
		"potions": IZombiePotionRuntime.belt, 
		"potion_purchases": IZombiePotionRuntime.bought_at_supply, 
		"supply": _offer_ids(IZombieMode.supply_offers), 
		"routes": IZombieRoutePlanner.snapshot(), 
		"lab": IZombieLabRuntime.snapshot(), 
		"upgrades": IZombieUpgradeService.snapshot(), 
	}
	var pending_path: String = SAVE_FILE + ".tmp"
	var file: FileAccess = FileAccess.open(pending_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(checkpoint))
	var error: Error = file.get_error()
	file.close()
	if error != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending_path), ProjectSettings.globalize_path(SAVE_FILE)) == OK


static func clear() -> void :
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_FILE))


static func read_checkpoint() -> Dictionary:
	if not FileAccess.file_exists(SAVE_FILE):
		return {}
	var file: FileAccess = FileAccess.open(SAVE_FILE, FileAccess.READ)
	if file == null:
		return {}
	var parser: JSON = JSON.new()
	var result: Error = parser.parse(file.get_as_text())
	file.close()
	if result != OK or not parser.data is Dictionary:
		return {}
	var data: Dictionary = parser.data
	if data.get("version") != VERSION:
		return {}
	var endless: bool = bool(data.get("endless", false))
	var stage: Variant = data.get("stage")
	if not _is_integer(stage) or stage < 1 or (not endless and stage > IZombieMode.MAX_STAGES):
		return {}
	var seed_text: Variant = data.get("seed")
	if not seed_text is String or not seed_text.is_valid_int() or int(seed_text) == 0:
		return {}
	var supply: Variant = data.get("supply", {})
	if not supply is Dictionary or (not endless and stage == IZombieMode.MAX_STAGES and not supply.is_empty()):
		return {}
	for key: String in COUNTER_KEYS:
		if not _is_integer(data.get(key, 0)):
			return {}
	return data


static func restore_checkpoint() -> bool:
	var data: Dictionary = read_checkpoint()
	if data.is_empty():
		return false
	IZombieMode.enter(int(data["stage"]), int(data["seed"]), bool(data.get("endless", false)))
	IZombieMode.carry_sun = clampi(int(data.get("carry_sun", 0)), 0, IZombieMode.CARRY_SUN_CAP)
	IZombieMode.zomboss_coins = maxi(0, int(data.get("coins", 0)))
	IZombieMode.brains_eaten_total = maxi(0, int(data.get("brains", 0)))
	IZombieMode.zombies_deployed_total = maxi(0, int(data.get("deployed", 0)))
	IZombieRogueRuntime.set_doctrine(str(data.get("doctrine", "")))
	for id: String in _read_ids(data, "relics"):
		IZombieRogueRuntime.add_relic(id)
	for id: String in _read_ids(data, "recruits"):
		IZombieRogueRuntime.unlock_extra_card(id)
	IZombieRogueRuntime.swarm_deploy_count = maxi(0, int(data.get("swarm_count", 0)))
	IZombieRogueRuntime.jack_deploy_count = maxi(0, int(data.get("jack_count", 0)))
	IZombieMode.supply_offers = _restore_offers(data.get("supply", {}))
	IZombiePotionRuntime.restore(data.get("potions", []), data.get("potion_purchases", []))
	IZombieRoutePlanner.restore(data.get("routes", {}))
	IZombieLabRuntime.restore(data.get("lab", {}))
	IZombieUpgradeService.restore(data.get("upgrades", {}))
	return true


static func _is_integer(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value) == value)


static func _read_ids(data: Dictionary, key: String) -> Array[String]:
	var out: Array[String] = []
	var entries: Variant = data.get(key, [])
	if entries is Array:
		for id: Variant in entries:
			if id is String and not id in out:
				out.append(id)
	return out


static func _offer_ids(offers: Dictionary) -> Dictionary:
	if offers.is_empty():
		return {}
	var out: Dictionary = {}
	for group: String in SHOP_GROUPS:
		var ids: Array[String] = []
		var key: String = "zombie_id" if group == "cards" else "id"
		for entry: Dictionary in offers.get(group, []):
			ids.append(str(entry[key]))
		out[group] = ids
	return out


static func _restore_offers(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	var out: Dictionary = {}
	for group: String in SHOP_GROUPS:
		var offers: Array[Dictionary] = []
		if group == "potions" and not data.has(group):
			out[group] = IZombiePotionCatalog.roll_offers(IZombieMode.stage_index, IZombieMode.run_seed)
			continue
		for id: String in _read_ids(data, group):
			var entry: Dictionary = {}
			match group:
				"cards": entry = IZombieRogueCatalog.get_extra_card(id)
				"relics": entry = IZombieRogueCatalog.get_relic(id)
				"potions": entry = IZombiePotionCatalog.get_offer(id)
			if not entry.is_empty():
				offers.append(entry)
		out[group] = offers
	return out
