extends RefCounted
class_name FrozenLakeSuite

## 「冰封湖面」独立地图 & 禁水雪组合自动化回归测试套件

const BATTLE_SCENE := preload("res://scenes/game.tscn")


static func run(r: Node) -> void:
	_test_no_water_snow_combinations(r)
	_test_hard_and_event_availability(r)
	await _test_progressive_cracking_and_warning(r)
	await _test_flame_melting_to_water(r)
	await _test_warning_rescue_and_no_instakill(r)
	await _test_event_battle_flow(r)
	await _test_visuals_and_clean_copy(r)
	await _test_water_hazard_rules(r)


static func _test_no_water_snow_combinations(r: Node) -> void:
	var winter_bag: Array[Dictionary] = SeasonMapDirector.get_map_bag_weights(SeasonMapDirector.SEASON_WINTER)
	var no_water_in_winter: bool = true
	var has_garden: bool = false
	var tier_sums := {"home": 0.0, "variant": 0.0, "guest": 0.0}
	for e: Dictionary in winter_bag:
		var preset: String = str(e.get("preset", ""))
		if preset in WaterWeatherPolicy.WATER_PRESETS:
			no_water_in_winter = false
		if preset == "chinese_garden":
			has_garden = true
		var tier: String = str(e.get("tier", ""))
		tier_sums[tier] = float(tier_sums.get(tier, 0.0)) + float(e.get("weight", 0.0))
	var bag_sum_ok: bool = is_equal_approx(float(tier_sums["home"]), 50.0) and is_equal_approx(float(tier_sums["variant"]), 35.0) and is_equal_approx(float(tier_sums["guest"]), 15.0)
	var flood_excludes_ice: bool = true
	for ice_p: String in ["ice_lanes", "frost_basin", "frozen_lake"]:
		if FloodWeatherService.can_offer(2, 20, MapNode.NodeType.BATTLE, ice_p):
			flood_excludes_ice = false
	var dbg_ok: bool = true
	for w: String in ["snow", "blizzard", "hail"]:
		var dn: MapNode = DebugLevelActions.build_custom_battle_node(r.get_tree(), {
			"act": 2, "node_type": "battle", "terrain_preset": "pool_canal", "time_of_day": "day", "weather": w
		})
		if str(dn.env_hazard.get("primary", "")) in WaterWeatherPolicy.FROZEN_PRECIPITATION or bool(dn.env_hazard.get("is_cold", false)):
			dbg_ok = false
	var runs_clean: bool = true
	for sd: int in range(20):
		for act_i: int in [1, 2, 3]:
			var m: Array = MapGenerator.generate_run_map("day_frontyard", 9100 + sd * 17 + act_i, "normal", act_i, {"deck": []})
			for layer_v: Variant in m:
				for nv: Variant in (layer_v as Array):
					var mn: MapNode = nv as MapNode
					if mn == null or not mn.is_combat_node():
						continue
					var is_liq: bool = WaterWeatherPolicy.has_liquid_preset(mn.terrain_preset) or WaterWeatherPolicy.has_water_plan(mn.env_hazard)
					if not is_liq:
						continue
					if str(mn.env_hazard.get("primary", "")) in WaterWeatherPolicy.FROZEN_PRECIPITATION:
						runs_clean = false
					for ph: Dictionary in (mn.env_hazard.get("timeline", []) as Array):
						if str(ph.get("primary", "")) in WaterWeatherPolicy.FROZEN_PRECIPITATION:
							runs_clean = false
	r.call("_ok", no_water_in_winter and has_garden and bag_sum_ok and flood_excludes_ice and dbg_ok and runs_clean,
		"FL-1: 水面+雪组合彻底消除（冬袋/内涝禁冰/调试净化/20局全检）",
		"win=%s garden=%s sum=%s flood=%s dbg=%s runs=%s" % [str(no_water_in_winter), str(has_garden), str(bag_sum_ok), str(flood_excludes_ice), str(dbg_ok), str(runs_clean)])


