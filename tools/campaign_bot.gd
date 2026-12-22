extends Node

# Keep the real board, spawner, combat and losses. Replace the victory screen
# transition so that the driver can settle exactly once and choose the next node.
class BotBattle extends GameManager:
	func _finish_wave_and_transition() -> void:
		if brain_runtime: brain_runtime.on_wave_finished()
		for c: Node in get_children():
			if c is Sun or c is GoldCoin: c.collect()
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
	["gilded_metronome", "pressure_nozzle", "star_compass"]]
var build: int
var route_seed: int
var purchases: Array[String] = []
var placements: Dictionary = {}
var elapsed: float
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
	for s: int in range(int(args[1]), int(args[1]) + int(args[2])):
		route_seed = s
		var status: String = await campaign()
		print("RESULT ", JSON.stringify([BUILDS[build], s, status, RunData.current_wave, RunData.run_lives, RunData.total_zombies_killed, purchases, placements]))
	get_tree().quit()

func campaign() -> String:
	purchases.clear()
	placements.clear()
	seed(route_seed)
	var picks: Array[String] = ["sun_shroom" if build == 5 else "sunflower", MAIN[build], SPECIAL[build]]
	if StarterShopService.get_remaining_gold("ocd", "normal", picks, DataRegistry) < 0:
		return "invalid_budget"
	if not StarterShopService.evaluate_starter_readiness("ocd", picks, "normal", DataRegistry)["can_start"]:
		return "invalid_deck"
	RunData.start_brain_run("ocd", picks, "day_frontyard", "normal", route_seed)
	RunData.ensure_map_initialized()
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
				RunData.heal_run_lives(BalanceCurveService.get_rest_heal(RunData.current_act, 5))
			RunData.complete_pending_node()
			if next.node_type == MapNode.NodeType.SHOP:
				shop()
			continue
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
		print("FLOOR ", JSON.stringify([route_seed, step+1, next.node_type, won, gm.lives, int(elapsed), RunData.wave_mowers_used, RunData.total_plants_placed, RunData.total_zombies_killed, RunData.gold, Time.get_ticks_msec()-clock]))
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
		shop()
		if RunData.act_boss_pending_advance:
			var choices: Array[Dictionary] = TowerActConfig.roll_boss_relic_choices(RunData.boss_relics, 3, RunRngService.derive_rng(route_seed, "bot_relic", step))
			if not choices.is_empty():
				RunData.apply_boss_relic(choices[0].id)
			RunData.advance_to_next_act()
	return "invalid_end"

func priority(n: MapNode) -> int:
	return [4, 5, 2, 0, 0, 0, 3, 1][n.node_type]

# Fixed supply experiment: pay normal prices, with up to two purchases per
# shop. The offer order is held constant instead of rolling random shelves.
func shop() -> void:
	while RunData.pending_level_ups > 0:
		var chips: Array[Dictionary] = BuildArchetypeService.pick_level_up_chips(RunData)
		if not chips.is_empty():
			BuildArchetypeService.apply_mutator_chip(RunData, chips[0])
		RunData.pending_level_ups -= 1
	if not RunData.damaged_mower_rows.is_empty() and RunData.spend_gold(EconomyService.get_mower_repair_cost(RunData)):
		RunData.repair_all_mowers()
	if RunData.run_lives <= 2 and RunData.spend_gold(EconomyService.get_heal_life_cost(RunData)):
		RunData.heal_run_lives(1)
	var main: String = MAIN[build]
	var special: String = SPECIAL[build]
	var plan: Array[String] = [
		ITEMS[build][0], main, special, ITEMS[build][1], main, main, ITEMS[build][2],
		special, main, main, main, special, special, special, special, special,
	]
	for k: int in range(2):
		if purchases.size() >= plan.size(): break
		var id: String = plan[purchases.size()]
		var item: ItemData = DataRegistry.get_item(id)
		var price: int = EconomyService.get_item_offer_price(item, RunData.current_wave) if item != null else EconomyService.get_plant_offer_price(DataRegistry.get_plant(id), 1, RunData.current_wave)
		if build == 6 and purchases.size() > 1 and RunData.gold < 150 + price: break
		if not RunData.spend_gold(price): break
		if item != null: RunData.acquire_item(item)
		else: RunData.add_plant_card(id)
		purchases.append(id)

func act(gm: GameManager) -> void:
	for c: Node in gm.get_children():
		if c is Sun and not c.collected: c.collect()
	for d: Node in get_tree().get_nodes_in_group("brain_drops"):
		if is_instance_valid(d): d.collect()
	var grid: GridManager = gm.grid_manager
	var threat: Array[float] = [0.0,0.0,0.0,0.0,0.0]
	var front: Array[float] = [2000.0,2000.0,2000.0,2000.0,2000.0]
	for z: Node in get_tree().get_nodes_in_group("zombies"):
		if z is ZombieBase and z.is_active and z.row >= 0 and z.row < 5:
			threat[z.row] += 1.0 + maxf(0.0, (1000.0 - z.position.x) / 180.0)
			front[z.row] = minf(front[z.row], z.position.x)
	var power: Array[float] = [0.0,0.0,0.0,0.0,0.0]
	var producers: int = 0
	for p: Node in grid.get_all_plants():
		var pid: String = p.plant_data.plant_id
		if pid in ["sunflower", "sun_shroom"]: producers += 1
		elif pid == "threepeater":
			for j: int in range(maxi(0,p.grid_pos.y-1), mini(5,p.grid_pos.y+2)): power[j] += 1.0
		elif pid != "wallnut": power[p.grid_pos.y] += 2.0 if pid == "repeater" else 1.0
	var best: float = -1.0
	var target: Vector2i
	var chosen: int = -1
	for card: PlantCard in gm.hud.plant_cards:
		if card.plant_data == null or card.is_on_cooldown: continue
		var pd: PlantData = card.plant_data
		var id: String = pd.plant_id
		var cost: int = card.get_effective_sun_cost()
		for row: int in range(5):
			var cols: Array = [1,2,3,4,0,5,6]
			var score: float = threat[row] * 4.0 + 6.0 - power[row] * 3.0
			match id:
				"sunflower", "sun_shroom":
					if producers >= 5 or elapsed > 85: continue
					score = (15.0 if producers < 2 else 7.0) - threat[row]
					cols = [0,1]
				"wallnut", "spikeweed":
					if threat[row] == 0 or (power[row] == 0 and front[row] > 550): continue
					score = 7 + threat[row] * 3 - power[row]
					cols = [5,6,4]
				"ice_shroom": continue
				"jalapeno":
					if front[row] > 380 and threat[row] < 7: continue
					score = 50.0 + threat[row]
					cols = [7,6,5,4,3]
				"puff_shroom", "fume_shroom": cols = [4,3,5,2,1,6]
				"threepeater":
					if row == 0 or row == 4: continue
					score += 5.0
				"kernel_pult", "repeater": score += 1.0
			if cost > gm.current_sun or score <= best: continue
			for col: int in cols:
				if grid.can_place_at(row,col,pd) and (id == "jalapeno" or grid.grid_to_world(row,col).x < front[row]):
					best = score
					target = Vector2i(col,row)
					chosen = card.slot_index
					break
	if chosen >= 0:
		var before: int = RunData.total_plants_placed
		gm.hud.selected_slot = chosen
		gm.try_place_selected_at(target,chosen)
		if RunData.total_plants_placed > before:
			var planted: String = gm.hud.plant_cards[chosen].plant_data.plant_id
			placements[planted] = int(placements.get(planted,0)) + 1
