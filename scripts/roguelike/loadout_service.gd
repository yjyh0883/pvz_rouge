extends RefCounted
class_name LoadoutService

## 植物图鉴库（deck）与出战卡槽（battle_loadout，基础 6 格、上限 12 格）管理服务
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验

const BASE_CARD_SLOTS := 6
const MAX_CARD_SLOTS := 12
const MAX_ROSTER_SIZE := 24


static func sanitize_loadout(deck: Array, loadout: Array, card_slots: int, allow_empty: bool = false) -> Array[String]:
	var cap := clampi(card_slots, 1, MAX_CARD_SLOTS)
	var owned: Dictionary = {}
	var order: Array[String] = []
	for s in deck:
		var pid := str((s as Dictionary).get("plant_id", ""))
		if pid != "" and not owned.has(pid):
			owned[pid] = true
			order.append(pid)

	var out: Array[String] = []
	for item in loadout:
		var pid := str(item)
		if owned.has(pid) and not (pid in out):
			out.append(pid)
			if out.size() >= cap:
				return out

	if out.is_empty() and not allow_empty:
		for pid in order:
			out.append(pid)
			if out.size() >= cap:
				break
	return out


static func on_plant_added(deck: Array, loadout: Array, plant_id: String, card_slots: int) -> Array[String]:
	var clean := sanitize_loadout(deck, loadout, card_slots)
	var cap := clampi(card_slots, 1, MAX_CARD_SLOTS)
	if plant_id != "" and not (plant_id in clean) and clean.size() < cap:
		if PlantGrowthService.find_plant_slot(deck, plant_id) >= 0:
			clean.append(plant_id)
	return clean


static func resolve_battle_deck(deck: Array, loadout: Array, card_slots: int, allow_empty: bool = false) -> Array[Dictionary]:
	var clean := sanitize_loadout(deck, loadout, card_slots, allow_empty)
	var by_id: Dictionary = {}
	for s in deck:
		var ns := PlantGrowthService.normalize_slot(s as Dictionary)
		by_id[str(ns["plant_id"])] = ns
	var out: Array[Dictionary] = []
	for pid in clean:
		if by_id.has(pid):
			out.append((by_id[pid] as Dictionary).duplicate(true))
	return out


static func resolve_battle_slot(deck: Array, loadout: Array, card_slots: int, slot_idx: int) -> Dictionary:
	var bdeck := resolve_battle_deck(deck, loadout, card_slots)
	return PlantGrowthService.resolve_slot_effective(bdeck, slot_idx)


static func auto_fill_recommended(deck: Array, loadout: Array, card_slots: int, node: MapNode = null) -> Array[String]:
	var clean := sanitize_loadout(deck, loadout, card_slots)
	var cap := clampi(card_slots, 1, MAX_CARD_SLOTS)
	if clean.size() >= cap:
		return clean

	var owned: Dictionary = {}
	for s in deck:
		var ns := PlantGrowthService.normalize_slot(s as Dictionary)
		owned[str(ns["plant_id"])] = ns

	var prio: Array[String] = []
	if node != null and node.is_combat_node():
		if node.time_of_day == "night":
			prio.append_array(["sun_shroom", "puff_shroom", "sunflower"])
		else:
			prio.append_array(["sunflower", "sun_shroom"])
		var hid := str(node.env_hazard.get("id", "clear"))
		if hid in ["fog", "light_fog", "fog_lightning"]:
			prio.append_array(["cherry_bomb", "jalapeno", "ice_shroom"])
		if node.terrain_preset in ["ice_lanes", "frost_basin"]:
			prio.append_array(["jalapeno", "snow_pea", "spikeweed"])
		elif node.terrain_preset == "frozen_lake":
			prio.append_array(["lily_pad", "snow_pea", "spikeweed"])
	else:
		prio.append_array(["sunflower", "peashooter", "wallnut"])

	for pid in prio:
		if clean.size() >= cap:
			break
		if owned.has(pid) and not (pid in clean):
			clean.append(pid)

	var rest: Array[Dictionary] = []
	for pid_v in owned:
		var pid := str(pid_v)
		if not (pid in clean):
			rest.append(owned[pid])
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a["star"]) * 10 + int(a["exp"])
		var sb := int(b["star"]) * 10 + int(b["exp"])
		return sa > sb
	)
	for s in rest:
		if clean.size() >= cap:
			break
		clean.append(str(s["plant_id"]))
	return clean
