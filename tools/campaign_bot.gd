extends Node

# Keep the real board, spawner, combat and losses. Replace the victory screen
# transition so that the driver can settle exactly once and choose the next node.
class BotBattle extends GameManager:
	func _finish_wave_and_transition() -> void:
		if brain_runtime:
			brain_runtime.on_wave_finished()
		for c: Node in get_children():
			if c is Sun or c is GoldCoin:
				c.collect()
		RunData.record_battle_outcome(lives, current_sun)
		BattleMetricsService.finish_battle(true, lives, RunData.wave_mowers_used)
		PlantUsageTracker.finish_battle(grid_manager, RunData)

const BUILDS: Array[String] = ["barrage", "control", "ash", "fortress", "solar", "swarm", "gold"]
const MAIN: Array[String] = ["peashooter", "snow_pea", "peashooter", "peashooter", "peashooter", "puff_shroom", "peashooter"]
const SPECIAL: Array[String] = ["threepeater", "kernel_pult", "jalapeno", "wallnut", "threepeater", "fume_shroom", "repeater"]
const ITEMS: Array = [
	["pressure_nozzle", "star_compass", "ricochet_pod"],
	["butter_jar", "shatter_prism", "frost_core"],
	["ash_hourglass", "blast_detonator", "phoenix_fuse"],
	["spiky_bark", "bastion_plate", "aegis_resonator"],
	["sun_prism", "solar_capacitor", "golden_fertilizer"],
	["spore_censer", "night_dew", "mycelium_network"],
	["gilded_metronome", "pressure_nozzle", "star_compass"],
]

var build: int = 0
var route_seed: int = 1
var shop_mode: String = "fixed"
var brain_mode: String = "neutral"
var diff_mode: String = "normal"
var bot_strategy: String = "strategic"
var asc_lv: int = 0
var zero_plant_anomalies: int = 0
var purchases: Array[String] = []
var placements: Dictionary = {}
var elapsed: float = 0.0
var first_mower_floor: int = -1
var first_t3_floor: int = -1
var first_t4_floor: int = -1
var act_entry_lives_lost: Dictionary = {"1": 0, "2": 0, "3": 0}
var missing_counter_battles: int = 0
var total_battles: int = 0
var legendaries_acquired: Dictionary = {}
var legendaries_placed: Dictionary = {}
var boss_kills: Array[Dictionary] = []
var dps_by_act: Dictionary = {"1": [], "2": [], "3": []}
var _concurrent_mech_peak: int = 0
var total_game_sec: float = 0.0
var _stall_x: Array[float] = [2000.0, 2000.0, 2000.0, 2000.0, 2000.0]
var _stall_t: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var game_scene: PackedScene = preload("res://scenes/game.tscn")


func _ready() -> void:
	if not ProjectSettings.globalize_path("user://").contains("PVZ_Campaign_Bot_"):
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	build = int(args[0])
	var start_seed: int = int(args[1])
	var count: int = int(args[2])
	shop_mode = str(args[3]) if args.size() > 3 else "fixed"
	brain_mode = str(args[4]) if args.size() > 4 else "neutral"
	diff_mode = str(args[5]) if args.size() > 5 else "normal"
	bot_strategy = str(args[6]) if args.size() > 6 else "strategic"
	asc_lv = int(args[7]) if args.size() > 7 else 0
	for s: int in range(start_seed, start_seed + count):
		route_seed = s
		var status: String = await campaign()
		var core_list: Array = ITEMS[build] as Array
		var core_hit: int = 0
		for cid_v in core_list:
			if str(cid_v) in RunData.owned_items:
				core_hit += 1
		var max_tier: int = 1
		var deck_final: Array[Dictionary] = []
		for slot_v in RunData.deck:
			if slot_v is Dictionary:
				var sd: Dictionary = slot_v as Dictionary
				var spid: String = str(sd.get("plant_id", ""))
				var spd: PlantData = DataRegistry.get_plant(spid)
				max_tier = maxi(max_tier, int(sd.get("star", 1)))
				deck_final.append({"id": spid, "star": int(sd.get("star", 1)), "rarity": StarterShopService.get_plant_rarity(spd)})
		var avg_dps_by_act: Dictionary = {}
		for ak: String in ["1", "2", "3"]:
			var arr_d: Array = dps_by_act.get(ak, []) as Array
			if arr_d.is_empty():
				avg_dps_by_act[ak] = 0.0
			else:
				var sum_d: float = 0.0
				for dv: Variant in arr_d:
					sum_d += float(dv)
				avg_dps_by_act[ak] = snappedf(sum_d / float(arr_d.size()), 0.1)
		var res: Dictionary = {
			"build": BUILDS[build],
			"seed": s,
			"status": status,
			"floor": RunData.current_wave,
			"lives": RunData.run_lives,
			"kills": RunData.total_zombies_killed,
			"purchases": purchases.duplicate(),
			"plants": placements.duplicate(),
			"owned_items": RunData.owned_items.duplicate(),
			"core_items_hit": core_hit,
			"core_items_total": core_list.size(),
			"first_mower_floor": first_mower_floor,
			"first_t3_floor": first_t3_floor,
			"first_t4_floor": first_t4_floor,
			"act_entry_lives_lost": act_entry_lives_lost.duplicate(true),
			"missing_counter_battles": missing_counter_battles,
			"total_battles": total_battles,
			"legendaries_acquired": legendaries_acquired.keys(),
			"legendaries_placed": legendaries_placed.keys(),
			"boss_kills": boss_kills.duplicate(true),
			"deck_final": deck_final,
			"avg_dps_by_act": avg_dps_by_act,
			"gold_earned": RunData.total_gold_earned,
			"gold_spent": RunData.total_gold_spent,
			"gold_left": RunData.gold,
			"max_tier": max_tier,
			"total_game_sec": snappedf(total_game_sec, 0.1),
			"shop_mode": shop_mode,
			"brain_mode": brain_mode,
			"difficulty": diff_mode,
			"bot_strategy": bot_strategy,
			"ascension": asc_lv,
			"zero_plant_anomalies": zero_plant_anomalies,
		}
		print("RESULT ", JSON.stringify(res))
	get_tree().quit()


