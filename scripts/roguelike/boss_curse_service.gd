extends RefCounted
class_name BossCurseService



const SHOP_PURIFY_COST: = 60
const BOSS_CURSE_MAP: = {
	"a1_football_captain": "curse_warlord_horn", 
	"a1_catapult_siege": "curse_tax_collector", 
	"a1_disco_duke": "curse_chaos_eclipse", 
	"a2_zomboni_emperor": "curse_frost_shackle", 
	"a2_spider_queen": "curse_iron_carapace", 
	"a2_jack_overlord": "curse_chaos_eclipse", 
	"a3_gargantuar_king": "curse_iron_carapace", 
	"a3_baiguling_marshal": "curse_warlord_horn", 
	"a3_dancing_duke": "curse_frost_shackle", 
}


static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml != null else null


static func should_apply_boss_curse(rd: Node) -> bool:
	if rd == null:
		return false
	var diff: = str(rd.get("difficulty_id"))
	return (diff in ["hard", "nightmare"]) or AscensionConfig.get_level(rd) >= 5


static func is_nightmare_tier(rd: Node) -> bool:
	if rd == null:
		return false
	return str(rd.get("difficulty_id")) == "nightmare" or AscensionConfig.get_level(rd) >= 5


static func can_shop_purify(rd: Node) -> bool:
	return not is_nightmare_tier(rd)


static func get_owned_curses(rd: Node) -> Array[String]:
	var out: Array[String] = []
	if rd == null:
		return out
	var owned_v: Variant = rd.get("owned_items")
	if owned_v is Array:
		for ov in (owned_v as Array):
			var iid: = str(ov)
			if PowerCurseItemEffects.is_curse_id(iid) and not (iid in out):
				out.append(iid)
	return out


static func resolve_curse_for_boss(variant_id: String, owned_items: Array, rng: RandomNumberGenerator = null) -> String:
	var mapped: = str(BOSS_CURSE_MAP.get(variant_id, "curse_warlord_horn"))
	if not (mapped in owned_items):
		return mapped
	var rem: Array[String] = []
	for cid in PowerCurseItemEffects.CURSE_ITEM_IDS:
		if not (cid in owned_items):
			rem.append(cid)
	if rem.is_empty():
		return ""
	return rem[rng.randi() % rem.size()] if rng != null else rem[0]


static func compute_coronation_reward(rd: Node) -> Dictionary:
	var curses: = get_owned_curses(rd)
	if curses.is_empty():
		return {"active": false, "curse_count": 0, "gold": 0, "exp_mult_bonus": 0.0, "guarantee_rare": false}
	var per_gold: = 120 if is_nightmare_tier(rd) else 60
	var n: = curses.size()
	return {
		"active": true, 
		"curse_count": n, 
		"gold": n * per_gold, 
		"exp_mult_bonus": float(n) * 0.25, 
		"guarantee_rare": true, 
	}


static func settle_coronation_on_boss_win(rd: Node) -> Dictionary:
	var rew: = compute_coronation_reward(rd)
	if not bool(rew.get("active", false)):
		return rew
	if rd.has_method("add_gold"):
		rd.call("add_gold", int(rew["gold"]))
	RunModifierHelper.set_mod(rd, "coronation_rare_guaranteed", true)
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "逆境加冕 ×%d" % int(rew["curse_count"]), "+%dG · 脑经验+%d%% · 保底稀世" % [int(rew["gold"]), int(round(float(rew["exp_mult_bonus"]) * 100.0))], "coronation")
	return rew


