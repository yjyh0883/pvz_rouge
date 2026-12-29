extends RefCounted
class_name ZombossQueryHelper

## 僵王博士静态查询、行覆盖判定、反制联动与 HUD 标题辅助器（零 Autoload 静态引用）

const ID := "dr_zomboss"


static func is_zomboss(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	return zd != null and zd.zombie_id == ID


static func get_controller(zb: Node) -> Node:
	return zb.get_node_or_null("ZombossBattleController") if is_zomboss(zb) else null


static func is_head_exposed(zb: Node) -> bool:
	var c := get_controller(zb)
	return c != null and bool(c.get("head_exposed"))


static func get_covered_rows(zb: Node) -> Array[int]:
	var out: Array[int] = []
	var c := get_controller(zb)
	if c == null or not bool(c.get("head_exposed")):
		return out
	var hr := int(c.get("head_row"))
	out.append(hr)
	var adj := hr - 1 if hr > 0 else 1
	if not (adj in out):
		out.append(adj)
	return out


static func matches_row(zb: Node, target_row: int) -> bool:
	if is_zomboss(zb):
		return target_row in get_covered_rows(zb)
	return zb != null and zb.has_method("get_row") and int(zb.call("get_row")) == target_row


static func matches_any_row(zb: Node, target_rows: Array[int]) -> bool:
	if is_zomboss(zb):
		for r: int in get_covered_rows(zb):
			if r in target_rows:
				return true
		return false
	return zb != null and zb.has_method("get_row") and (int(zb.call("get_row")) in target_rows)


static func on_row_flame(tree: SceneTree, flame_row: int) -> bool:
	if tree == null:
		return false
	var countered := false
	for ov: Variant in tree.get_nodes_in_group("zomboss_orbs").duplicate():
		var orb := ov as Node
		if orb != null and is_instance_valid(orb) and bool(orb.get("is_active")) and int(orb.get("row")) == flame_row and str(orb.get("orb_type")) == "ice":
			if bool(orb.call("neutralize_by_counter", "flame")):
				countered = true
	return countered


static func on_global_freeze(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var extinguished := false
	for ov: Variant in tree.get_nodes_in_group("zomboss_orbs").duplicate():
		var orb := ov as Node
		if orb != null and is_instance_valid(orb) and bool(orb.get("is_active")) and str(orb.get("orb_type")) == "fire":
			if bool(orb.call("neutralize_by_counter", "freeze")):
				extinguished = true
	for zv: Variant in tree.get_nodes_in_group("zombies"):
		var c := get_controller(zv as Node)
		if c != null and bool(c.get("head_exposed")):
			if extinguished:
				c.set_meta("_head_freeze_chain", 1)
				c.call("enter_head_stun", 6.5, "freeze")
			elif str(c.get("state")) != "head_stunned":
				c.set_meta("_head_freeze_chain", 1)
				c.call("enter_head_stun", 4.0, "freeze")
			else:
				var chain: int = int(c.get_meta("_head_freeze_chain", 1)) + 1
				c.set_meta("_head_freeze_chain", chain)
				if chain == 2:
					c.call("enter_head_stun", maxf(float(c.get("stun_rem")), 1.5), "freeze")
	return extinguished


static func format_hp_title(zb: Node, cfg: Resource) -> String:
	var cfg_title := str(cfg.get("boss_title")) if cfg != null else ""
	var base := cfg_title if cfg_title != "" else "僵王博士"
	var c := get_controller(zb)
	if c == null:
		return base
	var st := str(c.get("state"))
	var otype := str(c.get("orb_type"))
	if st == "head_stunned": return "%s 破防" % base
	if otype == "ice" and st in ["head_enter", "head_attack"]: return "%s 冰球" % base
	if otype == "fire" and st in ["head_enter", "head_attack"]: return "%s 火球" % base
	if bool(c.get("head_exposed")): return "%s 露头%d路" % [base, int(c.get("head_row")) + 1]
	return base