func campaign() -> String:
	purchases.clear()
	placements.clear()
	first_mower_floor = -1
	first_t3_floor = -1
	first_t4_floor = -1
	act_entry_lives_lost = {"1": 0, "2": 0, "3": 0}
	missing_counter_battles = 0
	total_battles = 0
	legendaries_acquired.clear()
	legendaries_placed.clear()
	boss_kills.clear()
	dps_by_act = {"1": [], "2": [], "3": []}
	_concurrent_mech_peak = 0
	total_game_sec = 0.0
	zero_plant_anomalies = 0
	BattleMetricsService.reset_run_history()
	seed(route_seed)
	var picks: Array[String] = ["sun_shroom" if build == 5 else "sunflower", MAIN[build], SPECIAL[build]]
	var init_brain: String = "ocd" if brain_mode == "neutral" else brain_mode
	if StarterShopService.get_remaining_gold(init_brain, diff_mode, picks, DataRegistry) < 0:
		return "invalid_budget"
	if not StarterShopService.evaluate_starter_readiness(init_brain, picks, diff_mode, DataRegistry)["can_start"]:
		return "invalid_deck"
	RunData.start_brain_run(init_brain, picks, "day_frontyard", diff_mode, route_seed)
	if asc_lv > 0:
		AscensionConfig.apply_run_start(RunData, asc_lv)
	if brain_mode == "neutral":
		RunData.selected_brain_id = ""
		RunData.selected_hero_id = ""
	RunData.ensure_map_initialized()
	_sync_loadout()
	for step: int in range(36):
		var cur: MapNode = RunData.get_current_map_node()
		var next: MapNode = null
		for n: MapNode in cur.connected_nodes:
			if next == null or priority(n) < priority(next):
				next = n
		if next == null:
			return "invalid_path"
		RunData.select_pending_node(next)
		seed(route_seed * 100 + step)
		if not next.is_combat_node():
			if next.node_type == MapNode.NodeType.REST:
				var max_l: int = RunModifierHelper.get_max_lives(RunData)
				if RunData.run_lives < max_l or not RunData.damaged_mower_rows.is_empty():
					if RunData.run_lives < max_l:
						RunData.heal_run_lives(BalanceCurveService.get_rest_heal(RunData.current_act, max_l, AscensionConfig.get_level(RunData)))
					CampRestService.repair_camp_mowers(RunData)
				else:
					var train_idx: int = _pick_camp_train_slot() if bot_strategy == "strategic" else -1
					if train_idx >= 0:
						MapEventRewardHelper.apply_plant_pick(RunData, "grant_plant_exp_pick", train_idx, 1, 0, null, true)
						_update_progression_milestones(step + 1)
					else:
						RunData.add_brain_cells(BalanceCurveService.get_rest_cells(RunData.current_act))
			elif next.node_type == MapNode.NodeType.TREASURE:
				var tr: Dictionary = BalanceCurveService.get_treasure_rewards(RunData.current_act)
				RunData.add_gold(int(tr.get("gold", 85)))
				RunData.add_brain_cells(int(tr.get("cells", 140)))
			elif next.node_type == MapNode.NodeType.EVENT and bot_strategy == "strategic":
				var eid: String = next.event_id if next.event_id != "" else MapEventService.pick_random_event_id(RunRngService.derive_rng(route_seed, "bot_ev", step), next.act_index)
				var ev: Dictionary = MapEventService.get_event_for_run(eid, RunData)
				var chs: Array = ev.get("choices", []) as Array
				if not chs.is_empty():
					var pick_i: int = 0
					if eid == "dave_secret_vault" and RunData.run_lives >= 3 and chs.size() >= 2:
						pick_i = 1
					elif eid == "gene_anvil":
						pick_i = 0
					MapEventService.apply_choice(RunData, ev, pick_i)
			RunData.complete_pending_node()
			if next.node_type == MapNode.NodeType.SHOP:
				shop()
			continue

		_sync_loadout(next)
		if bot_strategy == "strategic" and diff_mode == "normal" and RunData.current_act == 2 and next.node_type == MapNode.NodeType.ELITE and RunData.run_lives >= 4 and ChallengePactService.can_sign_pact(RunData, next):
			ChallengePactService.sign_pact(RunData, next, "elite_duel")
		var plants_before: int = RunData.total_plants_placed
		var lives_before: int = RunData.run_lives
		var missing_crit: Array[String] = ShopCounterHelper.collect_missing_for_single_node(RunData.deck, RunData.owned_items, next)
		_concurrent_mech_peak = 0
		total_battles += 1
		if not missing_crit.is_empty():
			missing_counter_battles += 1
		_stall_x = [2000.0, 2000.0, 2000.0, 2000.0, 2000.0]
		_stall_t = [0.0, 0.0, 0.0, 0.0, 0.0]
		var gm: GameManager = game_scene.instantiate() as GameManager
		gm.set_script(BotBattle)
		get_tree().root.add_child(gm)
		elapsed = 0.0
		var clock: int = Time.get_ticks_msec()
		while gm.game_state == GameManager.GameState.PLAYING and elapsed < 600.0:
			if int(round(elapsed * 12.0)) % 6 == 0:
				act(gm)
			await get_tree().process_frame
			elapsed += get_process_delta_time()
		var won: bool = gm.game_state == GameManager.GameState.WAVE_CLEAR
		if not won and RunData.run_lives > 0:
			var alive_info: Array = []
			var active_rows: Dictionary = {}
			for zv in get_tree().get_nodes_in_group("zombies"):
				if zv is ZombieBase and (zv as ZombieBase).is_active:
					var zb: ZombieBase = zv as ZombieBase
					active_rows[zb.row] = true
					alive_info.append({
						"id": zb.zombie_data.zombie_id if zb.zombie_data != null else "?",
						"row": zb.row,
						"x": int(zb.position.x),
						"eat": zb.is_eating,
						"hp": int(zb.current_health),
						"armor": int(zb.current_armor_health),
					})
			var row_plants: Array = []
			if gm.grid_manager != null:
				for p_v in gm.grid_manager.get_all_plants():
					if p_v is PlantBase and (p_v as PlantBase).is_active and active_rows.has((p_v as PlantBase).grid_pos.y):
						var pb: PlantBase = p_v as PlantBase
						row_plants.append({
							"id": pb.plant_data.plant_id if pb.plant_data != null else "?",
							"gp": [pb.grid_pos.x, pb.grid_pos.y],
						})
			var diag: Dictionary = {
				"floor": step + 1,
				"sun": gm.current_sun,
				"spawner": {
					"is_spawning": gm.zombie_spawner.is_spawning if gm.zombie_spawner != null else false,
					"is_waiting": gm.zombie_spawner.is_waiting_for_wave if gm.zombie_spawner != null else false,
					"queue": gm.zombie_spawner.spawn_queue.size() if gm.zombie_spawner != null else -1,
					"clear_emitted": gm.zombie_spawner.clear_emitted if gm.zombie_spawner != null else false,
				},
				"wave_director": {
					"sub_index": gm.wave_director.sub_index if gm.wave_director != null else -1,
					"total_waves": gm.wave_director.total_waves if gm.wave_director != null else -1,
					"pending": gm.wave_director._pending if gm.wave_director != null else false,
					"timer": snappedf(gm.wave_director._timer, 0.01) if gm.wave_director != null else -1.0,
				},
				"alive": alive_info,
				"plants_on_rows": row_plants,
			}
			print("TIMEOUT_DIAG ", JSON.stringify(diag))
		var m_used: int = RunData.wave_mowers_used
		if m_used > 0 and first_mower_floor < 0:
			first_mower_floor = step + 1
		BattleMetricsService.finish_battle(won, gm.lives, m_used)
		var m: Dictionary = BattleMetricsService.get_last_metrics()
		var game_sec: float = float(m.get("duration_game_sec", elapsed))
		total_game_sec += game_sec
		var plants_delta: int = RunData.total_plants_placed - plants_before
		var sun_sp: int = int(m.get("sun_spent", 0))
		var is_zero_anom: bool = (not won) and (step + 1 > 1) and (sun_sp == 0) and (plants_delta == 0)
		if is_zero_anom:
			zero_plant_anomalies += 1
		var lives_lost_floor: int = maxi(0, lives_before - gm.lives)
		var local_col: int = next.col if next.col > 0 else (((step) % BalanceCurveService.LAYERS_PER_ACT) + 1)
		if local_col >= 1 and local_col <= 3 and act_entry_lives_lost.has(str(next.act_index)):
			act_entry_lives_lost[str(next.act_index)] = int(act_entry_lives_lost[str(next.act_index)]) + lives_lost_floor
		var act_key: String = str(clampi(next.act_index, 1, 3))
		(dps_by_act[act_key] as Array).append(float(m.get("avg_dps", 0.0)))
		if next.node_type == MapNode.NodeType.BOSS or str(m.get("boss_id", "")) != "":
			boss_kills.append({
				"act": next.act_index,
				"floor": step + 1,
				"boss_id": str(m.get("boss_id", "")),
				"ehp": int(round(float(m.get("boss_initial_ehp", 0.0)))),
				"kill_sec": snappedf(float(m.get("boss_kill_duration", -1.0)), 0.1),
				"armor_break_sec": snappedf(float(m.get("boss_armor_break_duration", -1.0)), 0.1),
				"victory": won,
			})
		var cur_max_tier: int = _update_progression_milestones(step + 1)
		var floor_log: Dictionary = {
			"seed": route_seed,
			"floor": step + 1,
			"local_col": local_col,
			"act": next.act_index,
			"kind": next.node_type,
			"terrain": next.terrain_preset,
			"tod": next.time_of_day,
			"hazard": str(next.env_hazard.get("id", "clear")),
			"won": won,
			"lives": gm.lives,
			"lives_lost_this_floor": lives_lost_floor,
			"missing_critical_tags": missing_crit,
			"max_plant_tier": cur_max_tier,
			"concurrent_mech_peak": _concurrent_mech_peak,
			"seconds": int(round(game_sec)),
			"mowers": m_used,
			"plants": RunData.total_plants_placed,
			"plants_delta": plants_delta,
			"kills": RunData.total_zombies_killed,
			"gold": RunData.gold,
			"real_ms": Time.get_ticks_msec() - clock,
			"avg_dps": snappedf(float(m.get("avg_dps", 0.0)), 0.1),
			"total_dmg": int(round(float(m.get("total_damage", 0.0)))),
			"boss_id": str(m.get("boss_id", "")),
			"boss_ehp": int(round(float(m.get("boss_initial_ehp", 0.0)))),
			"boss_kill_sec": snappedf(float(m.get("boss_kill_duration", -1.0)), 0.1),
			"sun_collected": int(m.get("sun_collected", 0)),
			"sun_spent": sun_sp,
			"loadout": RunData.battle_loadout.duplicate(),
			"zero_plant_anomaly": is_zero_anom,
		}
		print("FLOOR ", JSON.stringify(floor_log))
		var victory: bool = false
		if won:
			victory = TowerActConfig.finalize_battle_settlement(RunData, gm.lives, gm.current_sun, LastStandService.is_latched(gm))
		gm.queue_free()
		FactorComposer.set_pause_factor(get_tree(), "game_over", false)
		await get_tree().process_frame
		await get_tree().process_frame
		if not won:
			return "loss" if RunData.run_lives <= 0 else "timeout"
		if victory:
			return "win"
		_claim_post_battle_rewards(next)
		_update_progression_milestones(step + 1)
		shop()
		_update_progression_milestones(step + 1)
		if RunData.act_boss_pending_advance:
			var choices: Array[Dictionary] = TowerActConfig.roll_boss_relic_choices(RunData.boss_relics, 3, RunRngService.derive_rng(route_seed, "bot_relic", step))
			if not choices.is_empty():
				RunData.apply_boss_relic(str(choices[0]["id"]))
			RunData.advance_to_next_act()
	return "invalid_end"