static func _test_hard_and_event_availability(r: Node) -> void:
	var rules_ok: bool = true
	var seen_count: int = 0
	for sd: int in range(30):
		for act_i: int in [1, 2, 3]:
			var m: Array = MapGenerator.generate_run_map("day_frontyard", 9500 + sd * 19 + act_i, "normal", act_i, {"deck": []})
			var act_fl: int = 0
			for layer_v: Variant in m:
				var layer: Array = layer_v as Array
				for nv: Variant in layer:
					var mn: MapNode = nv as MapNode
					if mn == null or mn.terrain_preset != FrozenLakeDirector.PRESET_ID:
						continue
					act_fl += 1
					seen_count += 1
					if act_i == 1 or mn.node_type == MapNode.NodeType.BOSS or mn.is_early_boss():
						rules_ok = false
					var eligible: bool = mn.node_type == MapNode.NodeType.ELITE or mn.is_hard_battle()
					if not eligible:
						rules_ok = false
					var has_other: bool = false
					for ov: Variant in layer:
						var o: MapNode = ov as MapNode
						if o != null and o != mn and o.is_combat_node() and o.terrain_preset != FrozenLakeDirector.PRESET_ID and not SeasonMapDirector.is_strong_mechanic_terrain(o.terrain_preset):
							has_other = true
					if not has_other:
						rules_ok = false
			if act_fl > 1:
				rules_ok = false
	var ev_ok: bool = false
	for ev_v: Variant in MapEventChainHelper.get_all_events():
		var ev: Dictionary = ev_v as Dictionary
		if str(ev.get("id", "")) == FrozenLakeDirector.EVENT_ID:
			ev_ok = int(ev.get("min_act", 0)) == 2 and int(ev.get("max_act", 0)) == 3 and MapEventWeightHelper.has_explicit_category(FrozenLakeDirector.EVENT_ID)
	r.call("_ok", rules_ok and seen_count > 0 and ev_ok,
		"FL-2: 冰封湖面仅出现于第II/III幕困难/精英战（带绕行路线）或特殊事件",
		"rules=%s seen=%d ev=%s" % [str(rules_ok), seen_count, str(ev_ok)])


static func _spawn_frozen_battle(r: Node) -> GameManager:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "lily_pad", "torchwood", "jalapeno"], "frostbite_cave", "normal", 9912)
	rd.set("current_act", 2)
	var node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {
		"act": 2, "node_type": "elite", "terrain_preset": "frozen_lake", "time_of_day": "dusk", "weather": "snow"
	})
	rd.call("select_pending_node", node)
	var gm := BATTLE_SCENE.instantiate() as GameManager
	r.get_tree().root.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	return gm


static func _cleanup_battle(r: Node, gm: GameManager) -> void:
	if is_instance_valid(gm):
		gm.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var rd: Node = r.get_node("/root/RunData")
	FrozenLakeDirector.clear_event_battle(rd)
	rd.call("reset_run")


static func _test_progressive_cracking_and_warning(r: Node) -> void:
	var gm: GameManager = await _spawn_frozen_battle(r)
	var grid: GridManager = gm.grid_manager
	var layout_ok: bool = FrozenLakeService.is_active(grid) and not WaterWeatherPolicy.has_liquid_grid(grid)
	for row: int in range(GridManager.ROWS):
		for col: int in range(GridManager.COLS):
			var t: int = grid.get_terrain_at(row, col)
			if FrozenLakeService.is_lake_coord(row, col):
				layout_ok = layout_ok and t == TerrainRule.TerrainType.ICE
			else:
				layout_ok = layout_ok and t != TerrainRule.TerrainType.ICE
	FrozenLakeService.on_heavy_impact(grid, 2, 4, 45.0)
	var s1: int = int(FrozenLakeService.get_cell_state(grid, 2, 4).get("stage", -1))
	var t1: int = grid.get_terrain_at(2, 4)
	FrozenLakeService.on_heavy_impact(grid, 2, 4, 45.0)
	var s2: int = int(FrozenLakeService.get_cell_state(grid, 2, 4).get("stage", -1))
	var t2: int = grid.get_terrain_at(2, 4)
	FrozenLakeService.on_heavy_impact(grid, 2, 4, 20.0)
	var st3: Dictionary = FrozenLakeService.get_cell_state(grid, 2, 4)
	var s3: int = int(st3.get("stage", -1))
	var w3: float = float(st3.get("warn_timer", -1.0))
	FrozenLakeService.damage_ice(grid, 2, 4, 999.0, "heavy")
	var w_after_hit: float = float(FrozenLakeService.get_cell_state(grid, 2, 4).get("warn_timer", -1.0))
	FrozenLakeService.tick(grid, gm, 1.5)
	var mid_terrain: int = grid.get_terrain_at(2, 4)
	var mid_warn: float = float(FrozenLakeService.get_cell_state(grid, 2, 4).get("warn_timer", -1.0))
	FrozenLakeService.tick(grid, gm, 0.6)
	var end_terrain: int = grid.get_terrain_at(2, 4)
	var end_stage: int = int(FrozenLakeService.get_cell_state(grid, 2, 4).get("stage", -1))
	var ok: bool = layout_ok and s1 == FrozenLakeService.Stage.LIGHT_CRACK and t1 == TerrainRule.TerrainType.ICE \
		and s2 == FrozenLakeService.Stage.HEAVY_CRACK and t2 == TerrainRule.TerrainType.ICE \
		and s3 == FrozenLakeService.Stage.WARNING and is_equal_approx(w3, 2.0) and is_equal_approx(w_after_hit, 2.0) \
		and mid_terrain == TerrainRule.TerrainType.ICE and mid_warn > 0.0 \
		and end_terrain == TerrainRule.TerrainType.WATER and end_stage == FrozenLakeService.Stage.BROKEN
	r.call("_ok", ok, "FL-3: 重型撞击逐级开裂->严格2秒预警->破冰变水格",
		"layout=%s s=%d/%d/%d/%d w=%.2f/%.2f/%.2f t=%d/%d" % [str(layout_ok), s1, s2, s3, end_stage, w3, w_after_hit, mid_warn, mid_terrain, end_terrain])
	await _cleanup_battle(r, gm)