static func apply_post_boss_transition(rd: Node, boss_variant_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if rd == null or not should_apply_boss_curse(rd):
		return {"applied": false, "curse_id": "", "overflow_hp": false}
	var owned_v: Variant = rd.get("owned_items")
	var owned: Array = owned_v if owned_v is Array else []
	var use_r: = rng if rng != null else RunRngService.next_for_run(rd, "boss_curse", int(rd.get("current_act")))
	var cid: = resolve_curse_for_boss(boss_variant_id, owned, use_r)
	if cid == "":
		RunModifierHelper.set_mod(rd, "curse_overflow_hp_mult", 1.1)
		RunModifierHelper.set_mod(rd, "curse_overflow_hp_act", int(rd.get("current_act")))
		RunModifierHelper.set_mod(rd, "last_boss_curse_info", {"boss_variant_id": boss_variant_id, "curse_id": "", "overflow_hp": true})
		return {"applied": false, "curse_id": "", "overflow_hp": true}
	var dr: = _dr()
	var it: ItemData = dr.call("get_item", cid) as ItemData if dr != null else null
	if it != null and rd.has_method("acquire_item"):
		rd.call("acquire_item", it)
	else:
		owned.append(cid)
	var info: = {"boss_variant_id": boss_variant_id, "curse_id": cid, "overflow_hp": false}
	RunModifierHelper.set_mod(rd, "last_boss_curse_info", info)
	return {"applied": true, "curse_id": cid, "overflow_hp": false}


static func get_last_boss_curse_banner(rd: Node) -> Dictionary:
	var v: Variant = RunModifierHelper.get_mods(rd).get("last_boss_curse_info", {})
	return (v as Dictionary).duplicate(true) if v is Dictionary else {}


static func clear_last_boss_curse_banner(rd: Node) -> void :
	if rd != null:
		RunModifierHelper.get_mods(rd).erase("last_boss_curse_info")


static func purify_curse(rd: Node, curse_id: String = "") -> String:
	if rd == null:
		return ""
	var owned_v: Variant = rd.get("owned_items")
	if not (owned_v is Array):
		return ""
	var owned: = owned_v as Array
	var target: = curse_id
	if target == "":
		var curses: = get_owned_curses(rd)
		if curses.is_empty():
			return ""
		target = curses[0]
	var idx: = owned.find(target)
	if idx < 0:
		return ""
	owned.remove_at(idx)
	return target


static func get_overflow_enemy_hp_mult(rd: Node = null) -> float:
	if rd == null:
		var ml: = Engine.get_main_loop() as SceneTree
		rd = ml.root.get_node_or_null("RunData") if ml != null else null
	if rd == null: return 1.0
	var mods: = RunModifierHelper.get_mods(rd)
	return maxf(1.0, float(mods.get("curse_overflow_hp_mult", 1.0))) if int(mods.get("curse_overflow_hp_act", -1)) == int(rd.get("current_act")) else 1.0


static func get_pending_treasure_power(rd: Node) -> ItemData:
	if rd == null or not bool(RunModifierHelper.get_mods(rd).get("coronation_rare_guaranteed", false)): return null
	var rng: = RunRngService.derive_rng(int(rd.get("run_seed")), "coronation_treasure_%s" % rd.get("current_act"))
	return roll_unowned_power_item(rd, rng)


static func roll_unowned_power_item(rd: Node, rng: RandomNumberGenerator = null) -> ItemData:
	var dr: = _dr()
	if dr == null:
		return null
	var owned_v: Variant = rd.get("owned_items") if rd != null else []
	var owned: Array = owned_v if owned_v is Array else []
	var pool: Array[ItemData] = []
	for pid in PowerCurseItemEffects.POWER_ITEM_IDS:
		if not (pid in owned):
			var it: = dr.call("get_item", pid) as ItemData
			if it != null:
				pool.append(it)
	if pool.is_empty():
		return null
	return pool[rng.randi() % pool.size()] if rng != null else pool[0]


static func roll_unowned_curse_item(rd: Node, rng: RandomNumberGenerator = null) -> ItemData:
	var dr: = _dr()
	if dr == null:
		return null
	var owned_v: Variant = rd.get("owned_items") if rd != null else []
	var owned: Array = owned_v if owned_v is Array else []
	var pool: Array[ItemData] = []
	for cid in PowerCurseItemEffects.CURSE_ITEM_IDS:
		if not (cid in owned):
			var it: = dr.call("get_item", cid) as ItemData
			if it != null:
				pool.append(it)
	if pool.is_empty():
		return null
	return pool[rng.randi() % pool.size()] if rng != null else pool[0]


static func black_market_choices(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rd != null and get_owned_curses(rd).size() < PowerCurseItemEffects.CURSE_ITEM_IDS.size():
		var r: = RunRngService.derive_rng(int(rd.get("run_seed")), "black_market_display_%s_%s" % [rd.get("current_act"), rd.get("current_wave")])
		var candidates: Array[String] = PowerCurseItemEffects.POWER_ITEM_IDS.duplicate()
		var dr: = _dr()
		var owned: Array = rd.get("owned_items")
		while not candidates.is_empty() and out.size() < 2:
			var id: String = candidates.pop_at(r.randi_range(0, candidates.size() - 1))
			var it: = dr.call("get_item", id) as ItemData if dr != null and id not in owned else null
			if it != null:
				out.append({"label": it.item_name, "effect_desc": "免费获得，并承受一道未拥有的随机诅咒。", "risk_tag": "稀世换咒", "effect_type": "black_market_pact", "contract_item": id})
		out.append({"label": "领补给", "effect_desc": "获得 120G，并承受一道未拥有的随机诅咒。", "risk_tag": "补给换咒", "effect_type": "black_market_pact", "contract_item": "gold"})
	out.append({"label": "拒绝交易", "effect_desc": "不签契约，获得 25G。", "effect_type": "add_gold", "amount": 25})
	return out


static func apply_black_market_pact(rd: Node, rng: RandomNumberGenerator = null, selected: String = "") -> String:
	var curse_it: = roll_unowned_curse_item(rd, rng)
	if curse_it == null: return "没有未拥有的诅咒可供交换。"
	var power_it: ItemData = null
	if selected.is_empty():
		power_it = roll_unowned_power_item(rd, rng)
	elif selected != "gold":
		var dr: = _dr()
		if selected not in PowerCurseItemEffects.POWER_ITEM_IDS or selected in (rd.get("owned_items") as Array): return "这件饰品不可领取。"
		power_it = dr.call("get_item", selected) as ItemData if dr != null else null
		if power_it == null: return "这件饰品不可领取。"
	var parts: Array[String] = []
	if power_it != null:
		rd.call("acquire_item", power_it)
		parts.append("获得【%s】" % power_it.item_name)
	else:
		rd.call("add_gold", 120)
		parts.append("获得 +120G")
	if curse_it != null:
		rd.call("acquire_item", curse_it)
		parts.append("挂载【%s】" % curse_it.item_name)
	return " · ".join(parts)
