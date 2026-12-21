extends RefCounted
class_name UnlockHooks



const EXTREME_WEATHERS: = ["rain", "blizzard", "thunderstorm", "hail"]
const ICE_CTRL_PLANTS: = ["snow_pea", "ice_shroom", "winter_melon", "kernel_pult"]
const DEFENDER_TYPES: = ["defender"]


static func on_zombie_died(zombie: Node) -> void :
	if zombie == null or not is_instance_valid(zombie):
		return
	var zd: = zombie.get("zombie_data") as ZombieData
	if zd == null:
		return
	var is_boss: = bool(zombie.get("is_boss"))
	var affix: = str(zombie.get("affix_id"))
	var is_elite: = ( not is_boss) and (affix != "")
	UnlockService.record_zombie_kill(zd, is_elite, is_boss)


static func on_plant_placed(plant: Node) -> void :
	if plant == null or not is_instance_valid(plant):
		return
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return
	if ("shroom" in pd.plant_id) or ("mushroom" in pd.tags):
		UnlockService.add_stat("mushrooms_placed", 1, false)


static func on_battle_victory(gm: Node, rd: Node, lives: int) -> Array[Dictionary]:
	if rd == null:
		return []
	UnlockService.set_stat_max("max_card_slots", int(rd.get("card_slots")), false)
	if int(rd.get("wave_mowers_used")) == 0:
		UnlockService.add_stat("flawless_wins", 1, false)
	if lives <= 1:
		UnlockService.add_stat("clutch_wins", 1, false)

	var p_node: = rd.call("get_pending_map_node") as MapNode if rd.has_method("get_pending_map_node") else null
	var theme_id: = str(rd.get("selected_theme_id"))
	var timed: bool = p_node != null and p_node.is_combat_node() and RunTimeService.uses_mainline_clock(rd)
	var night: bool = RunTimeEncounter.time_of_arrival(rd) == "night" if timed else (p_node != null and p_node.time_of_day == "night") or theme_id == "mist_night"
	if night:
		UnlockService.add_stat("night_wins", 1, false)

	if gm != null:
		var grid: Node = gm.get("grid_manager") as Node
		if grid != null and grid.has_method("get_all_plants"):
			var def_cnt: = 0
			for pv in (grid.call("get_all_plants") as Array):
				var p: = pv as Node
				var pd: = p.get("plant_data") as PlantData if (p != null and is_instance_valid(p) and bool(p.get("is_active"))) else null
				if pd != null and (pd.plant_type in DEFENDER_TYPES or pd.plant_id in ["wallnut", "tall_nut", "pumpkin"]):
					def_cnt += 1
			if def_cnt >= 4:
				UnlockService.add_stat("fortress_wins", 1, false)
		var env: Node = gm.get("environment_controller") as Node
		if env != null:
			var wid: = str(env.get("current_primary"))
			if wid != "":
				UnlockService.add_unique_stat("seen_weathers", wid, false)
				if wid in EXTREME_WEATHERS:
					UnlockService.add_stat("extreme_weather_wins", 1, false)

	var is_boss: = p_node != null and p_node.node_type == MapNode.NodeType.BOSS
	var cur_act: = int(rd.get("current_act"))
	var diff_id: = str(rd.get("difficulty_id"))
	var brain_id: = str(rd.get("selected_brain_id"))
	if is_boss:
		UnlockService.set_stat_max("max_act_cleared", cur_act, false)
		if cur_act == 1 and diff_id in ["hard", "nightmare"]:
			UnlockService.add_stat("hard_act1_boss_wins", 1, false)
		if cur_act == 2 or brain_id == "night_shroomer":
			UnlockService.add_stat("mycelium_clear", 1, false)
		if cur_act == 2:
			var ice_cnt: = 0
			for sv in (rd.get("deck") as Array):
				if sv is Dictionary and str((sv as Dictionary).get("plant_id", "")) in ICE_CTRL_PLANTS:
					ice_cnt += 1
			if ice_cnt >= 2:
				UnlockService.add_stat("act2_ice_clear", 1, false)

	if TravelRunService.is_active(rd):
		var t_round: = int(TravelRunService.get_state(rd).get("round", 0))
		UnlockService.set_stat_max("eternal_night_prog", t_round, false)
	elif diff_id in ["hard", "nightmare"] and is_boss and cur_act >= 3:
		UnlockService.set_stat_max("eternal_night_prog", 6, false)

	return UnlockService.evaluate_and_queue(true)


static func on_run_end(victory: bool, rd: Node) -> Array[Dictionary]:
	if rd != null and victory:
		var diff_id: = str(rd.get("difficulty_id"))
		UnlockService.set_stat_max("max_act_cleared", int(rd.get("max_acts")), false)
		if diff_id in ["hard", "nightmare"]:
			UnlockService.set_stat_max("eternal_night_prog", 6, false)
	return UnlockService.evaluate_and_queue(true)