func priority(n: MapNode) -> int:
	var base: int = [4, 5, 2, 0, 0, 0, 3, 1][n.node_type]
	if bot_strategy == "basic":
		return base
	if n.is_combat_node():
		if n.terrain_preset in ["roof", "scorch_roof"] and RunData.find_plant_slot("flower_pot") < 0:
			base += 10
		elif n.terrain_preset in ["pool", "pool_canal"] and RunData.find_plant_slot("lily_pad") < 0 and RunData.find_plant_slot("cattail") < 0 and RunData.find_plant_slot("sea_shroom") < 0:
			base += 3
	return base


func _claim_post_battle_rewards(node: MapNode) -> void:
	var st: Dictionary = RunData.last_wave_settlement
	if node.is_early_boss():
		var e_plants: Array = st.get("early_plants", []) as Array
		_pick_best_plant_reward(e_plants)
		var e_items: Array = st.get("early_items", []) as Array
		if not e_items.is_empty():
			_pick_best_item_reward(e_items, false)
	elif node.node_type == MapNode.NodeType.BATTLE:
		var p_rew: Array[Dictionary] = PostBattleLootHelper.roll_battle_plant_rewards(RunData, false, 3)
		_pick_best_plant_reward(p_rew)
	elif node.node_type == MapNode.NodeType.ELITE:
		var i_rew: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(RunData, 2)
		_pick_best_item_reward(i_rew, true)
	_sync_loadout()


