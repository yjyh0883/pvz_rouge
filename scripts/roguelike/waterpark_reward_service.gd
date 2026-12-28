extends RefCounted
class_name WaterparkRewardService

## Bonus water-themed choices are independent of normal post-battle plant loot.
const ITEM_IDS: Array[String] = ["anchor_amulet", "folding_planter", "storm_copper_bell", "tidal_moss_stone", "lotus_cradle"]
const STAGE: String = "waterpark_reward_stage"
const CHOICES: String = "waterpark_items"
const PICK: String = "waterpark_item_pick"


static func grant(rd: Node, node: MapNode, settle: Dictionary) -> void:
	if rd == null or node == null or node.terrain_preset != WaterMapDirector.WATERPARK or node.node_type != MapNode.NodeType.BATTLE:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = tree.root.get_node_or_null("DataRegistry") if tree != null else null
	if dr == null:
		return
	var mods: Dictionary = RunModifierHelper.get_mods(rd)
	var claims: Dictionary = mods.get("waterpark_reward_claims", {})
	var claim_id: String = "%d:%s" % [node.act_index, node.node_id]
	if claims.has(claim_id):
		return
	var owned: Array = rd.get("owned_items") if rd.get("owned_items") is Array else []
	var choices: Array[Dictionary] = []
	var ids: Array[String] = ITEM_IDS.duplicate()
	RunRngService.shuffle_array(ids, RunRngService.next_for_run(rd, "waterpark_rewards", node.wave_num))
	for id: String in ids:
		var it: ItemData = dr.call("get_item", id) as ItemData
		if it == null or not PostBattleLootHelper.can_offer_item(it, owned) or not UnlockService.is_item_unlocked(id) or not ItemPoolPolicy.can_drop_outside_shop(id) or ItemPoolPolicy.is_shop_only_item(it):
			continue
		choices.append({"kind": "item", "item_id": id, "name": it.item_name, "rarity": it.rarity, "desc": it.description, "icon_path": it.icon_path})
		if choices.size() == 3:
			break
	claims[claim_id] = true
	mods["waterpark_reward_claims"] = claims
	rd.set("run_modifiers", mods)
	if choices.size() < 3:
		rd.call("add_gold", 20)
		settle["waterpark_fallback_gold"] = 20
		return
	settle[CHOICES] = choices
	settle[STAGE] = "plant"


static func move_to_item(rd: Node) -> bool:
	var st: Dictionary = rd.get("last_wave_settlement") as Dictionary
	if str(st.get(STAGE, "")) != "plant" or (st.get(CHOICES, []) as Array).is_empty():
		return false
	st[STAGE] = "item"
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	return true


static func save_plant_pick(rd: Node, plant_id: String) -> void:
	var st: Dictionary = rd.get("last_wave_settlement") as Dictionary
	if (str(st.get(STAGE, "")) != "plant" and int(st.get("waterpark_fallback_gold", 0)) <= 0) or str(st.get("waterpark_plant_pick", "")) != "":
		return
	st["waterpark_plant_pick"] = plant_id
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")


static func save_pick(rd: Node, item_id: String) -> bool:
	var st: Dictionary = rd.get("last_wave_settlement") as Dictionary
	if str(st.get(STAGE, "")) != "item" or str(st.get(PICK, "")) != "":
		return false
	var choices: Array = st.get(CHOICES, [])
	if not choices.any(func(c: Dictionary) -> bool: return str(c.get("item_id", "")) == item_id):
		return false
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = tree.root.get_node_or_null("DataRegistry") if tree != null else null
	var it: ItemData = dr.call("get_item", item_id) as ItemData if dr != null else null
	if it == null or not PostBattleLootHelper.can_offer_item(it, rd.get("owned_items") as Array):
		return false
	rd.call("acquire_item", it)
	st[PICK] = item_id
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	return true


static func finish(rd: Node) -> void:
	var st: Dictionary = rd.get("last_wave_settlement") as Dictionary
	if str(st.get(STAGE, "")) == "item" or int(st.get("waterpark_fallback_gold", 0)) > 0:
		st[STAGE] = "done"
		RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