static func _test_flame_melting_to_water(r: Node) -> void:
	var gm: GameManager = await _spawn_frozen_battle(r)
	var grid: GridManager = gm.grid_manager
	var dr: Node = r.get_node("/root/DataRegistry")
	var tw_pd: PlantData = dr.call("get_plant", "torchwood") as PlantData
	var tw := (load("res://scenes/plants/torchwood.tscn") as PackedScene).instantiate() as PlantBase
	tw.setup(tw_pd, 1, TerrainRule.TerrainType.ICE, 0)
	grid.place_plant(tw, 1, 3)
	gm.add_child(tw)
	FrozenLakeService.tick(grid, gm, 1.0)
	var tw_hp_self: float = float(FrozenLakeService.get_cell_state(grid, 1, 3).get("integrity", 100.0))
	var tw_hp_nb: float = float(FrozenLakeService.get_cell_state(grid, 1, 4).get("integrity", 100.0))
	grid.melt_ice_in_row(3)
	var row3_warn_ok: bool = true
	for c: int in range(FrozenLakeService.LAKE_COL_MIN, FrozenLakeService.LAKE_COL_MAX + 1):
		var st: Dictionary = FrozenLakeService.get_cell_state(grid, 3, c)
		row3_warn_ok = row3_warn_ok and int(st.get("stage", -1)) == FrozenLakeService.Stage.WARNING and grid.get_terrain_at(3, c) == TerrainRule.TerrainType.ICE
	RowWarmthHelper.apply_row_flame_effects(gm.environment_controller.soil, 3, grid, 1, 4, "snow", "dusk")
	var no_grass: bool = true
	for c: int in range(FrozenLakeService.LAKE_COL_MIN, FrozenLakeService.LAKE_COL_MAX + 1):
		if grid.get_terrain_at(3, c) == TerrainRule.TerrainType.GRASS:
			no_grass = false
	FrozenLakeService.tick(grid, gm, 2.1)
	var row3_water_ok: bool = true
	for c: int in range(FrozenLakeService.LAKE_COL_MIN, FrozenLakeService.LAKE_COL_MAX + 1):
		if grid.get_terrain_at(3, c) != TerrainRule.TerrainType.WATER:
			row3_water_ok = false
	var ok: bool = tw_hp_self < 100.0 and tw_hp_nb < 100.0 and row3_warn_ok and no_grass and row3_water_ok
	r.call("_ok", ok, "FL-4: 火炬持续融冰、火爆辣椒进2秒预警后变水格（绝不变草地）",
		"tw=%.1f/%.1f warn=%s no_grass=%s water=%s" % [tw_hp_self, tw_hp_nb, str(row3_warn_ok), str(no_grass), str(row3_water_ok)])
	await _cleanup_battle(r, gm)