func _pick_best_plant_reward(cands: Array) -> void:
	if cands.is_empty():
		return
	var best_idx: int = -1
	var best_score: float = -999.0
	var full: bool = RunData.deck.size() >= RunData.MAX_ROSTER_SIZE
	var missing_crit: Array[String] = (ShopCounterHelper.collect_missing_counter_tags(RunData, RunData.get_current_map_node(), 3)["missing_critical"] as Array[String]) if bot_strategy == "strategic" else ([] as Array[String])
	for i in range(cands.size()):
		var c: Dictionary = cands[i] as Dictionary
		var pid: String = str(c.get("plant_id", ""))
		var owned_idx: int = RunData.find_plant_slot(pid)
		if full and owned_idx < 0:
			continue
		var sc: float = 10.0
		var pd_c: PlantData = DataRegistry.get_plant(pid)
		if bot_strategy == "strategic" and owned_idx < 0 and not missing_crit.is_empty():
			for tg: String in missing_crit:
				if ShopCounterHelper.has_counter_for_tag([{"plant_id": pid, "star": 1}], [], tg):
					sc += 60.0
					break
		if bot_strategy == "strategic" and pd_c != null and StarterShopService.get_plant_rarity(pd_c) == "legend" and pd_c.upgrade_from != "" and RunData.find_plant_slot(pd_c.upgrade_from) >= 0:
			sc += 75.0
		if pid == MAIN[build] or pid == SPECIAL[build]:
			sc += 80.0
		elif pid in ["sunflower", "sun_shroom", "wallnut", "tall_nut", "cherry_bomb", "jalapeno", "snow_pea", "winter_melon", "melon_pult", "cattail"]:
			sc += 35.0
		if owned_idx >= 0:
			var t: int = int((RunData.deck[owned_idx] as Dictionary).get("star", 1))
			if t < PlantGrowthService.MAX_TIER:
				sc += 45.0
		sc += float(int(c.get("star", 1))) * 8.0
		if sc > best_score:
			best_score = sc
			best_idx = i
	if best_idx >= 0:
		var picked: Dictionary = cands[best_idx] as Dictionary
		RunData.add_plant_card(str(picked.get("plant_id", "")), int(picked.get("star", 1)), true)


func _pick_best_item_reward(cands: Array, allow_skip_gold: bool) -> void:
	var best_idx: int = -1
	var best_score: float = -999.0
	var core_list: Array = ITEMS[build] as Array
	for i in range(cands.size()):
		var c: Dictionary = cands[i] as Dictionary
		var iid: String = str(c.get("item_id", ""))
		var it: ItemData = DataRegistry.get_item(iid)
		if it == null or not PostBattleLootHelper.can_offer_item(it, RunData.owned_items):
			continue
		var sc: float = _score_item(it, core_list)
		if sc > best_score:
			best_score = sc
			best_idx = i
	if best_idx >= 0 and (not allow_skip_gold or best_score >= 25.0):
		var picked: Dictionary = cands[best_idx] as Dictionary
		var it_p: ItemData = DataRegistry.get_item(str(picked.get("item_id", "")))
		if it_p != null:
			RunData.acquire_item(it_p)
	elif allow_skip_gold:
		RunData.add_gold(PostBattleLootHelper.ELITE_SKIP_GOLD)


func _score_item(it: ItemData, core_list: Array) -> float:
	if it == null:
		return -100.0
	if it.item_id in core_list and not (it.item_id in RunData.owned_items):
		return 100.0
	if it.item_id.begins_with("curse_"):
		return -50.0
	var sc: float = 35.0
	if it.slot_bonus > 0:
		sc += 20.0
	var offer: Dictionary = {"kind": "item", "item_id": it.item_id, "rarity": it.rarity}
	var prev: Dictionary = ShopOfferPreviewHelper.compute_offer_synergy_preview(offer, RunData)
	if not (prev["activated"] as Array).is_empty():
		sc += 30.0
	elif not (prev["progress"] as Array).is_empty():
		sc += 12.0
	if it.rarity == "legend":
		sc += 20.0
	elif it.rarity == "epic":
		sc += 14.0
	elif it.rarity == "rare":
		sc += 7.0
	if it.item_id in RunData.owned_items:
		sc -= 25.0
	return sc


func _pick_camp_train_slot() -> int:
	var best_idx: int = -1
	var best_sc: float = -1.0
	for i: int in range(RunData.deck.size()):
		var sd: Dictionary = RunData.deck[i] as Dictionary
		if int(sd.get("star", 1)) >= PlantGrowthService.MAX_TIER:
			continue
		var pid: String = str(sd.get("plant_id", ""))
		var sc: float = 10.0
		if pid == MAIN[build]:
			sc += 100.0
		elif pid == SPECIAL[build]:
			sc += 80.0
		var pd: PlantData = DataRegistry.get_plant(pid)
		if pd != null and StarterShopService.get_plant_rarity(pd) in ["common", "rare"]:
			sc += 15.0
		if sc > best_sc:
			best_sc = sc
			best_idx = i
	return best_idx


func _update_progression_milestones(floor_no: int) -> int:
	var max_t: int = 1
	for slot_v: Variant in RunData.deck:
		if slot_v is Dictionary:
			var sd: Dictionary = slot_v as Dictionary
			var pid: String = str(sd.get("plant_id", ""))
			var st: int = int(sd.get("star", 1))
			max_t = maxi(max_t, st)
			if st >= 3 and first_t3_floor < 0:
				first_t3_floor = floor_no
			if st >= 4 and first_t4_floor < 0:
				first_t4_floor = floor_no
			var pd: PlantData = DataRegistry.get_plant(pid)
			if pd != null and StarterShopService.get_plant_rarity(pd) == "legend":
				legendaries_acquired[pid] = true
	return max_t


func _sync_loadout(next_node: MapNode = null) -> void:
	var priority_ids: Array[String] = []
	if next_node != null and next_node.is_combat_node():
		if next_node.terrain_preset in ["roof", "scorch_roof"] and RunData.find_plant_slot("flower_pot") >= 0:
			priority_ids.append("flower_pot")
		if next_node.terrain_preset in ["pool", "pool_canal"] and RunData.find_plant_slot("lily_pad") >= 0:
			priority_ids.append("lily_pad")
		if bot_strategy == "strategic":
			var node_crit: Array[String] = ShopCounterHelper.collect_missing_for_single_node([], [], next_node)
			for sv_c: Variant in RunData.deck:
				if sv_c is Dictionary:
					var cpid: String = str((sv_c as Dictionary).get("plant_id", ""))
					var cpd: PlantData = DataRegistry.get_plant(cpid)
					if cpd != null and StarterShopService.get_plant_rarity(cpd) == "legend" and not (cpid in priority_ids):
						if cpd.upgrade_from != "" and RunData.find_plant_slot(cpd.upgrade_from) >= 0 and not (cpd.upgrade_from in priority_ids):
							priority_ids.append(cpd.upgrade_from)
						priority_ids.append(cpid)
					for tg: String in node_crit:
						if ShopCounterHelper.has_counter_for_tag([{"plant_id": cpid, "star": 1}], [], tg) and not (cpid in priority_ids):
							priority_ids.append(cpid)
							break
	for pid in ["sun_shroom" if build == 5 else "sunflower", MAIN[build], SPECIAL[build]]:
		if not (pid in priority_ids):
			priority_ids.append(pid)
	var selected: Array[String] = []
	for pid in priority_ids:
		if RunData.find_plant_slot(pid) >= 0 and not (pid in selected) and selected.size() < RunData.card_slots:
			selected.append(pid)
	var rest: Array[String] = []
	for sv in RunData.deck:
		var pid: String = str((sv as Dictionary).get("plant_id", ""))
		if pid != "" and not (pid in selected) and not (pid in rest):
			rest.append(pid)
	rest.sort_custom(func(a: String, b: String) -> bool:
		var ia: int = RunData.find_plant_slot(a)
		var ib: int = RunData.find_plant_slot(b)
		var ta: int = int((RunData.deck[ia] as Dictionary).get("star", 1)) if ia >= 0 else 1
		var tb: int = int((RunData.deck[ib] as Dictionary).get("star", 1)) if ib >= 0 else 1
		return ta > tb
	)
	for pid in rest:
		if selected.size() >= RunData.card_slots:
			break
		selected.append(pid)
	RunData.set_battle_loadout(selected)


