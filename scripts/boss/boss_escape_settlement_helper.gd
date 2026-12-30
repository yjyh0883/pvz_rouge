extends RefCounted
class_name BossEscapeSettlementHelper

## Boss 重罚逃生结算与「幸存结局」辅助器（无 Autoload 静态引用）

const MOD_SURVIVAL_FLAG: String = "last_run_survival_ending"
const MOD_SURVIVAL_INFO: String = "survival_ending_info"


static func handle_escape_transition(gm: Node, record: Dictionary) -> bool:
	var tree: SceneTree = gm.get_tree() if (gm != null and gm.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	var rd: Node = tree.root.get_node_or_null("RunData") if (tree != null and tree.root != null) else null
	if gm == null or rd == null:
		return false

	GameSpeedHelper.clear_active_scale()
	FactorComposer.clear_time_scale_factor("boss_impact")
	var tac: Node = gm.get("tactical_controller") as Node
	if tac != null and tac.has_method("reset_time_scale"):
		tac.call("reset_time_scale")

	var lives: int = maxi(1, int(gm.get("lives")))
	var mow_u: int = int(rd.get("wave_mowers_used"))
	rd.set("run_lives", lives)
	rd.set("carryover_sun", 0)
	rd.set("shop_discount_mult", 1.0)
	rd.set("shop_offer_count", 4)
	rd.set("shop_heal_used", false)
	BattleMetricsService.finish_battle(false, lives, mow_u)
	if TravelRunService.is_active(rd):
		return TravelBattleBridge.on_battle_escape(gm, rd, lives, record)

	var pending: MapNode = rd.call("get_pending_map_node") as MapNode if rd.has_method("get_pending_map_node") else null
	var act_idx: int = int(rd.get("current_act"))
	var act_cfg: Dictionary = TowerActConfig.get_act(act_idx)
	var node_id: String = pending.node_id if pending != null else ("wave_%d" % int(rd.get("current_wave")))
	var node_name: String = pending.node_name if pending != null else ("第 %d 波" % int(rd.get("current_wave")))
	var penalty: int = int(record.get("penalty", 0))
	var reason: String = str(record.get("reason", "timeout"))
	var boss_name: String = str(record.get("boss_name", "首领"))

	if rd.has_method("complete_pending_node"):
		rd.call("complete_pending_node")
	EndingRouteService.sync_max_acts(rd)

	var has_map: bool = not (rd.get("current_map") as Dictionary).is_empty()
	var max_acts: int = int(rd.get("max_acts"))
	var is_final_escape: bool = (act_idx >= max_acts) or (not has_map)

	var info: Dictionary = {
		"outcome": "escaped",
		"act_index": act_idx,
		"act_name": str(act_cfg.get("name", "第 %d 幕" % act_idx)),
		"node_id": node_id,
		"node_name": node_name,
		"boss_name": boss_name,
		"escape_penalty": penalty,
		"escape_reason": reason,
		"lives_left": lives,
		"mowers_used": mow_u,
		"global_floor": int(rd.call("get_global_floor")) if rd.has_method("get_global_floor") else int(rd.get("current_wave")),
		"total_floors": int(rd.call("get_total_floors")) if rd.has_method("get_total_floors") else int(rd.get("max_waves")),
	}
	RunMetaHelper.record_act_boss_outcome(rd, act_idx, "escaped", boss_name, RunMetaHelper.get_act_boss_id(rd), penalty)

	if is_final_escape:
		RunModifierHelper.set_mod(rd, MOD_SURVIVAL_FLAG, true)
		RunModifierHelper.set_mod(rd, MOD_SURVIVAL_INFO, info)
		rd.set("last_run_victory", false)
		rd.set("act_boss_pending_advance", false)
		rd.set("last_wave_settlement", info)
		RunSaveService.clear_save()
		var save_scr: Script = load("res://scripts/roguelike/save_service.gd") as Script
		if save_scr != null:
			save_scr.call("record_run", false)
		if tree != null and tree.current_scene != null:
			tree.change_scene_to_file("res://scenes/ui/game_over.tscn")
		return true

	rd.set("act_boss_pending_advance", true)
	var next_name: String = "异界罗盘抉择" if EndingRouteService.needs_act_choice(act_idx, rd) else str(TowerActConfig.get_act(act_idx + 1).get("name", "下一幕"))
	var settle_key: String = "%d:%d:%s" % [int(rd.get("run_seed")), act_idx, node_id]
	var settle: Dictionary = info.duplicate(true)
	settle["act_boss_escaped"] = true
	settle["act_boss_cleared"] = false
	settle["next_act_name"] = next_name
	settle["gold_settlement"] = {"total_gold": 0, "grade": "逃", "grade_label": "重罚逃生"}
	settle["total_exp"] = 0
	settle["overlay_dismissed"] = false
	settle["escape_settled_key"] = settle_key
	rd.set("last_wave_settlement", settle)
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	if tree != null and tree.current_scene != null:
		tree.change_scene_to_file("res://scenes/level_select.tscn")
	return true


static func is_survival_ending(rd: Node) -> bool:
	return rd != null and bool(RunModifierHelper.get_mods(rd).get(MOD_SURVIVAL_FLAG, false))


static func get_survival_ending_info(rd: Node) -> Dictionary:
	if rd == null:
		return {}
	var d: Variant = RunModifierHelper.get_mods(rd).get(MOD_SURVIVAL_INFO, {})
	return (d as Dictionary).duplicate(true) if d is Dictionary else {}


static func consume_survival_ending(rd: Node) -> Dictionary:
	var info: Dictionary = get_survival_ending_info(rd)
	if rd != null:
		RunModifierHelper.set_mod(rd, MOD_SURVIVAL_FLAG, false)
	return info


static func format_escape_settlement_note(st: Dictionary) -> String:
	var pen: int = int(st.get("escape_penalty", 0))
	var reason_txt: String = "超时自爆/撤退" if str(st.get("escape_reason", "timeout")) == "timeout" else "首领强闯防线"
	return "触发【%s】：扣除 %d♥ 逃生，未获任何本场奖励（无圣物/金币/经验/结转阳光），下幕不自动回血与修车。" % [reason_txt, pen]


static func cleanup_escaped_boss(gm: Node, zb: ZombieBase, inst_id: int) -> void:
	var tree: SceneTree = gm.get_tree() if (gm != null and gm.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	if tree != null:
		for egg_v: Variant in tree.get_nodes_in_group("pansidong_eggs").duplicate():
			var egg: Node = egg_v as Node
			if egg != null and is_instance_valid(egg) and int(egg.get_meta("boss_egg_owner", 0)) == inst_id:
				egg.queue_free()
		for z_v: Variant in tree.get_nodes_in_group("zombies").duplicate():
			var oz: ZombieBase = z_v as ZombieBase
			if oz == null or not is_instance_valid(oz) or oz == zb:
				continue
			if int(oz.get_meta("boss_summon_owner", 0)) == inst_id or int(oz.get_meta("phase_escort_owner", 0)) == inst_id:
				oz.is_active = false; oz.remove_from_group("zombies"); oz.queue_free()
	ZombieSpatialCache.invalidate()
	if zb == null or not is_instance_valid(zb):
		return
	var parent: Node = zb.get_parent()
	if parent != null:
		var tel: BossTelegraphLayer = parent.get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
		if tel != null: tel.clear_owner(inst_id)
		if DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_ring_burst(parent, zb.position, Color(0.95, 0.32, 0.24, 0.90), 150.0, 0.42)
	var bone: BoneMarshalBattle = BoneMarshalBattle.get_for(zb)
	if bone != null: bone.clear_all()
	ZombieBoneLord.cleanup(zb)
	ZombieRedEyeTyrant.cleanup(zb)
	if ZombossBattleController.is_zomboss(zb):
		var zbc: ZombossBattleController = ZombossBattleController.get_for(zb)
		if zbc != null: zbc.cancel_for_escape()
	zb.remove_from_group("zombies")
	zb.queue_free()