static func _test_warning_rescue_and_no_instakill(r: Node) -> void:
	var gm: GameManager = await _spawn_frozen_battle(r)
	var grid: GridManager = gm.grid_manager
	var dr: Node = r.get_node("/root/DataRegistry")
	var pea_pd: PlantData = dr.call("get_plant", "peashooter") as PlantData
	var lily_pd: PlantData = dr.call("get_plant", "lily_pad") as PlantData
	var pot_pd: PlantData = dr.call("get_plant", "flower_pot") as PlantData
	var pea_sc := load("res://scenes/plants/peashooter.tscn") as PackedScene
	var lily_sc := load("res://scenes/plants/lily_pad.tscn") as PackedScene
	var pot_sc := load("res://scenes/plants/flower_pot.tscn") as PackedScene

	var p_lily := pea_sc.instantiate() as PlantBase; p_lily.setup(pea_pd, 1, TerrainRule.TerrainType.ICE, 0); grid.place_plant(p_lily, 2, 2); gm.add_child(p_lily)
	var p_move := pea_sc.instantiate() as PlantBase; p_move.setup(pea_pd, 1, TerrainRule.TerrainType.ICE, 0); grid.place_plant(p_move, 2, 3); gm.add_child(p_move)
	var p_soak := pea_sc.instantiate() as PlantBase; p_soak.setup(pea_pd, 1, TerrainRule.TerrainType.ICE, 0); grid.place_plant(p_soak, 2, 5); gm.add_child(p_soak)
	var pot := pot_sc.instantiate() as PlantBase; pot.setup(pot_pd, 1, TerrainRule.TerrainType.ICE, 0); grid.place_plant(pot, 2, 6); gm.add_child(pot)
	var p_pot := pea_sc.instantiate() as PlantBase; p_pot.setup(pea_pd, 1, TerrainRule.TerrainType.ICE, 0); grid.place_plant(p_pot, 2, 6); gm.add_child(p_pot)

	for col: int in [2, 3, 5, 6]:
		FrozenLakeService.damage_ice(grid, 2, col, 100.0, "heavy")
	var cell_2_2: Cell = grid.get_cell(2, 2)
	var can_under_lift: bool = CarrierHelper.can_place_in_cell(cell_2_2, lily_pd)
	var lily := lily_sc.instantiate() as PlantBase; lily.setup(lily_pd, 1, TerrainRule.TerrainType.ICE, 0); grid.place_plant(lily, 2, 2); gm.add_child(lily)
	var moved_ok: bool = CarrierHelper.move_plant_with_carrier(grid, p_move, Vector2i(3, 2), Vector2i(3, 0))
	FrozenLakeService.tick(grid, gm, 2.1)

	var lily_safe: bool = is_instance_valid(p_lily) and p_lily.is_active and p_lily.cell_terrain == TerrainRule.TerrainType.WATER and FrozenLakeService.evaluate_water_soak(p_lily, ["herb"], cell_2_2.get_carrier_id()).is_empty()
	var move_safe: bool = is_instance_valid(p_move) and p_move.is_active and p_move.grid_pos == Vector2i(3, 0) and p_move.cell_terrain == TerrainRule.TerrainType.GRASS
	var soak_alive: bool = is_instance_valid(p_soak) and p_soak.is_active and p_soak.cell_terrain == TerrainRule.TerrainType.WATER and p_soak.eco_status == "waterlogged"
	var pot_plant_alive: bool = is_instance_valid(p_pot) and p_pot.is_active and p_pot.cell_terrain == TerrainRule.TerrainType.WATER and not grid.get_cell(2, 6).has_carrier()
	var can_rescue_after: bool = CarrierHelper.can_place_in_cell(grid.get_cell(2, 5), lily_pd)
	r.call("_ok", can_under_lift and moved_ok and lily_safe and move_safe and soak_alive and pot_plant_alive and can_rescue_after,
		"FL-5: 2秒预警内可移栽或套底睡莲，超时破冰不秒杀植物且落水仍可补睡莲",
		"lift=%s move=%s lily_safe=%s mv_safe=%s soak=%s pot=%s rescue=%s" % [str(can_under_lift), str(moved_ok), str(lily_safe), str(move_safe), str(soak_alive), str(pot_plant_alive), str(can_rescue_after)])
	await _cleanup_battle(r, gm)