func _process_level_ups() -> void:
	var guard: int = 0
	while RunData.pending_level_ups > 0 and guard < 20:
		guard += 1
		var choices: Array[Dictionary] = ShopService.roll_level_up_choices(4)
		if choices.is_empty():
			RunData.pending_level_ups = 0
			break
		var best_c: Dictionary = choices[0]
		var best_s: float = -1.0
		for c in choices:
			var sc: float = 10.0
			var k: String = str(c.get("kind", ""))
			if k == "duo": sc = 50.0
			elif k == "mutator": sc = 40.0
			elif k == "brain_trait": sc = 35.0
			elif str(c.get("rarity", "")) == "epic": sc = 28.0
			elif str(c.get("rarity", "")) == "rare": sc = 20.0
			if str(c.get("arch", "")) == BUILDS[build]:
				sc += 25.0
			if sc > best_s:
				best_s = sc
				best_c = c
		LevelUpChipHelper.apply_picked_chip(RunData, best_c)


func shop() -> void:
	EconomyService.begin_shop_visit(RunData)
	_process_level_ups()
	if not RunData.damaged_mower_rows.is_empty() and RunData.spend_gold(EconomyService.get_mower_repair_cost(RunData)):
		RunData.repair_all_mowers()
	if RunData.run_lives <= 2 and RunData.spend_gold(EconomyService.get_heal_life_cost(RunData)):
		RunData.heal_run_lives(1)
	if shop_mode == "random":
		_shop_random()
	else:
		_shop_fixed()
	if bot_strategy == "strategic":
		_spend_strategic_sinks()
	_process_level_ups()
	EconomyService.end_shop_visit(RunData)
	_sync_loadout()


func _spend_strategic_sinks() -> void:
	var core_list: Array = ITEMS[build] as Array
	if RunData.gold >= 180 and not RunData.deck.is_empty():
		var main_idx: int = RunData.find_plant_slot(MAIN[build])
		if main_idx >= 0:
			var cur_ins: String = str((RunData.deck[main_idx] as Dictionary).get("inscription", ""))
			var want_ins: String = "vanguard" if build in [3, 5] else "sniper"
			var ins_cost: int = CardInscriptionService.get_workshop_cost(RunData)
			if cur_ins == "" and RunData.gold >= ins_cost + 80:
				CardInscriptionService.apply_to_slot(RunData, main_idx, want_ins, ins_cost, ItemRelicBonusHelper.get_free_inscriptions(RunData) > 0)
			elif cur_ins != "" and cur_ins != want_ins and RunData.gold >= ShopSpecialServices.get_reforge_cost(RunData) + 120:
				ShopSpecialServices.reforge_inscription(RunData, main_idx, want_ins)
		if RunData.current_act >= 2:
			var extra_candidates: Array[String] = [SPECIAL[build]]
			for lpid_v in RunData.battle_loadout:
				var lpid: String = str(lpid_v)
				if lpid != MAIN[build] and lpid != SPECIAL[build] and not (lpid in ["flower_pot", "lily_pad", "sunflower", "sun_shroom"]):
					if extra_candidates.size() < 3:
						extra_candidates.append(lpid)
			for epid in extra_candidates:
				var eidx: int = RunData.find_plant_slot(epid)
				if eidx < 0:
					continue
				var ecur: String = str((RunData.deck[eidx] as Dictionary).get("inscription", ""))
				if ecur != "":
					continue
				var eins_cost: int = CardInscriptionService.get_workshop_cost(RunData)
				if RunData.gold < eins_cost + 90:
					break
				var ewant: String = "vanguard" if (epid in ["wallnut", "tall_nut", "explode_o_nut", "giant_wallnut", "pumpkin", "puff_shroom", "fume_shroom", "gloom_shroom", "garlic"]) else "sniper"
				CardInscriptionService.apply_to_slot(RunData, eidx, ewant, eins_cost, ItemRelicBonusHelper.get_free_inscriptions(RunData) > 0)
	if RunData.gold >= 110 and str(ShopPromoHelper.get_active_promo(RunData).get("id", "")) == "mystery_box":
		ShopPromoHelper.buy_mystery_box(RunData)
	if RunData.current_act >= 2:
		for tid: String in ["shovel", "mower", "chrono"]:
			if ToolUpgradeService.can_upgrade(tid, RunData) and ToolUpgradeService.get_level(tid, RunData) == 1:
				var tinfo: Dictionary = ToolUpgradeService.get_next_upgrade(tid, RunData)
				var tcost: int = int(tinfo.get("cost", 999))
				if RunData.gold >= tcost + 140 and RunData.spend_gold(tcost):
					ToolUpgradeService.upgrade_tool(RunData, tid)
					break
	if RunData.gold >= 220 and ShopSpecialServices.can_swap_item(RunData):
		var worst_id: String = ""
		var worst_sc: float = 42.0
		for sid in ShopSpecialServices.get_swappable_item_ids(RunData):
			var it_s: ItemData = DataRegistry.get_item(sid)
			var sc_s: float = _score_item(it_s, core_list)
			if sc_s < worst_sc:
				worst_sc = sc_s
				worst_id = sid
		if worst_id != "":
			var cands: Array[ItemData] = ShopSpecialServices.roll_swap_candidates(RunData, worst_id, 3)
			var best_cand: ItemData = null
			var best_csc: float = worst_sc + 10.0
			for c_it in cands:
				var csc: float = _score_item(c_it, core_list)
				if csc > best_csc:
					best_csc = csc
					best_cand = c_it
			if best_cand != null:
				ShopSpecialServices.execute_item_swap(RunData, worst_id, best_cand.item_id)


func _shop_fixed() -> void:
	var main: String = MAIN[build]
	var special: String = SPECIAL[build]
	var plan: Array[String] = [
		ITEMS[build][0], main, special, ITEMS[build][1], main, main, ITEMS[build][2],
		special, main, main, main, special, special, special, special, special,
	]
	for _k: int in range(2):
		if purchases.size() >= plan.size():
			_shop_random()
			break
		var id: String = str(plan[purchases.size()])
		var item: ItemData = DataRegistry.get_item(id)
		var price: int = EconomyService.get_item_offer_price(item, RunData.current_wave) if item != null else EconomyService.get_plant_offer_price(DataRegistry.get_plant(id), 1, RunData.current_wave)
		if build == 6 and purchases.size() > 1 and RunData.gold < 150 + price:
			break
		if not RunData.spend_gold(price):
			break
		if item != null:
			RunData.acquire_item(item)
		else:
			RunData.add_plant_card(id)
		purchases.append(id)


