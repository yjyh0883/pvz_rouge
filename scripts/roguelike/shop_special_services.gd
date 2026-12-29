extends RefCounted
class_name ShopSpecialServices

## 商店后期金币消费服务：铭文重铸 / 饰品置换 / 定向流派刷新（零 Autoload 静态引用）

const REFORGE_BASE_COST: int = 55
const REFORGE_STEP: int = 15
const SWAP_BASE_COST: int = 60
const SWAP_STEP: int = 20
const TARGETED_REROLL_BASE_COST: int = 45
const TARGETED_REROLL_STEP: int = 15


static func _dr() -> Node:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml != null else null


static func reset_shop_visit(rd: Node) -> void:
	if rd == null:
		return
	RunModifierHelper.set_mod(rd, "shop_item_swap_used", false)
	RunModifierHelper.set_mod(rd, "shop_targeted_rerolls", 0)
	RunModifierHelper.set_mod(rd, "shop_tool_upgrade_used", false)


static func get_reforge_cost(rd: Node) -> int:
	var n: int = int(RunModifierHelper.get_mods(rd).get("inscription_reforge_count", 0))
	return REFORGE_BASE_COST + maxi(0, n) * REFORGE_STEP


static func get_swap_cost(rd: Node) -> int:
	var n: int = int(RunModifierHelper.get_mods(rd).get("item_swap_count", 0))
	return SWAP_BASE_COST + maxi(0, n) * SWAP_STEP


static func get_targeted_reroll_cost(rd: Node) -> int:
	var n: int = int(RunModifierHelper.get_mods(rd).get("shop_targeted_rerolls", 0))
	return TARGETED_REROLL_BASE_COST + maxi(0, n) * TARGETED_REROLL_STEP


static func can_swap_item(rd: Node) -> bool:
	return rd != null and not bool(RunModifierHelper.get_mods(rd).get("shop_item_swap_used", false)) and not get_swappable_item_ids(rd).is_empty()


static func get_inscribed_slots(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rd == null or not (rd.get("deck") is Array):
		return out
	var deck: Array = rd.get("deck") as Array
	for i: int in range(deck.size()):
		var sd: Dictionary = deck[i] as Dictionary
		var ins: String = str(sd.get("inscription", ""))
		if ins != "":
			out.append({"slot_idx": i, "plant_id": str(sd.get("plant_id", "")), "inscription": ins})
	return out


static func reforge_inscription(rd: Node, slot_idx: int, new_ins_id: String) -> Dictionary:
	if rd == null or not CardInscriptionService.is_valid(new_ins_id):
		return {"ok": false, "summary": "无效铭文。"}
	var deck: Array = rd.get("deck") as Array
	if deck == null or slot_idx < 0 or slot_idx >= deck.size():
		return {"ok": false, "summary": "卡槽无效。"}
	var slot: Dictionary = PlantGrowthService.normalize_slot(deck[slot_idx] as Dictionary)
	var old_ins: String = str(slot.get("inscription", ""))
	if old_ins == "":
		return {"ok": false, "summary": "该植物尚未刻录铭文，无法重铸。"}
	if old_ins == new_ins_id:
		return {"ok": false, "summary": "重铸目标铭文必须与当前铭文不同。"}
	var cost: int = get_reforge_cost(rd)
	if not bool(rd.call("spend_gold", cost)):
		return {"ok": false, "summary": "金币不足（需要 %dG）。" % cost}
	slot["inscription"] = new_ins_id
	deck[slot_idx] = slot
	var cnt: int = int(RunModifierHelper.get_mods(rd).get("inscription_reforge_count", 0)) + 1
	RunModifierHelper.set_mod(rd, "inscription_reforge_count", cnt)
	var def: Dictionary = CardInscriptionService.get_def(new_ins_id)
	var msg: String = "铭文重铸完成：【%s】→【%s】(-%dG)" % [str(CardInscriptionService.get_def(old_ins).get("name", old_ins)), str(def.get("name", new_ins_id)), cost]
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "铭文重铸", msg, "inscription")
	return {"ok": true, "summary": msg, "cost": cost}