static func _test_event_battle_flow(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "lily_pad"], "day_frontyard", "normal", 9944)
	rd.set("current_act", 2)
	FrozenLakeDirector.start_event_battle(rd, 2)
	var active_ok: bool = MinigameBattleService.is_active(rd)
	var gm := BATTLE_SCENE.instantiate() as GameManager
	r.get_tree().root.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var fl_ok: bool = FrozenLakeService.is_active(gm.grid_manager) and gm.current_sun >= 50
	r.call("_ok", active_ok and fl_ok, "FL-6: 冰封湖面奇遇事件正常进入战斗且保留常规阳光卡组",
		"active=%s fl=%s sun=%d" % [str(active_ok), str(fl_ok), gm.current_sun])
	await _cleanup_battle(r, gm)


static func _test_visuals_and_clean_copy(r: Node) -> void:
	var bg_res: Dictionary = SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_frostbite.jpg", "day", "frozen_lake")
	var bg_path: String = str(bg_res.get("path", ""))
	var bg_ok: bool = bg_path.ends_with("lawn_frozen_lake.jpg") and VisualAssets.get_texture(bg_path) != null
	var tex_paths: Array[String] = [
		FrozenLakeLayer.TEX_LIGHT, FrozenLakeLayer.TEX_LIGHT_B, FrozenLakeLayer.TEX_HEAVY,
		FrozenLakeLayer.TEX_BREAKING, FrozenLakeLayer.TEX_HOLE_RIM, FrozenLakeLayer.TEX_SHARD,
		FrozenLakeLayer.TEX_LIVE_WATER, FrozenLakeLayer.TEX_ICE_SURFACE,
		FrozenLakeLayer.TEX_INNER_MASK, FrozenLakeLayer.TEX_SNOWBANK_OVERLAY,
	]
	var tex_ok: bool = true
	for tp: String in tex_paths:
		if not ResourceLoader.exists(tp) or load(tp) == null:
			tex_ok = false
	var test_mask: Image = FrozenLakeMaskHelper.build_mask_image({FrozenLakeService.cell_key(2, 4): {"broken": true}})
	var mask_ok: bool = test_mask != null and test_mask.get_width() == FrozenLakeMaskHelper.MASK_W and test_mask.get_pixel(112, 54).r > 0.5
	var gm: GameManager = await _spawn_frozen_battle(r)
	var no_lane_strips: bool = gm.grid_manager.ice_trail_layer.get_row_segments(2).is_empty()
	var fl_layer := gm.grid_manager.get_node_or_null(FrozenLakeService.LAYER_NAME) as FrozenLakeLayer
	var sb_n := fl_layer.get_node_or_null("SnowBankOverlay") as CanvasItem if fl_layer != null else null
	var sb_z_ok: bool = sb_n != null and sb_n.z_index == 2
	var dr: Node = r.get_node("/root/DataRegistry")
	var z_pd: ZombieData = dr.call("get_zombie", "gargantuar") as ZombieData
	var z_sc := load("res://scenes/zombies/gargantuar.tscn") as PackedScene
	var z := z_sc.instantiate() as ZombieBase
	z.setup(z_pd)
	gm.add_child(z)
	BodyShaderHelper.sync_zombie_water(z, true, 0.1)
	var rip := z.get_node_or_null("WaterRipple") as AnimatedSprite2D
	var in_water_ok: bool = rip != null and rip.scale.x > 1.4
	BodyShaderHelper.sync_zombie_water(z, false, 0.1)
	var out_water_ok: bool = rip == null or not rip.visible
	z.queue_free()
	var fl_node := MapNode.new()
	fl_node.terrain_preset = "frozen_lake"
	var tip: String = MapEncounterTextHelper.build_tactical_tip(fl_node)
	var alert: String = FrozenLakeDirector.get_node_alert()
	var ev_desc: String = str(MapEventChainHelper.get_event(FrozenLakeDirector.EVENT_ID).get("desc", ""))
	var copy_clean: bool = (not "手套" in tip) and (not "手套" in alert) and (not "手套" in ev_desc)
	r.call("_ok", bg_ok and tex_ok and mask_ok and sb_z_ok and no_lane_strips and in_water_ok and out_water_ok and copy_clean,
		"FL-7: 4层冰湖遮罩、置顶雪岸层级、8×3棋盘底图、手绘破冰贴图及精简文案",
		"bg=%s tex=%s mask=%s sbz=%s no_strip=%s in_w=%s out_w=%s copy=%s" % [str(bg_ok), str(tex_ok), str(mask_ok), str(sb_z_ok), str(no_lane_strips), str(in_water_ok), str(out_water_ok), str(copy_clean)])
	await _cleanup_battle(r, gm)