func _shop_random() -> void:
	var core_list: Array = ITEMS[build] as Array
	var up_tags: Array = MapGenerator.get_upcoming_counter_tags(RunData.get_current_map_node(), 3)
	var reserve: int = 150 if build == 6 else 60
	var offers: Array[Dictionary] = ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, 4, RunData.shop_discount_mult)
	PostBattleLootHelper.apply_on_sale_tag(offers)
	ShopPromoHelper.roll_and_apply(RunData, offers)
	var max_buys: int = 2 if bot_strategy == "basic" else 4
	var max_rerolls: int = 1 if bot_strategy == "basic" else 3
	var targeted_done: int = 0
	var rerolls: int = 0
	var bought: int = 0
	while bought < max_buys:
		var best_idx: int = -1
		var best_sc: float = 20.0
		for i in range(offers.size()):
			var o: Dictionary = offers[i]
			if bool(o.get("sold", false)):
				continue
			var price: int = int(o.get("price", 999))
			var sc: float = _score_offer(o, core_list, [] if bot_strategy == "basic" else up_tags)
			if build == 6 and bought >= 1 and RunData.gold < reserve + price and not (bot_strategy == "strategic" and sc >= 70.0):
				continue
			if RunData.gold < price:
				continue
			if sc > best_sc:
				best_sc = sc
				best_idx = i
		if best_idx < 0:
			if bot_strategy == "strategic" and targeted_done < 2 and RunData.gold >= ShopSpecialServices.get_targeted_reroll_cost(RunData) + reserve + 140:
				var tr_res: Dictionary = ShopSpecialServices.roll_targeted_offers(RunData, 4)
				if bool(tr_res.get("ok", false)):
					targeted_done += 1
					offers.assign(tr_res["offers"] as Array)
					continue
			var r_cost: int = EconomyService.get_reroll_cost(rerolls)
			if rerolls < max_rerolls and RunData.gold >= r_cost + reserve + 50:
				if RunData.spend_gold(r_cost):
					rerolls += 1
					offers = ShopService.roll_shop_offers(RunData.current_wave, RunData.selected_theme_id, 4, RunData.shop_discount_mult)
					PostBattleLootHelper.apply_on_sale_tag(offers)
					ShopPromoHelper.apply_on_reroll(RunData, offers)
					continue
			break
		var pick: Dictionary = offers[best_idx]
		var p_cost: int = int(pick.get("price", 0))
		if not RunData.spend_gold(p_cost):
			break
		if str(pick.get("kind", "")) == "item":
			var it: ItemData = DataRegistry.get_item(str(pick.get("item_id", "")))
			if it != null:
				RunData.acquire_item(it)
				purchases.append(it.item_id)
		else:
			var pid: String = str(pick.get("plant_id", ""))
			RunData.add_plant_card(pid, int(pick.get("star", 1)), true)
			ShopPromoHelper.apply_bogo_if_needed(RunData, pick)
			purchases.append(pid)
		pick["sold"] = true
		bought += 1


func _best_offer_score(offers: Array[Dictionary], core_list: Array, up_tags: Array = []) -> float:
	var best: float = -100.0
	for o in offers:
		best = maxf(best, _score_offer(o, core_list, up_tags))
	return best


func _score_offer(o: Dictionary, core_list: Array, up_tags: Array = []) -> float:
	if str(o.get("kind", "")) == "item":
		return _score_item(DataRegistry.get_item(str(o.get("item_id", ""))), core_list)
	var pid: String = str(o.get("plant_id", ""))
	var owned_idx: int = RunData.find_plant_slot(pid)
	var full: bool = RunData.deck.size() >= RunData.MAX_ROSTER_SIZE
	if full and owned_idx < 0:
		return -10.0
	var sc: float = 15.0
	var pd_o: PlantData = DataRegistry.get_plant(pid)
	if bot_strategy == "strategic" and owned_idx < 0:
		var missing_crit_o: Array[String] = ShopCounterHelper.collect_missing_counter_tags(RunData, RunData.get_current_map_node(), 3)["missing_critical"] as Array[String]
		for tg_o: String in missing_crit_o:
			if ShopCounterHelper.has_counter_for_tag([{"plant_id": pid, "star": 1}], [], tg_o):
				sc += 60.0
				break
	if bot_strategy == "strategic" and pd_o != null and StarterShopService.get_plant_rarity(pd_o) == "legend" and pd_o.upgrade_from != "" and RunData.find_plant_slot(pd_o.upgrade_from) >= 0:
		sc += 75.0
	if pid == "flower_pot" and ("roof" in up_tags) and owned_idx < 0:
		sc += 65.0
	elif pid == "lily_pad" and ("pool" in up_tags) and owned_idx < 0:
		sc += 55.0
	var prev: Dictionary = ShopOfferPreviewHelper.compute_offer_synergy_preview(o, RunData)
	if not (prev["activated"] as Array).is_empty():
		sc += 65.0
	if owned_idx >= 0:
		var t: int = int((RunData.deck[owned_idx] as Dictionary).get("star", 1))
		if t < PlantGrowthService.MAX_TIER:
			sc += 75.0 if (pid == MAIN[build] or pid == SPECIAL[build]) else 50.0
	elif pid == MAIN[build] or pid == SPECIAL[build]:
		sc += 55.0
	elif pid in ["wallnut", "tall_nut", "cherry_bomb", "jalapeno", "snow_pea", "winter_melon", "melon_pult", "cattail", "lily_pad", "flower_pot"]:
		sc += 35.0
	return sc


