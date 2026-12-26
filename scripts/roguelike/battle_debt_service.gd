extends RefCounted
class_name BattleDebtService

## 事件「战局债」运行时服务（零 Autoload 静态引用）
## 事件中选高回报风险项后挂起战局债，在下一场真实战斗开局兑现（额外重甲/精英/恶劣天气）。

const DEBT_MOD_KEY: String = "pending_battle_debts"


static func get_pending_debts(rd: Node) -> Array:
	var v: Variant = RunModifierHelper.get_mods(rd).get(DEBT_MOD_KEY, [])
	return (v as Array).duplicate(true) if v is Array else []


static func add_debt(rd: Node, debt: Dictionary) -> void:
	if rd == null or debt.is_empty():
		return
	var cur: Array = get_pending_debts(rd)
	cur.append(debt.duplicate(true))
	RunModifierHelper.set_mod(rd, DEBT_MOD_KEY, cur)


static func clear_debts(rd: Node) -> void:
	if rd != null:
		RunModifierHelper.set_mod(rd, DEBT_MOD_KEY, [])


static func apply_event_choice(run_data: Node, ch: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if run_data == null:
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var parts: Array[String] = []
	var min_rar: String = str(ch.get("min_rarity", ""))
	if min_rar != "":
		parts.append(MapEventChainHelper.grant_item_prefer_rarity(run_data, min_rar, rng))
	elif bool(ch.get("random_item", false)):
		parts.append(MapEventRewardHelper.grant_random_item(run_data, rng))
	if bool(ch.get("upgrade_tier", false)):
		var up: Dictionary = MapEventRewardHelper.apply_plant_pick(run_data, "upgrade_plant_tier_pick", -1, 1, 0, rng)
		parts.append(str(up.get("summary", "完成植物升阶")))
	var g_amt: int = int(ch.get("gold", 0))
	if g_amt > 0:
		run_data.call("add_gold", g_amt)
		parts.append("+%dG" % g_amt)
	var n_sun: int = int(ch.get("next_sun", 0))
	if n_sun > 0:
		var prev_s: int = int(RunModifierHelper.get_mods(run_data).get(CampRestService.SUN_KEY, 0))
		RunModifierHelper.set_mod(run_data, CampRestService.SUN_KEY, prev_s + n_sun)
		parts.append("下战初阳 +%d☀" % n_sun)
	var debt_v: Variant = ch.get("debt", {})
	if debt_v is Dictionary and not (debt_v as Dictionary).is_empty():
		var d: Dictionary = (debt_v as Dictionary).duplicate(true)
		add_debt(run_data, d)
		parts.append("战局债：%s" % str(d.get("label", d.get("kind", "增援"))))
	return {"summary": " · ".join(parts) if not parts.is_empty() else "安然离开。", "gained_levels": 0}


static func apply_pending_battle_effects(gm: Node, rd: Node, active_node: MapNode, _wave_mod: Dictionary, env_hazard: Dictionary) -> void:
	if rd == null or active_node == null or not active_node.is_combat_node():
		return
	var notes: Array[String] = []
	var debts: Array = get_pending_debts(rd)
	if not debts.is_empty():
		clear_debts(rd)
		var act: int = clampi(active_node.act_index, 1, 3)
		for dv in debts:
			var d: Dictionary = dv as Dictionary
			var kind: String = str(d.get("kind", ""))
			var cnt: int = maxi(1, int(d.get("count", 1)))
			if kind == "heavy_ambush":
				var zid: String = "bucket" if act == 1 else ("frost_bucket" if act == 2 else "football")
				for _i: int in range(cnt):
					active_node.spawn_entries.append({"id": zid, "golden": false, "affix": "", "battle_debt": true})
				notes.append("重甲增援×%d" % cnt)
			elif kind == "elite_pursuit":
				var eid: String = "newspaper" if act != 2 else "football"
				for _i: int in range(cnt):
					active_node.spawn_entries.append({"id": eid, "golden": true, "affix": "armored_plus", "battle_debt": true})
				notes.append("精英追击×%d" % cnt)
			elif kind == "storm_debt":
				var next_id: String = "lightning_blackout" if str(env_hazard.get("id", "clear")) in ["rainstorm", "lightning_blackout", "fog_lightning"] else "rainstorm"
				var norm: Dictionary = EnvironmentService.get_hazard_template(next_id)
				for k in norm:
					env_hazard[k] = norm[k]
				notes.append("债约暴雨" if next_id == "rainstorm" else "债约雷暴")
	if not notes.is_empty() and gm != null and gm.get("hud") != null and (gm.get("hud") as Node).has_method("show_toast"):
		(gm.get("hud") as Node).call("show_toast", "战局债触发：" + " · ".join(notes), Color(1.0, 0.56, 0.28))
	ChallengePactService.apply_battle_start(gm, rd, active_node)