static func _test_water_hazard_rules(r: Node) -> void:
	var gm: GameManager = await _spawn_frozen_battle(r)
	var grid: GridManager = gm.grid_manager
	var dr: Node = r.get_node("/root/DataRegistry")
	grid.get_cell(2, 5).set_terrain_type(TerrainRule.TerrainType.WATER)
	grid.get_cell(1, 5).set_terrain_type(TerrainRule.TerrainType.WATER)
	grid.get_cell(3, 5).set_terrain_type(TerrainRule.TerrainType.WATER)
	var wx5: float = grid.grid_to_world(2, 5).x

	var zb_sc := load("res://scenes/zombies/zomboni.tscn") as PackedScene
	var zomb := zb_sc.instantiate() as ZombieBase
	zomb.setup(dr.call("get_zombie", "zomboni") as ZombieData)
	zomb.row = 2; zomb.position = Vector2(wx5, grid.grid_to_world(2, 5).y)
	gm.add_child(zomb)

	var fr_sc := load("res://scenes/zombies/frost_ice_roller.tscn") as PackedScene
	var roller := fr_sc.instantiate() as ZombieBase
	roller.setup(dr.call("get_zombie", "frost_ice_roller") as ZombieData)
	roller.row = 1; roller.position = Vector2(wx5, grid.grid_to_world(1, 5).y)
	gm.add_child(roller)
	var r_hp0: float = roller.current_health + roller.current_armor_health

	var b_sc := load("res://scenes/zombies/basic.tscn") as PackedScene
	var basic := b_sc.instantiate() as ZombieBase
	basic.setup(dr.call("get_zombie", "basic") as ZombieData)
	basic.row = 3; basic.position = Vector2(wx5, grid.grid_to_world(3, 5).y)
	gm.add_child(basic)

	FrozenLakeWaterHazardHelper.process_zombies(grid, gm, 0.2)
	var zomb_sinking: bool = bool(zomb.get_meta("_fl_sinking", false)) and is_equal_approx(zomb.speed_factors.get_product(), 0.0)
	var roller_stalled: bool = roller.is_active and (roller.current_health + roller.current_armor_health) < r_hp0 and is_equal_approx(roller.speed_factors.get_product(), 0.0)
	var basic_chilled: bool = is_equal_approx(basic.speed_factors.get_factor(FrozenLakeWaterHazardHelper.CHILL_KEY), 0.55)
	basic.position = Vector2(grid.grid_to_world(3, 0).x, grid.grid_to_world(3, 0).y)
	FrozenLakeWaterHazardHelper.process_zombies(grid, gm, 0.80)
	var zomb_dead: bool = not is_instance_valid(zomb) or not zomb.is_active
	var chill_cleared: bool = not basic.speed_factors.has_factor(FrozenLakeWaterHazardHelper.CHILL_KEY)

	# 验证暴雪不会在冰封湖面草地边缘生成临时白块冰砖
	gm.environment_controller.soil._blizzard_ice_timer = 0.0
	gm.environment_controller.soil._tick_temp_ice(0.2, "blizzard", grid, gm)
	var grass_clean: bool = true
	for cc: int in range(4, 8):
		if grid.get_terrain_at(4, cc) == TerrainRule.TerrainType.ICE:
			grass_clean = false

	r.call("_ok", zomb_sinking and zomb_dead and roller_stalled and basic_chilled and chill_cleared and grass_clean,
		"FL-8: 冰车入水沉没、精英压路车短路停滞不秒杀、普通僵尸失温-45%且草地禁生临时冰",
		"sink=%s dead=%s roller=%s chill=%s clr=%s grass=%s" % [str(zomb_sinking), str(zomb_dead), str(roller_stalled), str(basic_chilled), str(chill_cleared), str(grass_clean)])
	await _cleanup_battle(r, gm)
