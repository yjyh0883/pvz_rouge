extends RefCounted


static func run(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 52601)
	RunData.ensure_map_initialized()
	_test_entry(r)
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 52602)
	await _test_solar(r)
	_test_swarm(r)
	_test_gold(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_entry(r: Node) -> void:
	var sp: ZombieSpawner = ZombieSpawner.new()
	r.add_child(sp)
	var theme: ThemeData = DataRegistry.get_theme("day_frontyard")
	for act: int in [1, 2, 3]:
		RunData.current_act = act
		for layer: int in [1, 2, 3]:
			var wave: int = (act - 1) * 12 + layer
			var x: float = BalanceCurveService.get_progress_floor(wave) - 1.0
			var base: float = float(TowerActConfig.get_act(act)["hp_mult"]) * (1.0 + 0.095 * x + 0.0072 * x * x)
			var factor: float = 1.0 if act == 1 else (0.90 if layer == 1 else (0.95 if layer == 2 else 1.0))
			sp.start_node_wave(wave, theme, {"id": "calm"}, [{"id": "basic"}], 0.0, 1.1, 2)
			r.call("_ok", is_equal_approx(sp.hp_mult, base * factor * 1.1), "跨幕第%d层普通战血甲与小波倍率" % wave)
			if layer != 1:
				continue
			sp.start_node_wave(wave, theme, {"id": "elite"}, [{"id": "basic"}])
			r.call("_ok", is_equal_approx(sp.hp_mult, base * 1.2), "第%d幕精英保留血甲" % act)
			sp.start_node_wave(wave, theme, {"id": "boss"}, [{"id": "basic"}])
			r.call("_ok", is_equal_approx(sp.hp_mult, base * 1.0), "第%d幕首领战随从不再叠1.18血甲" % act)
	sp.start_node_wave(25, theme, {"travel_mode": true, "travel_hp_mult": 6.8}, [{"id": "basic"}])
	r.call("_ok", is_equal_approx(sp.hp_mult, 6.8) and BalanceCurveService.get_act_entry_hp_mult(4, 37) == 1.0,
		"旅行与第四幕不套用过渡")
	sp.free()


static func _test_solar(r: Node) -> void:
	RunData.add_item("sun_prism")
	var single: Dictionary = BuildArchetypeService.get_active_profile(RunData)
	r.call("_ok", is_equal_approx(float(single["sun_to_dmg_per_100"]), 0.08), "双产阳加单棱镜保留8%")
	RunData.add_item("solar_capacitor")
	var pair: Dictionary = BuildArchetypeService.get_active_profile(RunData)
	r.call("_ok", is_equal_approx(float(pair["sun_to_dmg_per_100"]), 0.13)
		and float(pair["sun_beam_every"]) == 100.0 and float(pair["sun_beam_dmg"]) == 155.0
		and BuildArchetypeService.format_shop_build_header(RunData).contains("每100☀伤+13%"),
		"三产阳双件增伤13%，天罚与商店说明一致", "%s %s" % [pair, BuildArchetypeService.format_shop_build_header(RunData)])
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "阳能实战场景加载")
		return
	for sun: int in [99, 100, 400, 499, 500]:
		gm.current_sun = sun
		var expected: float = 1.0 + minf(0.60, floorf(sun / 100.0) * 0.13)
		r.call("_ok", is_equal_approx(BuildCombatOffense.get_live_damage_mult(RunData), expected), "阳能存量%d" % sun)
	await r.call("_free_game", gm)


static func _test_swarm(r: Node) -> void:
	var plants: Array[PlantBase] = []
	for id: String in ["peashooter", "lily_pad", "flower_pot", "pumpkin"]:
		var plant: PlantBase = PlantBase.new()
		plant.plant_data = DataRegistry.get_plant(id)
		plants.append(plant)
	r.call("_ok", BuildCombatOffense.get_swarm_count(plants) == 2.5, "主株、睡莲、花盆、南瓜壳共2.5株")
	for i: int in range(16):
		var pea: PlantBase = PlantBase.new()
		pea.plant_data = DataRegistry.get_plant("peashooter")
		plants.append(pea)
	r.call("_ok", BuildCombatOffense.get_swarm_count(plants) == 18.0, "菌群按权重截断至18株")
	for plant: PlantBase in plants:
		plant.free()


static func _test_gold(r: Node) -> void:
	RunData.add_item("gilded_metronome")
	var expected: Dictionary = {0: 0.0, 150: 0.525, 199: 0.665, 200: 0.70, 209: 0.70, 210: 0.72, 400: 1.10, 549: 1.38, 550: 1.40, 900: 1.40}
	for gold: int in expected:
		RunData.gold = gold
		var bonus: float = float(PowerCurseItemEffects.get_stat_bonuses(RunData)["attack_speed_pct"])
		r.call("_ok", is_equal_approx(bonus, float(expected[gold])), "黄金节拍器%d金" % gold)
