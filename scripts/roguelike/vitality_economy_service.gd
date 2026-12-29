extends RefCounted
class_name VitalityEconomyService

## 无限生命阶梯溢价、商店重定价与下一场 Boss 重罚门槛服务（零 Autoload 静态引用）

const EXPANSION_ITEM_BONUS: Dictionary = {
	"filler_spare_sod": 1,
	"sunflower_honey_jar": 2,
	"iron_door_latch": 3,
	"wisdom_dew_flask": 4,
	"immortal_brain_charm": 5,
	"giant_vitality_fruit": 6,
	"blood_energy_tank": 5,
	"life_mortgage_pact": 8,
}


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func _dr() -> Node:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if (ml != null and ml.root != null) else null


static func is_expansion_vitality_item(item_id: String) -> bool:
	return EXPANSION_ITEM_BONUS.has(item_id)


static func get_expansion_bonus(item_id: String) -> int:
	return int(EXPANSION_ITEM_BONUS.get(item_id, 0))


static func get_pricing_basis_lives(rd: Node = null) -> int:
	var r: Node = _rd(rd)
	var bonus: int = maxi(0, int(RunModifierHelper.get_mods(r).get("max_lives_bonus", 0))) if r != null else 0
	return RunModifierHelper.MAX_BASE_LIVES + bonus


static func get_tier_price_mult(basis_lives: int) -> float:
	var b: int = maxi(1, basis_lives)
	if b <= 15:
		return 1.00
	if b <= 25:
		return 1.15
	if b <= 40:
		return 1.35
	if b <= 60:
		return 1.60
	if b <= 80:
		return 2.00
	return 2.00 + float(int((b - 61) / 20)) * 0.40


static func get_vitality_price_mult(it: ItemData, rd: Node = null) -> float:
	if it == null or not is_expansion_vitality_item(it.item_id):
		return 1.0
	return get_tier_price_mult(get_pricing_basis_lives(rd))


static func reprice_shop_offers(offers: Array, rd: Node) -> void:
	var r: Node = _rd(rd)
	var dr: Node = _dr()
	if r == null or dr == null:
		return
	var wave: int = int(r.get("current_wave"))
	var disc: float = float(r.get("shop_discount_mult"))
	for o_v: Variant in offers:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v as Dictionary
		if bool(o.get("sold", false)):
			continue
		var kind: String = str(o.get("kind", ""))
		if kind == "item":
			var it: ItemData = dr.call("get_item", str(o.get("item_id", ""))) as ItemData
			if it == null:
				continue
			var orig_p: int = EconomyService.get_item_offer_price(it, wave, 1.0)
			var cur_p: int = EconomyService.get_item_offer_price(it, wave, disc)
			if bool(o.get("on_sale", false)):
				cur_p = maxi(10, EconomyService.round_to_5(float(cur_p) * 0.65))
			o["orig_price"] = orig_p
			o["price"] = cur_p
		elif kind == "plant":
			var pd: PlantData = dr.call("get_plant", str(o.get("plant_id", ""))) as PlantData
			if pd == null:
				continue
			var star: int = int(o.get("star", 1))
			var orig_pp: int = EconomyService.get_plant_offer_price(pd, star, wave, 1.0)
			var cur_pp: int = EconomyService.get_plant_offer_price(pd, star, wave, disc)
			if bool(o.get("on_sale", false)):
				cur_pp = maxi(10, EconomyService.round_to_5(float(cur_pp) * 0.65))
			o["orig_price"] = orig_pp
			o["price"] = cur_pp


static func get_next_boss_penalty(rd: Node = null) -> int:
	var r: Node = _rd(rd)
	if r != null and TravelRunService.is_active(r):
		var tr_round: int = maxi(1, int(TravelRunService.get_state(r).get("round", 1)))
		var cycle: int = int((tr_round - 1) / 6)
		return 15 + cycle * 5
	var act: int = clampi(int(r.get("current_act")) if r != null else 1, 1, 4)
	if act >= 4:
		return 40
	if act == 3:
		return 30
	if act == 2:
		return 20
	return 10
