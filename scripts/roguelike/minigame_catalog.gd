extends RefCounted
class_name MinigameCatalog



const POOL: Array[Dictionary] = [
	{
		"id": "wallnut_bowling", 
		"title": "坚果保龄球", 
		"kind": "battle", 
		"icon_path": "res://assets/cards/bowling/card_explode_o_nut_bowling.png", 
		"desc": "传送带推送坚果滚压尸潮，2波挑战，失败无损生命与推车。", 
	}, 
	{
		"id": "conveyor", 
		"title": "传送带奇袭", 
		"kind": "battle", 
		"icon_path": "res://assets/ui/conveyor/packet_green.png", 
		"desc": "零阳光传送带随机配兵，2波挑战，失败无损生命与推车。", 
	}, 
	{
		"id": "dave_slot_machine", 
		"title": "疯狂戴夫的摇奖机", 
		"kind": "interactive", 
		"icon_path": "res://assets/ui/events/slot_machine_overlay.png", 
		"desc": "拉动摇杆碰碰运气！首次免费，最多可摇 3 次。", 
	}, 
	{
		"id": "vase_breaker", 
		"title": "神秘砸罐子", 
		"kind": "interactive", 
		"icon_path": "res://assets/ui/events/vase_mystery.png", 
		"desc": "点击陶罐敲碎寻宝，最多砸 3 个，小心暗藏僵尸。", 
	}, 
]


static func get_all_ids() -> Array[String]:
	var out: Array[String] = []
	for d in POOL:
		out.append(str(d["id"]))
	return out


static func get_def(mg_id: String) -> Dictionary:
	for d in POOL:
		if str(d["id"]) == mg_id:
			return d.duplicate(true)
	return {}


static func is_battle_kind(mg_id: String) -> bool:
	return str(get_def(mg_id).get("kind", "")) == "battle"


static func get_seen_minigames(rd: Node) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = RunModifierHelper.get_mods(rd).get("seen_minigames", [])
	if raw is Array:
		for v in (raw as Array):
			var s: = str(v)
			if s != "" and not (s in out):
				out.append(s)
	return out


static func mark_minigame_seen(rd: Node, mg_id: String) -> void :
	if rd == null or mg_id == "":
		return
	var cur: = get_seen_minigames(rd)
	if not (mg_id in cur):
		cur.append(mg_id)
		RunModifierHelper.set_mod(rd, "seen_minigames", cur)


static func pick_random_minigame(rd: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	var seen: = get_seen_minigames(rd)
	var fresh: Array[Dictionary] = []
	for d in POOL:
		if not (str(d["id"]) in seen):
			fresh.append(d.duplicate(true))
	if fresh.is_empty():
		RunModifierHelper.set_mod(rd, "seen_minigames", [])
		for d in POOL:
			fresh.append(d.duplicate(true))
	var idx: = rng.randi() % fresh.size() if rng != null else (randi() % fresh.size())
	var picked: Dictionary = fresh[idx]
	mark_minigame_seen(rd, str(picked["id"]))
	return picked


static func set_active_minigame(rd: Node, mg_id: String, act_index: int) -> void :
	if rd == null or mg_id == "":
		return
	RunModifierHelper.set_mod(rd, "active_minigame", {"id": mg_id, "act_index": clampi(act_index, 1, 4)})


static func get_active_minigame(rd: Node) -> Dictionary:
	var raw: Variant = RunModifierHelper.get_mods(rd).get("active_minigame", {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func clear_active_minigame(rd: Node) -> void :
	if rd != null:
		RunModifierHelper.set_mod(rd, "active_minigame", {})


static func is_battle_minigame_active(rd: Node) -> bool:
	var act: = get_active_minigame(rd)
	return not act.is_empty() and is_battle_kind(str(act.get("id", "")))


static func set_result_banner(rd: Node, title: String, detail: String, won: bool) -> void :
	if rd != null:
		RunModifierHelper.set_mod(rd, "minigame_result_banner", {"title": title, "detail": detail, "won": won})


static func consume_result_banner(rd: Node) -> Dictionary:
	if rd == null:
		return {}
	var raw: Variant = RunModifierHelper.get_mods(rd).get("minigame_result_banner", {})
	if not (raw is Dictionary) or (raw as Dictionary).is_empty():
		return {}
	var copy: = (raw as Dictionary).duplicate(true)
	RunModifierHelper.set_mod(rd, "minigame_result_banner", {})
	return copy


static func build_event_payload(rd: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	var mg: = pick_random_minigame(rd, rng)
	var mg_id: = str(mg.get("id", "wallnut_bowling"))
	if str(mg.get("kind", "")) == "interactive":
		return MapEventChainHelper.get_event(mg_id)
	return {
		"id": "dave_minigame", 
		"title": str(mg.get("title", "小游戏")), 
		"teaser": str(mg.get("desc", "")), 
		"desc": str(mg.get("desc", "")), 
		"icon_path": str(mg.get("icon_path", "res://assets/ui/events/slot_machine_overlay.png")), 
		"choices": [
			{
				"label": "接受挑战", 
				"effect_desc": "通关获 +65G 与稀有奖励", 
				"risk_tag": "小游戏", 
				"effect_type": "launch_minigame", 
				"minigame_id": mg_id, 
			}, 
			{
				"label": "婉拒离开", 
				"effect_desc": "+20G", 
				"risk_tag": "跳过", 
				"effect_type": "add_gold", 
				"amount": 20, 
			}, 
		], 
	}
