extends RefCounted
class_name ChallengePactService

## 普通难度（及全难度）第二幕起可选「挑战契约」（主动换取逆境加冕 / 双词缀精英赏金）
## 零 Autoload 静态引用，兼容独立 --script 编译边界。

const ACTIVE_MOD_KEY: String = "active_challenge_pact"
const SIGNED_ACTS_KEY: String = "signed_pact_acts"
const CURSE_SIGN_GOLD: int = 35
const ELITE_DUEL_GOLD: int = 55
const ELITE_DUEL_CELLS: int = 50


static func get_active_pact(rd: Node) -> Dictionary:
	var v: Variant = RunModifierHelper.get_mods(rd).get(ACTIVE_MOD_KEY, {})
	return (v as Dictionary).duplicate(true) if v is Dictionary else {}


static func _get_signed_acts(rd: Node) -> Array:
	var v: Variant = RunModifierHelper.get_mods(rd).get(SIGNED_ACTS_KEY, [])
	return (v as Array).duplicate() if v is Array else []


static func is_node_signed(rd: Node, node: MapNode) -> bool:
	if rd == null or node == null:
		return false
	var p: Dictionary = get_active_pact(rd)
	return not p.is_empty() and int(p.get("act", -1)) == node.act_index and int(p.get("col", -1)) == node.col and str(p.get("node_id", "")) == node.node_id


static func can_sign_pact(rd: Node, node: MapNode) -> bool:
	if rd == null or node == null:
		return false
	if int(rd.get("current_act")) < 2:
		return false
	if not (node.node_type in [MapNode.NodeType.ELITE, MapNode.NodeType.BOSS]):
		return false
	if not get_active_pact(rd).is_empty():
		return false
	return not (node.act_index in _get_signed_acts(rd))


static func get_available_pacts(rd: Node, node: MapNode) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_sign_pact(rd, node):
		return out
	if BossCurseService.roll_unowned_curse_item(rd, RunRngService.derive_rng(int(rd.get("run_seed")), "pact_peek", node.wave_num)) != null:
		out.append({
			"kind": "curse_coronation",
			"title": "逆境诅咒契约",
			"desc": "立即获 +%dG 并挂载 1 道诅咒，幕底首领触发【逆境加冕】" % CURSE_SIGN_GOLD,
		})
	out.append({
		"kind": "elite_duel",
		"title": "精英双词缀契约",
		"desc": "本战追加 1 名词缀精英，胜利额外获 +%dG / +%d 脑细胞" % [ELITE_DUEL_GOLD, ELITE_DUEL_CELLS],
	})
	return out


static func sign_pact(rd: Node, node: MapNode, kind: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if not can_sign_pact(rd, node):
		return {"ok": false, "summary": "当前节点无法签署挑战契约。"}
	var use_r: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "challenge_pact", node.wave_num)
	var signed: Array = _get_signed_acts(rd)
	var pact: Dictionary = {
		"kind": kind,
		"act": node.act_index,
		"col": node.col,
		"node_id": node.node_id,
		"curse_id": "",
	}
	var summary: String = ""
	if kind == "curse_coronation":
		var curse_it: ItemData = BossCurseService.roll_unowned_curse_item(rd, use_r)
		if curse_it == null:
			return {"ok": false, "summary": "已无未拥有诅咒可用。"}
		pact["curse_id"] = curse_it.item_id
		if rd.has_method("acquire_item"):
			rd.call("acquire_item", curse_it)
		else:
			(rd.get("owned_items") as Array).append(curse_it.item_id)
		if rd.has_method("add_gold"):
			rd.call("add_gold", CURSE_SIGN_GOLD)
		summary = "已签【逆境诅咒契约】：+%dG · 挂载【%s】（幕底首领触发逆境加冕）" % [CURSE_SIGN_GOLD, curse_it.item_name]
	elif kind == "elite_duel":
		summary = "已签【精英双词缀契约】：本战追加词缀精英，胜后 +%dG/+%d 脑细胞" % [ELITE_DUEL_GOLD, ELITE_DUEL_CELLS]
	else:
		return {"ok": false, "summary": "未知契约类型。"}

	signed.append(node.act_index)
	RunModifierHelper.set_mod(rd, SIGNED_ACTS_KEY, signed)
	RunModifierHelper.set_mod(rd, ACTIVE_MOD_KEY, pact)
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "挑战契约", summary, "challenge_pact")
	return {"ok": true, "summary": summary, "pact": pact}


static func apply_battle_start(gm: Node, rd: Node, active_node: MapNode) -> String:
	if rd == null or active_node == null or not active_node.is_combat_node():
		return ""
	var pact: Dictionary = get_active_pact(rd)
	if pact.is_empty():
		return ""
	if str(pact.get("kind", "")) != "elite_duel":
		return ""
	if int(pact.get("act", -1)) != active_node.act_index or int(pact.get("col", -1)) != active_node.col:
		return ""
	var eid: String = "football" if active_node.act_index >= 3 else "frost_bucket"
	var affix: String = "armored_plus"
	active_node.spawn_entries.append({
		"id": eid,
		"golden": true,
		"affix": affix,
		"challenge_pact": true,
	})
	var txt: String = "挑战契约生效：追加双词缀精英【%s】" % eid
	if gm != null and gm.get("hud") != null and (gm.get("hud") as Node).has_method("show_toast"):
		(gm.get("hud") as Node).call("show_toast", txt, Color(1.0, 0.70, 0.25))
	return txt


static func on_battle_won(rd: Node, node: MapNode, settle: Dictionary) -> Dictionary:
	if rd == null:
		return {}
	var pact: Dictionary = get_active_pact(rd)
	if pact.is_empty():
		return {}
	var is_match: bool = node != null and int(pact.get("act", -1)) == node.act_index and int(pact.get("col", -1)) == node.col
	if not is_match:
		return {}
	RunModifierHelper.set_mod(rd, ACTIVE_MOD_KEY, {})
	if str(pact.get("kind", "")) == "elite_duel":
		if rd.has_method("add_gold"):
			rd.call("add_gold", ELITE_DUEL_GOLD)
		if rd.has_method("add_brain_cells"):
			rd.call("add_brain_cells", ELITE_DUEL_CELLS)
		var reward: Dictionary = {"kind": "elite_duel", "gold": ELITE_DUEL_GOLD, "cells": ELITE_DUEL_CELLS}
		settle["challenge_pact_reward"] = reward
		return reward
	return {"kind": str(pact.get("kind", ""))}
