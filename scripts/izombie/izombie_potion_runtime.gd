extends RefCounted
class_name IZombiePotionRuntime

const BELT_SIZE: int = 3
const DUPLICATE_CAP: int = 2
const STAGE_LIMIT: int = 2
const COOLDOWN: float = 6.0
const OVERFLOW_COINS: int = 15
const BRAIN_MILESTONE: int = 8
const BRAIN_REWARDS: Array[String] = [IZombiePotionCatalog.RAGE, IZombiePotionCatalog.GEL, IZombiePotionCatalog.ELIXIR]

static var belt: Array[String] = []
static var bought_at_supply: Array[String] = []
static var uses: int = 0
static var remaining_cd: float = 0.0


static func reset_run() -> void :
	belt.clear()
	reset_stage()


static func reset_stage() -> void :
	bought_at_supply.clear()
	uses = 0
	remaining_cd = 0.0


static func tick(delta: float) -> void :
	remaining_cd = maxf(0.0, remaining_cd - delta)


static func can_store(id: String) -> bool:
	return id in IZombiePotionCatalog.IDS and belt.size() < BELT_SIZE and belt.count(id) < DUPLICATE_CAP


static func restore(inventory: Variant, purchased: Variant) -> void :
	if inventory is Array:
		for id: Variant in inventory:
			if id is String and can_store(id):
				belt.append(id)
	if purchased is Array:
		for id: Variant in purchased:
			if id is String and id in IZombiePotionCatalog.IDS and not id in bought_at_supply:
				bought_at_supply.append(id)


static func reward_brain(total: int) -> int:
	if total <= 0 or total % BRAIN_MILESTONE != 0:
		return 0
	@warning_ignore("integer_division")
	var index: int = (total / BRAIN_MILESTONE - 1) % BRAIN_REWARDS.size()
	var id: String = BRAIN_REWARDS[index]
	if not can_store(id):
		return OVERFLOW_COINS
	belt.append(id)
	return 0


static func grant_stage_supply(stage: int) -> void :
	if stage >= 6 and belt.is_empty():
		belt.append(IZombiePotionCatalog.RAGE if stage % 2 == 0 else IZombiePotionCatalog.GEL)


static func slot_id(slot: int) -> String:
	return belt[slot] if slot >= 0 and slot < belt.size() else ""


static func can_cast(slot: int) -> bool:
	return slot_id(slot) != "" and uses < IZombieLabRuntime.potion_limit() and remaining_cd <= 0.0


static func consume(slot: int) -> void :
	belt.remove_at(slot)
	uses += 1
	remaining_cd = COOLDOWN


static func can_buy(id: String, funds: int, offers: Array) -> bool:
	if id in bought_at_supply or not can_store(id):
		return false
	for offer: Dictionary in offers:
		if offer["id"] == id and funds >= int(offer["price"]):
			return true
	return false


static func buy(id: String, funds: int, offers: Array) -> int:
	if not can_buy(id, funds, offers):
		return 0
	belt.append(id)
	bought_at_supply.append(id)
	return int(IZombiePotionCatalog.get_offer(id)["price"])
