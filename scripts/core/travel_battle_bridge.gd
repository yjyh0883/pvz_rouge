extends RefCounted
class_name TravelBattleBridge

## 战斗、结算与商店场景接入旅行无尽模式的轻量桥接器（为 GameManager / ShopUI 省行，零 Autoload 静态引用）


static func _dr() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func on_battle_start(gm: Node, rd: Node) -> void:
	if gm == null or rd == null or not TravelRunService.is_active(rd):
		return
	var st := TravelRunService.get_state(rd)
	var snap: Array = st.get("board_snapshot", []) as Array if st.get("board_snapshot") is Array else []
	var res := TravelBoardRestore.restore(gm, rd, snap, _dr())
	var reloc: Array = res.get("relocated", []) as Array
	st["pending_relocation"] = reloc
	TravelRunService.set_state(rd, st)
	gm.set_meta("travel_restored_count", int(res.get("restored", 0)))
	var hud := gm.get("hud") as Node
	if hud != null and hud.has_method("show_toast") and int(res.get("restored", 0)) > 0:
		hud.call("show_toast", "旅行防线已继承 %d 株植物%s" % [int(res.get("restored", 0)), "（%d 株待重新部署）" % reloc.size() if not reloc.is_empty() else ""], Color(0.55, 0.96, 0.65))
	if not reloc.is_empty():
		gm.set_meta("travel_prep_delay", 14.0)
		var tray := RelocationTrayBar.new()
		gm.add_child(tray)
		tray.setup(gm, rd, reloc)


static func on_battle_victory(gm: Node, rd: Node, lives: int, rem_sun: int) -> void:
	if gm == null or rd == null:
		return
	var st_r := maxi(1, int(TravelRunService.get_state(rd).get("round", 1)))
	Sfx.jingle("final_victory" if st_r % 6 == 0 else "victory")
	var tac := gm.get("tactical_controller") as Node
	if tac != null:
		tac.call("reset_time_scale")
	var brt := gm.get("brain_runtime") as Node
	if brt != null:
		brt.call("on_wave_finished")
	for child in gm.get_children():
		if (child is Sun or child is GoldCoin) and is_instance_valid(child):
			child.call("collect")
	BattleMetricsService.finish_battle(true, lives, int(rd.get("wave_mowers_used")))
	PlantUsageTracker.finish_battle(gm.get("grid_manager") as Node, rd)
	rd.set("shop_discount_mult", 1.0)
	rd.set("shop_offer_count", 5)
	rd.set("shop_heal_used", false)
	await gm.get_tree().create_timer(0.85).timeout
	if not gm.is_inside_tree():
		return
	var v_grade: String = "S" if (lives >= int(rd.get("wave_start_lives")) and int(rd.get("wave_mowers_used")) == 0) else "A"
	TravelRunService.on_round_cleared(gm, rd, lives, rem_sun)
	VitalityItemEffects.on_battle_victory(rd, v_grade)
	gm.get_tree().change_scene_to_file("res://scenes/ui/travel_hub.tscn")


static func handle_shop_autosave(rd: Node, offers: Array) -> bool:
	if rd == null or not TravelRunService.is_active(rd):
		return false
	var copied: Array[Dictionary] = []
	for o in offers:
		if o is Dictionary:
			copied.append((o as Dictionary).duplicate(true))
	rd.set("saved_shop_offers", copied)
	TravelSaveService.save_travel(rd)
	return true


static func handle_shop_exit(rd: Node, current_offers: Array, go_menu: bool) -> bool:
	if rd == null or not TravelRunService.is_active(rd):
		return false
	var ml := Engine.get_main_loop() as SceneTree
	if go_menu:
		handle_shop_autosave(rd, current_offers)
		if ml != null:
			ml.change_scene_to_file("res://scenes/main_menu.tscn")
		return true
	var locked: Array[Dictionary] = []
	for o in current_offers:
		if o is Dictionary and bool((o as Dictionary).get("locked", false)) and not bool((o as Dictionary).get("sold", false)):
			locked.append((o as Dictionary).duplicate(true))
	rd.set("locked_shop_offers", locked)
	rd.set("shop_discount_mult", 1.0)
	rd.set("shop_offer_count", 4)
	rd.set("free_rerolls", 0)
	var saved_empty: Array[Dictionary] = []
	rd.set("saved_shop_offers", saved_empty)
	TravelSaveService.save_travel(rd)
	if ml != null:
		ml.change_scene_to_file("res://scenes/ui/travel_hub.tscn")
	return true


static func on_battle_escape(gm: Node, rd: Node, lives: int, record: Dictionary) -> bool:
	if rd == null or not TravelRunService.is_active(rd):
		return false
	var st: Dictionary = TravelRunService.get_state(rd)
	var r: int = maxi(1, int(st.get("round", 1)))
	if gm != null and gm.get("grid_manager") != null:
		st["board_snapshot"] = TravelBoardSnapshot.capture(gm.get("grid_manager") as Node)
	st["pending_relocation"] = []
	st["ocd_relocate_grace"] = false
	rd.set("run_lives", clampi(lives, 1, RunModifierHelper.get_max_lives(rd)))
	rd.set("carryover_sun", 0)
	rd.set("shop_discount_mult", 1.0)
	rd.set("shop_offer_count", 5)
	rd.set("shop_heal_used", false)
	var pen: int = int(record.get("penalty", VitalityEconomyService.get_next_boss_penalty(rd)))
	var settle: Dictionary = {
		"outcome": "escaped",
		"travel_round": r,
		"travel_boss_escaped": true,
		"boss_name": str(record.get("boss_name", "首领")),
		"escape_penalty": pen,
		"escape_reason": str(record.get("reason", "timeout")),
		"lives_left": clampi(lives, 1, RunModifierHelper.get_max_lives(rd)),
		"total_exp": 0,
		"gold_settlement": {"total_gold": 0, "grade": "逃", "grade_label": "重罚逃生"},
		"overlay_dismissed": true,
	}
	rd.set("last_wave_settlement", settle)
	st["round"] = r + 1
	rd.set("current_wave", 21 + r + 1)
	st["pending_contract"] = (r % 3 == 0)
	st["pending_migration"] = (r % 3 == 0)
	st["pending_boss_relic"] = false
	st["shop_open"] = (r % 3 == 0)
	st["shop_visited_round"] = 0
	TravelRunService.set_state(rd, st)
	RunTimeService.advance_hours(rd, 1)
	TravelRunService.clear_active_battle_node()
	TravelSaveService.save_travel(rd)
	var tree: SceneTree = gm.get_tree() if (gm != null and gm.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	if tree != null and tree.current_scene != null:
		tree.change_scene_to_file("res://scenes/ui/travel_hub.tscn")
	return true
