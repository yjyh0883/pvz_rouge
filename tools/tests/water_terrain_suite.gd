extends RefCounted
class_name WaterTerrainSuite

## Water-domain regression: neutral water-domain service paths.
static func run(r: Node) -> void:
	WaterTestFixture.start_run(r, 7001)
	var sb := await WaterTestFixture.make(r)
	var g := sb["grid"] as GridManager
	FloodTerrainService.apply_water_terrain(g, "standard", {})
	var lanes := g.get_terrain_at(1,4) == TerrainRule.TerrainType.WATER and g.get_terrain_at(3,4) == TerrainRule.TerrainType.WATER and g.get_terrain_at(0,4) != TerrainRule.TerrainType.WATER
	var blocks := g.water_lane_layer.get_water_blocks()
	FloodTerrainService.apply_water_terrain(g, "pool_canal", {})
	var full_ok := bool(g.get_meta("flood_full_pool", false))
	for row in range(GridManager.ROWS): full_ok = full_ok and g.get_terrain_at(row,4) == TerrainRule.TerrainType.WATER
	var full_blocks := g.water_lane_layer.get_water_blocks()
	var cell := g.get_cell(1,3)
	var tile := cell.get_node_or_null("TileBrickSprite") as CanvasItem
	WaterTestFixture.ok(r, lanes and full_ok and blocks.size() == 2 and full_blocks.size() == 1 and (tile == null or not tile.visible), "WT-1: 中性服务两泳道/五行全水/水面合并/隐藏旧砖块")
	var rng1 := RunRngService.derive_rng(7011, "water_test", 2, 13, 0)
	var rng2 := RunRngService.derive_rng(7011, "water_test", 2, 13, 0)
	var stable := true
	for i in range(16):
		var a := FloodSpawnHelper.sanitize_spawn_entry(g,{"id":"basic"},rng1)
		var b := FloodSpawnHelper.sanitize_spawn_entry(g,{"id":"basic"},rng2)
		stable = stable and a == b and str(a.get("id", "")) in FloodSpawnHelper.AQUATIC_ZOMBIES_LIGHT
	var boss := FloodSpawnHelper.sanitize_spawn_entry(g,{"id":"dr_zomboss","boss":true},rng1)
	WaterTestFixture.ok(r, stable and bool(boss.get("flood_boss_float", false)), "WT-2: 水路替换确定性、Boss 浮台标记且不更换首领")
	await WaterTestFixture.clean(r,sb)
	var rd := WaterTestFixture.start_run(r,7002)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		WaterTestFixture.ok(r,false,"WT-3: 全水域兜底木筏与零冗余工具栏实战初始化")
		return
	FloodTerrainService.apply_water_terrain(gm.grid_manager,"pool_canal",{})
	FloodTerrainService.spawn_opening_lilies(gm)
	var carriers := true
	for row in range(GridManager.ROWS): carriers = carriers and gm.grid_manager.get_cell(row,0).has_carrier()
	var no_tray := gm.hud.get_node_or_null("TerrainSupportTray") == null
	var no_counter := not MapFallbackHelper._has_counter(gm, "water")
	MapFallbackHelper.begin(gm, {})
	var open_rafts := 0
	for p in gm.grid_manager.get_all_plants():
		if bool(p.get_meta("map_fallback_raft", false)) and bool(p.get_meta("temp_carrier", false)) and bool(p.get("is_active")):
			open_rafts += 1
	gm.wave_director.sub_index = 1
	MapFallbackHelper.on_flag(gm)
	var flag_rafts := 0
	for p in gm.grid_manager.get_all_plants():
		if bool(p.get_meta("map_fallback_raft", false)) and bool(p.get("is_active")):
			flag_rafts += 1
	rd.deck.append({"plant_id": "lily_pad", "star": 1, "exp": 0})
	rd.call("set_battle_loadout", ["peashooter", "sunflower", "wallnut", "lily_pad"])
	var has_counter_after := MapFallbackHelper._has_counter(gm, "water")
	WaterTestFixture.ok(r, carriers and no_tray and no_counter and open_rafts == MapFallbackHelper.FULL_POOL_OPENING_RAFTS and flag_rafts == MapFallbackHelper.FULL_POOL_RAFT_LIMIT and has_counter_after, "WT-3: 预铺免费睡莲/移除冗余支援槽/全水兜底木筏开局5旗帜补至8/自带睡莲免兜底", "no_tray=%s open=%d flag=%d counter=%s/%s" % [str(no_tray), open_rafts, flag_rafts, str(no_counter), str(has_counter_after)])
	var z_scene := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z := z_scene.instantiate() as ZombieBase
	z.row = 1;z.position = gm.grid_manager.grid_to_world(1,4);z.setup(r.get_node("/root/DataRegistry").call("get_zombie","basic") as ZombieData);gm.add_child(z)
	WaterEventService.reset_wave_counters()
	var rng := RunRngService.derive_rng(7012,"water_events",2,13,0)
	var total := 0;var amounts_ok := true
	for i in range(12):
		var reward := WaterEventService.on_zombie_died(gm,z,6,1.0,0.50,0.30,5,Callable(),rng)
		if not reward.is_empty():
			total += 1
			var kind := str(reward.get("reward",""));var amount := int(reward.get("amount",0))
			amounts_ok = amounts_ok and ((kind == "sun" and amount == 25) or (kind == "gold" and amount == 5) or (kind == "lily" and amount == 1))
	WaterEventService.reset_wave_counters()
	var lilies_before := 0
	for p in gm.grid_manager.get_all_plants():
		if bool(p.get_meta("flood_free_lily", false)) and bool(p.get("is_active")):
			lilies_before += 1
	var lily_rw := WaterEventService.on_zombie_died(gm,z,6,1.0,0.0,0.0,5,Callable(),rng)
	var lilies_after := 0
	for p in gm.grid_manager.get_all_plants():
		if bool(p.get_meta("flood_free_lily", false)) and bool(p.get("is_active")):
			lilies_after += 1
	for row_i in range(GridManager.ROWS):
		for col_i in range(GridManager.COLS):
			var wc := gm.grid_manager.get_cell(row_i, col_i)
			if wc != null and wc.terrain_type == TerrainRule.TerrainType.WATER and not wc.has_carrier() and not wc.is_occupied and not wc.has_shell():
				FloodTerrainService.place_free_lily(gm, row_i, col_i)
	var full_rw := WaterEventService.on_zombie_died(gm,z,6,1.0,0.0,0.0,5,Callable(),rng)
	WaterTestFixture.ok(r,total == 6 and amounts_ok and str(lily_rw.get("reward","")) == "lily" and lilies_after == lilies_before + 1 and str(full_rw.get("reward","")) == "sun" and int(full_rw.get("amount",0)) == 25 and (WaterEventService.get_drift_merchant_event().get("choices",[]) as Array).size() == 4,"WT-4: 漂流瓶6上限/直铺免费睡莲/满场退回25☀与商船事件")
	WaterEventService.reset_wave_counters()
	await r.call("_free_game",gm)
