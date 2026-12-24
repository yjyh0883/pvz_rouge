extends RefCounted
class_name CardInheritService

const MOD_KEY := "card_inherit_used_act"
const RATIO := 0.75

static func used(rd: Node) -> bool:
	return int(RunModifierHelper.get_mods(rd).get(MOD_KEY, -1)) == int(rd.get("current_act"))

static func invested(slot: Dictionary) -> int:
	var pid := str(slot.get("plant_id", ""))
	var out := maxi(0, int(slot.get("exp", 0)))
	for tier in range(1, clampi(int(slot.get("star", 1)), 1, 4)):
		out += PlantGrowthService.get_exp_to_next(tier, pid)
	return out

static func donor_exp(slot: Dictionary) -> int:
	if not UtilityGrowthHelper.is_utility_plant(str(slot.get("plant_id", ""))) or int(slot.get("star", 1)) < 2: return 0
	return floori(float(invested(slot)) * RATIO)

static func preview(rd: Node, donor: int, target: int) -> Dictionary:
	var deck: Array = rd.get("deck")
	if used(rd): return {"ok": false, "reason": "本幕已传承"}
	if donor == target or donor < 0 or donor >= deck.size() or target < 0 or target >= deck.size(): return {"ok": false, "reason": "请选择不同的两张卡"}
	var a := deck[donor] as Dictionary
	var b := deck[target] as Dictionary
	var amount := donor_exp(a)
	if amount <= 0: return {"ok": false, "reason": "供体须为有可转移经验的2阶以上功能卡"}
	if int(b.get("star", 1)) >= 4: return {"ok": false, "reason": "目标已满阶"}
	var sim := PlantGrowthService.simulate_exp_gain(int(b.get("star", 1)), int(b.get("exp", 0)), amount, str(b.get("plant_id", "")))
	var next := b.duplicate(); next["star"] = sim["tier"]; next["exp"] = sim["exp"]
	var gained := invested(next) - invested(b)
	if gained != amount: return {"ok": false, "reason": "目标剩余成长空间不足，请更换目标"}
	return {"ok": true, "exp": amount, "next": next, "source_id": a.get("plant_id"), "target_id": b.get("plant_id")}

static func has_pair(rd: Node) -> bool:
	if used(rd): return false
	var deck: Array = rd.get("deck")
	for i in range(deck.size()):
		if donor_exp(deck[i]) <= 0: continue
		for j in range(deck.size()):
			if bool(preview(rd, i, j).get("ok", false)): return true
	return false

static func transfer(rd: Node, donor: int, target: int) -> Dictionary:
	var res := preview(rd, donor, target)
	if not bool(res.get("ok", false)): return res
	var deck: Array = rd.get("deck")
	deck[target] = res["next"]
	deck.remove_at(donor)
	PlantGrowthService.sanitize_imitater_targets(deck)
	rd.set("battle_loadout", LoadoutService.sanitize_loadout(deck, rd.get("battle_loadout"), int(rd.get("card_slots"))))
	rd.call("_sync_unlocked_plants")
	RunModifierHelper.set_mod(rd, MOD_KEY, int(rd.get("current_act")))
	return res