static func get_swappable_item_ids(rd: Node) -> Array[String]:
	var out: Array[String] = []
	var dr: Node = _dr()
	if rd == null or dr == null or not (rd.get("owned_items") is Array):
		return out
	for ov in (rd.get("owned_items") as Array):
		var iid: String = str(ov)
		if iid in out:
			continue
		var it: ItemData = dr.call("get_item", iid) as ItemData
		if it == null or it.is_curse or it.slot_bonus > 0 or PowerCurseItemEffects.is_pool_excluded(it):
			continue
		out.append(iid)
	return out


static func roll_swap_candidates(rd: Node, old_item_id: String, count: int = 3, rng: RandomNumberGenerator = null) -> Array[ItemData]:
	var out: Array[ItemData] = []
	var dr: Node = _dr()
	if rd == null or dr == null:
		return out
	var old_it: ItemData = dr.call("get_item", old_item_id) as ItemData
	if old_it == null:
		return out
	var owned: Array = rd.get("owned_items") as Array
	var core_items: Array = BuildArchetypeService.detect_archetype(rd).get("core_items", [])
	var all_items: Array = dr.call("get_all_items")
	var same_rar: Array[ItemData] = []
	var adj_rar: Array[ItemData] = []
	for iv in all_items:
		var it: ItemData = iv as ItemData
		if it == null or it.item_id == old_item_id or it.is_curse or it.slot_bonus > 0:
			continue
		if not PostBattleLootHelper.can_offer_item(it, owned) or not UnlockService.is_item_unlocked(it.item_id):
			continue
		if it.rarity == old_it.rarity:
			same_rar.append(it)
		else:
			adj_rar.append(it)
	var pool: Array[ItemData] = same_rar if not same_rar.is_empty() else adj_rar
	if pool.is_empty():
		pool = VitalityItemEffects.collect_fallback_items(all_items, {old_item_id: true})
	var r: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "item_swap", int(rd.get("current_wave")))
	# 优先放入流派核心饰品
	var cores: Array[ItemData] = []
	var others: Array[ItemData] = []
	for it: ItemData in pool:
		if it.item_id in core_items:
			cores.append(it)
		else:
			others.append(it)
	RunRngService.shuffle_array(cores, r)
	RunRngService.shuffle_array(others, r)
	for it: ItemData in cores:
		if out.size() >= count:
			break
		out.append(it)
	for it: ItemData in others:
		if out.size() >= count:
			break
		out.append(it)
	return out


static func execute_item_swap(rd: Node, old_id: String, new_id: String) -> Dictionary:
	var dr: Node = _dr()
	if rd == null or dr == null or bool(RunModifierHelper.get_mods(rd).get("shop_item_swap_used", false)):
		return {"ok": false, "summary": "本商店置换次数已用完。"}
	if not (old_id in get_swappable_item_ids(rd)):
		return {"ok": false, "summary": "该饰品不可置换。"}
	var old_it: ItemData = dr.call("get_item", old_id) as ItemData
	var new_it: ItemData = dr.call("get_item", new_id) as ItemData
	var allow_rep: bool = VitalityItemEffects.is_repeatable_fallback_item(new_id) and VitalityItemEffects.is_non_vitality_pool_exhausted(dr.call("get_all_items") as Array, rd.get("owned_items") as Array, int(rd.get("card_slots")), RunMetaHelper.get_card_slot_cap(rd), true)
	if old_it == null or new_it == null or new_it.is_curse or not PostBattleLootHelper.can_offer_item(new_it, rd.get("owned_items") as Array, allow_rep):
		return {"ok": false, "summary": "目标饰品不可领取。"}
	var cost: int = get_swap_cost(rd)
	if not bool(rd.call("spend_gold", cost)):
		return {"ok": false, "summary": "金币不足（需要 %dG）。" % cost}
	var owned: Array = rd.get("owned_items") as Array
	var idx: int = owned.find(old_id)
	if idx >= 0:
		owned.remove_at(idx)
	VitalityItemEffects.revoke_on_swap(rd, old_id)
	var rev_mods: Dictionary = {}
	for k in old_it.stat_mods:
		rev_mods[k] = -float(old_it.stat_mods[k])
	if not rev_mods.is_empty() and rd.has_method("apply_stat_deltas"):
		rd.call("apply_stat_deltas", rev_mods)
	if rd.has_method("acquire_item"):
		rd.call("acquire_item", new_it)
	else:
		owned.append(new_id)
	RunModifierHelper.set_mod(rd, "shop_item_swap_used", true)
	var cnt: int = int(RunModifierHelper.get_mods(rd).get("item_swap_count", 0)) + 1
	RunModifierHelper.set_mod(rd, "item_swap_count", cnt)
	var msg: String = "饰品置换：【%s】→【%s】(-%dG)" % [old_it.item_name, new_it.item_name, cost]
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "饰品置换", msg, "item_swap")
	return {"ok": true, "summary": msg, "cost": cost}