func act(gm: GameManager) -> void:
	for c: Node in gm.get_children():
		if (c is Sun and not c.collected) or c is GoldCoin:
			c.collect()
	for d: Node in get_tree().get_nodes_in_group("brain_drops"):
		if is_instance_valid(d):
			d.collect()
	if gm.wave_director != null and gm.zombie_spawner != null:
		var ws: Dictionary = gm.wave_director.get_wait_state(gm.zombie_spawner)
		var wk: String = str(ws.get("kind", ""))
		if wk == "surge_call":
			var take_surge: bool = (bot_strategy == "strategic") and gm.lives >= 3 and RunData.wave_mowers_used == 0 and elapsed < 220.0
			gm.wave_director.skip_wait(gm.zombie_spawner, take_surge)
		elif wk == "intermission" or wk == "boss_call":
			gm.wave_director.skip_wait(gm.zombie_spawner, false)

	var grid: GridManager = gm.grid_manager
	var threat: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var front: Array[float] = [2000.0, 2000.0, 2000.0, 2000.0, 2000.0]
	var has_flying: bool = false
	var has_armor: bool = false
	var live_mechs: Dictionary = {}
	for z: Node in get_tree().get_nodes_in_group("zombies"):
		if z is ZombieBase and z.is_active and z.row >= 0 and z.row < 5:
			threat[z.row] += 1.0 + maxf(0.0, (1000.0 - z.position.x) / 180.0)
			front[z.row] = minf(front[z.row], z.position.x)
			if not z.is_boss and z.zombie_data != null:
				var mg_live: String = SpawnBudgetGuard.get_concurrent_mech_group(z.zombie_data.zombie_id)
				if mg_live != "":
					live_mechs[mg_live] = true
			if ZombieExtendedTraits.is_flying(z):
				has_flying = true
			if z.current_armor_health > 0.0:
				has_armor = true
	if live_mechs.size() > _concurrent_mech_peak:
		_concurrent_mech_peak = live_mechs.size()
	var power: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var producers: int = 0
	var magnets: int = 0
	var pot_count: int = 0
	var lily_count: int = 0
	var row_pots: Array[int] = [0, 0, 0, 0, 0]
	var on_roof: bool = RoofLayoutHelper.is_roof_active(grid)
	var non_attackers: Array[String] = [
		"wallnut", "tall_nut", "explode_o_nut", "giant_wallnut", "pumpkin",
		"lily_pad", "flower_pot", "garlic", "torchwood", "potato_mine",
		"grave_buster", "coffee_bean", "plantern", "marigold", "blover",
		"magnet_shroom", "ice_shroom", "cherry_bomb", "jalapeno", "squash",
		"gold_magnet", "hypno_shroom", "tangle_kelp", "doom_shroom",
	]
	var gold_magnets: int = 0
	var row_garlic: Array[bool] = [false, false, false, false, false]
	var row_torch: Array[bool] = [false, false, false, false, false]
	var row_walls: Array[int] = [0, 0, 0, 0, 0]
	for p: Node in grid.get_all_plants():
		if p is CobCannon and not (p as CobCannon).auto_aim:
			(p as CobCannon).set_auto_aim(true)
		if p.plant_data == null:
			continue
		var pid: String = p.plant_data.plant_id
		if pid == "flower_pot":
			pot_count += 1
			if p.grid_pos.y >= 0 and p.grid_pos.y < 5:
				row_pots[p.grid_pos.y] += 1
		elif pid == "lily_pad":
			lily_count += 1
		elif pid == "garlic" and p.grid_pos.y >= 0 and p.grid_pos.y < 5:
			row_garlic[p.grid_pos.y] = true
		elif pid == "torchwood" and p.grid_pos.y >= 0 and p.grid_pos.y < 5:
			row_torch[p.grid_pos.y] = true
		elif pid in ["wallnut", "tall_nut", "explode_o_nut", "giant_wallnut"] and p.grid_pos.y >= 0 and p.grid_pos.y < 5:
			row_walls[p.grid_pos.y] += 1
		if pid in ["sunflower", "sun_shroom"]:
			producers += 1
		elif pid == "magnet_shroom":
			magnets += 1
		elif pid == "gold_magnet":
			gold_magnets += 1
		elif pid == "threepeater":
			var t_rng: float = HeavyOrdnanceService.adjust_effective_range(p, p.plant_data.attack_range if p.plant_data.attack_range > 0.0 else 900.0)
			for j: int in range(maxi(0, p.grid_pos.y - 1), mini(5, p.grid_pos.y + 2)):
				if front[j] >= 1900.0 or (front[j] - p.position.x) <= t_rng + 40.0:
					power[j] += 1.0
		elif pid in ["cattail", "winter_melon", "melon_pult", "gloom_shroom", "repeater"]:
			var a_rng: float = HeavyOrdnanceService.adjust_effective_range(p, p.plant_data.attack_range if p.plant_data.attack_range > 0.0 else 900.0)
			if pid == "cattail" or front[p.grid_pos.y] >= 1900.0 or (front[p.grid_pos.y] - p.position.x) <= a_rng + 40.0:
				power[p.grid_pos.y] += 2.0
		elif not (pid in non_attackers):
			var b_rng: float = HeavyOrdnanceService.adjust_effective_range(p, p.plant_data.attack_range if p.plant_data.attack_range > 0.0 else 900.0)
			if front[p.grid_pos.y] >= 1900.0 or (front[p.grid_pos.y] - p.position.x) <= b_rng + 40.0:
				power[p.grid_pos.y] += 1.0

	# Unstick lanes where a blocking non-attacker permanently halts a zombie (e.g. baiguling_skull NECK-F) in a 0-DPS lane.
	for sr: int in range(5):
		if front[sr] < 1900.0 and absf(front[sr] - _stall_x[sr]) <= 10.0:
			_stall_t[sr] += 0.5
		else:
			_stall_x[sr] = front[sr]
			_stall_t[sr] = 0.0
		if _stall_t[sr] >= 12.0 and power[sr] == 0.0:
			var blocker: PlantBase = null
			var best_bx: float = -1.0
			for bp_v in grid.get_plants_in_row(sr):
				if not (bp_v is PlantBase):
					continue
				var bp: PlantBase = bp_v as PlantBase
				if not bp.is_active or bp.plant_data == null:
					continue
				var bpid: String = bp.plant_data.plant_id
				if not (bpid in non_attackers) and not (bpid in ["sunflower", "sun_shroom"]):
					continue
				if bp.position.x <= front[sr] + 24.0 and bp.position.x >= front[sr] - 130.0 and bp.position.x > best_bx:
					best_bx = bp.position.x
					blocker = bp
			if blocker != null:
				gm.shovel_plant_at(blocker.grid_pos)
			_stall_t[sr] = 0.0

	var undefended_threat: bool = false
	for ur: int in range(5):
		if threat[ur] > 0.0 and power[ur] == 0.0:
			undefended_threat = true
			break

	var best: float = -1.0
	var target: Vector2i = Vector2i.ZERO
	var chosen: int = -1
	for card: PlantCard in gm.hud.plant_cards:
		if card.plant_data == null or card.is_on_cooldown:
			continue
		var pd: PlantData = card.plant_data
		var id: String = pd.plant_id
		var cost: int = card.get_effective_sun_cost()
		if cost > gm.current_sun:
			continue
		for row: int in range(5):
			var cols: Array = [1, 2, 3, 4, 0, 5, 6]
			var score: float = threat[row] * 4.0 + 6.0 - power[row] * 3.0
			match id:
				"sunflower", "sun_shroom":
					if producers >= 5 or elapsed > 85.0:
						continue
					score = (15.0 if producers < 2 else 7.0) - threat[row]
					cols = [0, 1]
				"wallnut", "tall_nut", "spikeweed":
					if bot_strategy == "basic":
						if threat[row] == 0.0:
							continue
						score = 9.0 + threat[row] * 3.0 - power[row]
						cols = [5, 6, 4]
					else:
						if id != "spikeweed" and row_walls[row] >= 1:
							continue
						if threat[row] == 0.0 or (power[row] == 0.0 and front[row] > 380.0):
							continue
						if id != "spikeweed" and undefended_threat and gm.current_sun < 150 and front[row] > 380.0:
							continue
						score = (7.0 if (build != 3 or power[row] > 0.0) else 3.0) + threat[row] * 3.0 - power[row]
						var has_short: bool = (build == 5) or ItemRelicBonusHelper.has_item("lead_pea_clip") or ItemRelicBonusHelper.has_item("heavy_muzzle_brake") or ItemRelicBonusHelper.has_item("tungsten_rifling")
						cols = [4, 5, 3] if (has_short or build == 3) else [5, 6, 4]
				"explode_o_nut":
					if threat[row] == 0.0:
						continue
					if bot_strategy == "strategic" and (row_walls[row] >= 1 or (undefended_threat and gm.current_sun < 150 and front[row] > 380.0)):
						continue
					score = 8.0 + threat[row] * 3.0 - power[row]
					cols = [5, 6, 4]
				"garlic":
					if threat[row] < 1.5 or power[row] > 0.0 or row_garlic[row]:
						continue
					score = 4.0 + threat[row]
					cols = [6, 5, 4]
				"torchwood":
					if power[row] <= 0.0 or row_torch[row]:
						continue
					score = 7.0 + threat[row] * 1.5
					cols = [4, 5, 3]
				"grave_buster", "coffee_bean", "plantern", "marigold":
					continue
				"gold_magnet":
					if magnets <= 0 or gold_magnets >= 1:
						continue
					score = 9.0
					cols = [2, 3, 1]
				"twin_sunflower":
					if elapsed > 120.0:
						continue
					score = 13.0 - threat[row]
					cols = [0, 1]
				"gatling_pea":
					score = threat[row] * 4.5 + 10.0 - power[row] * 2.0
					cols = [1, 2, 3, 4, 0]
				"spikerock":
					if threat[row] == 0.0:
						continue
					score = 12.0 + threat[row] * 2.5
					cols = [5, 6, 4]
				"hypno_shroom":
					if front[row] > 600.0 or threat[row] < 2.0:
						continue
					score = 11.0 + threat[row]
					cols = [5, 4, 6, 3]
				"tangle_kelp":
					if grid.get_terrain_at(row, 4) != TerrainRule.TerrainType.WATER or threat[row] < 1.0:
						continue
					score = 22.0 + threat[row] * 2.0
					cols = [5, 6, 4, 3, 2]
				"doom_shroom":
					if threat[0] + threat[1] + threat[2] + threat[3] + threat[4] < 10.0 and front[row] > 420.0:
						continue
					score = 48.0 + threat[row]
					var dfc: int = clampi(RoofLayoutHelper.world_col(grid, front[row]), 0, 7)
					var d_cols: Array = []
					for dcc in [dfc, maxi(0, dfc - 1), mini(7, dfc + 1), 6, 5, 4, 3, 2, 1, 0]:
						if not (dcc in d_cols):
							d_cols.append(dcc)
					cols = d_cols
				"scaredy_shroom":
					cols = [0, 1, 2]
				"cactus":
					score += 12.0 if has_flying else 1.0
				"pumpkin":
					if threat[row] == 0.0:
						continue
					score = 6.0 + threat[row] * 2.0
					cols = [5, 4, 6, 3]
				"potato_mine", "chomper", "squash":
					if front[row] > 520.0 and threat[row] < 2.0:
						continue
					score = 18.0 + threat[row] * 2.5
					cols = [4, 5, 3, 6]
				"ice_shroom":
					if threat[0] + threat[1] + threat[2] + threat[3] + threat[4] < 12.0:
						continue
					score = 32.0
					cols = [0, 1, 2]
				"jalapeno":
					if front[row] > 420.0 and threat[row] < 7.0:
						continue
					score = 50.0 + threat[row]
					cols = [7, 6, 5, 4, 3]
				"cherry_bomb":
					if front[row] > 420.0 and threat[row] < 7.0:
						continue
					score = 50.0 + threat[row]
					var fc: int = clampi(RoofLayoutHelper.world_col(grid, front[row]), 0, 7)
					var dyn_cols: Array = []
					for cc in [fc, maxi(0, fc - 1), mini(7, fc + 1), 6, 5, 4, 3, 2, 1, 0]:
						if not (cc in dyn_cols):
							dyn_cols.append(cc)
					cols = dyn_cols
				"puff_shroom", "fume_shroom", "gloom_shroom":
					cols = [5, 4, 6, 3, 2, 1]
				"flower_pot":
					if not on_roof or pot_count >= 10:
						continue
					score = (22.0 if row_pots[row] == 0 else 10.0) + threat[row] * 2.0 - float(row_pots[row]) * 2.0
					cols = [1, 2, 0, 3, 4]
				"lily_pad":
					if grid.get_terrain_at(row, 2) != TerrainRule.TerrainType.WATER or lily_count >= 4:
						continue
					score = 16.0 + threat[row] * 2.0
					cols = [1, 2, 3, 4]
				"blover":
					if not has_flying:
						continue
					score = 38.0
					cols = [0, 1, 2]
				"magnet_shroom":
					if magnets >= 2 or not has_armor:
						continue
					score = 16.0 + threat[row]
					cols = [2, 3, 1]
				"threepeater":
					if row == 0 or row == 4:
						continue
					score += 5.0
				"melon_pult", "winter_melon", "cattail":
					score += 4.0
					cols = [0, 1, 2, 3]
				"kernel_pult", "repeater":
					score += 1.0
			if score <= best:
				continue
			for col: int in cols:
				if bot_strategy == "strategic" and not (id in ["jalapeno", "cherry_bomb", "doom_shroom", "ice_shroom"]) and not LawnPotionService.get_entry(Vector2i(col, row)).is_empty():
					continue
				if grid.can_place_at(row, col, pd) and (id in ["jalapeno", "cherry_bomb", "doom_shroom", "ice_shroom", "lily_pad", "flower_pot", "tangle_kelp"] or grid.grid_to_world(row, col).x < front[row]):
					best = score
					target = Vector2i(col, row)
					chosen = card.slot_index
					break
	if chosen >= 0:
		var before: int = RunData.total_plants_placed
		gm.hud.selected_slot = chosen
		gm.try_place_selected_at(target, chosen)
		if RunData.total_plants_placed > before:
			var planted: String = gm.hud.plant_cards[chosen].plant_data.plant_id
			placements[planted] = int(placements.get(planted, 0)) + 1
			var pl_pd: PlantData = DataRegistry.get_plant(planted)
			if pl_pd != null and StarterShopService.get_plant_rarity(pl_pd) == "legend":
				legendaries_placed[planted] = true