static func roll_targeted_offers(rd: Node, count: int = 4, rng: RandomNumberGenerator = null, mode: String = "archetype") -> Dictionary:
	var dr: Node = _dr()
	if rd == null or dr == null:
		return {"ok": false, "offers": [], "summary": "商店未就绪。"}
	var cost: int = get_targeted_reroll_cost(rd)
	if not bool(rd.call("spend_gold", cost)):
		return {"ok": false, "offers": [], "summary": "金币不足（需要 %dG）。" % cost}
	var cnt: int = int(RunModifierHelper.get_mods(rd).get("shop_targeted_rerolls", 0)) + 1
	RunModifierHelper.set_mod(rd, "shop_targeted_rerolls", cnt)
	var wave: int = int(rd.get("current_wave"))
	var disc: float = float(rd.get("shop_discount_mult"))
	var r: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "targeted_shop", wave + cnt * 17)
	var offers: Array[Dictionary] = ShopService.roll_shop_offers(wave, str(rd.get("selected_theme_id")), count, disc, r)
	var owned_items: Array = rd.get("owned_items") as Array
	var guaranteed: Dictionary = {}
	var sum_txt: String = "定向流派刷新完成 (-%dG)" % cost
	if mode == "vitality":
		var vit_cands: Array[ItemData] = []
		for iv_v in (dr.call("get_all_items") as Array):
			var vit: ItemData = iv_v as ItemData
			if vit == null or not VitalityEconomyService.is_expansion_vitality_item(vit.item_id): continue
			if not PostBattleLootHelper.can_offer_item(vit, owned_items) or not UnlockService.is_item_unlocked(vit.item_id): continue
			if vit.rarity == "common" or (vit.rarity == "rare" and wave >= 3) or (vit.rarity == "epic" and wave >= 5) or (vit.rarity == "legend" and wave >= 8):
				vit_cands.append(vit)
		var picked_v: ItemData = LootRarityHelper.pick_weighted_item(vit_cands, owned_items, [], wave, false, r, 0.95) if not vit_cands.is_empty() else (dr.call("get_item", "filler_spare_sod") as ItemData)
		if picked_v != null:
			guaranteed = ShopService._build_item_offer(picked_v, wave, disc, "生命定向")
		sum_txt = "生命扩容定向刷新完成 (-%dG)" % cost
	else:
		var arch: Dictionary = BuildArchetypeService.detect_archetype(rd)
		for cid_v in (arch.get("core_items", []) as Array):
			var it: ItemData = dr.call("get_item", str(cid_v)) as ItemData
			if it != null and PostBattleLootHelper.can_offer_item(it, owned_items) and UnlockService.is_item_unlocked(it.item_id):
				guaranteed = ShopService._build_item_offer(it, wave, disc, "定向核心")
				break
		if guaranteed.is_empty():
			var owned_tiers: Dictionary = {}
			for s_v in (rd.get("deck") as Array):
				owned_tiers[str((s_v as Dictionary).get("plant_id", ""))] = int((s_v as Dictionary).get("star", 1))
			for pid_v in (arch.get("core_plants", []) as Array):
				var pd: PlantData = dr.call("get_plant", str(pid_v)) as PlantData
				if pd != null and int(owned_tiers.get(pd.plant_id, 0)) < PlantGrowthService.MAX_TIER and UnlockService.is_plant_unlocked(pd.plant_id):
					guaranteed = ShopService._build_plant_offer(pd, 1, wave, disc, "定向核心")
					break
	if not guaranteed.is_empty():
		if offers.is_empty():
			offers.append(guaranteed)
		else:
			offers[0] = guaranteed
	PostBattleLootHelper.apply_on_sale_tag(offers, r)
	return {"ok": true, "offers": offers, "cost": cost, "summary": sum_txt}
