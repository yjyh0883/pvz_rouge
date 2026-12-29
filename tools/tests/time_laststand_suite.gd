extends RefCounted

const BATTLE: PackedScene = preload("res://scenes/game.tscn")


static func run(r: Node) -> void:
	print("\n--- [Suite TimeLastStand] 时间与重伤 P0 ---")
	_test_clock(r)
	_test_camp(r)
	_test_battle(r)
	_test_settlement(r)
	await _test_p1_season_and_ui(r)
	_test_p2_weather_events_travel(r)


static func _test_clock(r: Node) -> void:
	_reset()
	var expected: Array[String] = ["night", "dawn", "dawn", "day", "day", "dusk", "dusk", "night", "night"]
	var hours: Array[int] = [4, 5, 7, 8, 16, 17, 19, 20, 25]
	var actual: Array[String] = []
	for hour: int in hours:
		actual.append(RunTimeService.resolve_time_of_day(hour))
	RunTimeService.advance_hours(RunData, 15)
	RunTimeService.advance_hours(RunData, 2)
	r.call("_ok", actual == expected and _hour() == 25 and RunTimeService.format_hour(_hour()) == "D2 01:00"
		and RunTimeService.get_sun_interval("dawn") == 11.0, "TL-1: 23→25 跨日，四时段边界与黎明天阳正确")
	var elite: MapNode = _node(MapNode.NodeType.ELITE)
	var boss: MapNode = _node(MapNode.NodeType.BOSS)
	var rest: MapNode = _node(MapNode.NodeType.REST)
	var costs: Array[int] = [RunTimeService.get_node_hour_cost(elite), RunTimeService.get_node_hour_cost(boss),
		RunTimeService.get_node_hour_cost(rest, RunTimeService.WEIGHTED, "heal_lives"),
		RunTimeService.get_node_hour_cost(rest, RunTimeService.WEIGHTED, "camp_wait"),
		RunTimeService.get_node_hour_cost(_node(MapNode.NodeType.EVENT)),
		RunTimeService.get_node_hour_cost(elite, RunTimeService.FIXED),
		RunTimeService.get_node_hour_cost(rest, RunTimeService.FIXED, "heal_lives"),
		RunTimeService.get_node_hour_cost(rest, RunTimeService.FIXED, "camp_wait")]
	r.call("_ok", costs == [2, 2, 2, 6, 1, 1, 1, 6], "TL-2: 主线与无尽等比耗时表")
	RunData.run_modifiers.erase(RunTimeService.KEY)
	var default_ok: bool = _hour() == 8
	RunTimeService.advance_hours(RunData, 14)
	RunData.run_lives = 1
	var promoted: bool = RunData.advance_to_next_act()
	r.call("_ok", default_ok and promoted and _hour() == 32 and RunData.run_lives == 2
		and RunTimeService.get_state(RunData)["season_index"] == 3 and not LastStandService.is_active(RunData), "TL-7: 旧档默认 08:00，过幕到次日 08:00、冬季与 2♥")


static func _test_camp(r: Node) -> void:
	_reset()
	RunData.run_lives = 1
	RunData.damaged_mower_rows.assign([0, 2, 4])
	_pending(MapNode.NodeType.REST)
	var actions: Array = MapEventService.get_rest_event(RunData)["choices"]
	var names: Array[String] = []
	for action: Dictionary in actions: names.append(str(action["label"]))
	MapEventService.apply_choice(RunData, MapEventService.get_rest_event(RunData), 1)
	var earned: bool = _hour() == 14 and RunData.run_lives == 1 and RunData.damaged_mower_rows == [4]
	MapEventService.apply_choice(RunData, MapEventService.get_rest_event(RunData), 1)
	RunData.complete_pending_node()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	RunData.run_modifiers.clear()
	RunSaveService.load_into_run_data(RunData)
	var sun: int = CampRestService.consume_sun(RunData)
	r.call("_ok", names.slice(0, 4) == ["修复防线", "扎营候时", "深度冥想", "园丁特训"] and ("植物铭文" in names) and ("工具工坊" in names) and (not ("移栽传功" in names)) and earned and _hour() == 14
		and sun == 40 and CampRestService.consume_sun(RunData) == 0, "TL-6a: 1♥ 候时 +6h、只修 2 车，旧存档机制保留一次性初阳")
	_reset()
	RunData.run_lives = 1
	RunData.damaged_mower_rows.assign([0, 2])
	RunModifierHelper.set_mod(RunData, "rest_heal_disabled", true)
	_pending(MapNode.NodeType.REST)
	var event: Dictionary = MapEventService.get_rest_event(RunData)
	MapEventService.apply_choice(RunData, event, 0)
	var blocked: bool = _hour() == 8 and RunData.run_lives == 1
	MapEventService.apply_choice(RunData, event, 1)
	r.call("_ok", blocked and RunData.damaged_mower_rows == [0, 2] and _hour() == 14 and CampRestService.consume_sun(RunData) == 50,
		"TL-6b: 过度施肥禁回血修车，候时 +6h 和 +50☀ 生效")
	_reset()
	RunData.run_lives = 1
	_pending(MapNode.NodeType.REST)
	MapEventService.apply_choice(RunData, MapEventService.get_rest_event(RunData), 2)
	var meditation: bool = _hour() == 9 and RunData.total_brain_cells == roundi(1.30 * BalanceCurveService.get_rest_cells(1))
	RunData.complete_pending_node()
	_pending(MapNode.NodeType.REST)
	MapEventService.apply_choice(RunData, MapEventService.get_rest_event(RunData), 3)
	var simulation: Dictionary = PlantGrowthService.simulate_exp_gain(1, 0, 3)
	var trained: bool = _hour() == 10 and RunData.deck.any(func(slot: Dictionary) -> bool:
		return int(slot["exp"]) == int(simulation["exp"]) and int(slot["star"]) == int(simulation["tier"]))
	RunData.complete_pending_node()
	_pending(MapNode.NodeType.REST)
	MapEventService.apply_choice(RunData, MapEventService.get_rest_event(RunData), 0)
	r.call("_ok", meditation and trained and _hour() == 12 and RunData.run_lives > 1, "TL-6c: 重伤冥想 +30%、特训 +1 EXP、修复 +2h 并脱离重伤")


static func _test_battle(r: Node) -> void:
	_reset()
	var blueprint: MapNode = _pending(MapNode.NodeType.BATTLE)
	RunTimeService.advance_hours(RunData, 22)
	blueprint.time_of_day = "night"
	blueprint.spawn_entries.append({"id": "night_sprinter", "golden": false, "clock_night_reinforcement": true})
	var forecast: MapNode = RunTimeEncounter.at_arrival(RunData, blueprint)
	RunModifierHelper.set_mod(RunData, "forced_night", true)
	var locked: MapNode = RunTimeEncounter.at_arrival(RunData, blueprint)
	r.call("_ok", forecast.time_of_day == "dawn" and forecast.spawn_entries.size() == 1 and blueprint.spawn_entries.size() == 2
		and locked.time_of_day == "dawn" and bool(locked.get_meta("clock_night_visual", false)), "TL-1b: 抵达时重算昼夜，永夜仅锁视觉，节点蓝图不变")
	RunModifierHelper.set_mod(RunData, "forced_night", false)
	RunModifierHelper.set_mod(RunData, CampRestService.SUN_KEY, 40)
	var gm: GameManager = _enter_battle(r)
	var live_time: bool = gm.environment_controller.time_of_day == "dawn" and gm.sky_sun_interval == 11.0
	var first_sun: int = gm.current_sun
	var initial_bonus: bool = CampRestService.consume_sun(RunData) == 0 and first_sun >= 90
	RunData.run_lives = 1
	var stayed_normal: bool = not LastStandService.is_latched(gm)
	gm.free()
	gm = _enter_battle(r)
	RunData.run_lives = 2
	var locked_mods: bool = LastStandService.is_battle_active(RunData) and gm.hud.has_node("LastStandVignette")
	var data: PlantData = DataRegistry.get_plant("peashooter")
	var damage: float = StatPipeline.get_plant_stat(data, "attack_damage")
	var crit: float = float(StatPipeline.get_total_stats()["crit_chance"])
	var cd: float = StatPipeline.get_plant_stat(data, "cooldown_time")
	gm.set_meta(LastStandService.BATTLE_FLAG, false)
	var mods_ok: bool = is_equal_approx(damage, 1.22 * StatPipeline.get_plant_stat(data, "attack_damage")) \
		and is_equal_approx(crit - float(StatPipeline.get_total_stats()["crit_chance"]), 0.10) \
		and is_equal_approx(cd, 0.85 * StatPipeline.get_plant_stat(data, "cooldown_time"))
	gm.set_meta(LastStandService.BATTLE_FLAG, true)
	r.call("_ok", live_time and initial_bonus and stayed_normal and locked_mods and mods_ok, "TL-3: 实际昼夜和初阳生效，入战锁存 1♥ 伤害、暴击与卡牌冷却",
		"lt=%s(tod=%s,int=%.1f) ib=%s(sun=%d) sn=%s lm=%s mo=%s" % [str(live_time), gm.environment_controller.time_of_day, gm.sky_sun_interval, str(initial_bonus), first_sun, str(stayed_normal), str(locked_mods), str(mods_ok)])
	_test_placement(r, gm, data)
	gm.free()


static func _test_placement(r: Node, gm: GameManager, pd: PlantData) -> void:
	var grid: GridManager = gm.grid_manager
	var target := Vector2i(4, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	var grass: int = TerrainRule.TerrainType.GRASS
	var grave: int = TerrainRule.TerrainType.GRAVE
	var sides: Array[Vector2i] = LastStandService.get_neighbor_candidates(grid, gm.environment_controller, target, pd)
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		grid.get_cell(target.y, target.x + offset.x).set_terrain_type(grave)
	var vertical: Vector2i = LastStandService.resolve_jitter_target(grid, gm.environment_controller, target, pd, 0.0, rng)
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN]:
		grid.get_cell(target.y + offset.y, target.x).set_terrain_type(grave)
	var fallback: Vector2i = LastStandService.resolve_jitter_target(grid, gm.environment_controller, target, pd, 0.0, rng)
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		grid.get_cell(target.y + offset.y, target.x + offset.x).set_terrain_type(grass)
	r.call("_ok", sides == [target + Vector2i.LEFT, target + Vector2i.RIGHT] and vertical.x == target.x and absi(vertical.y - target.y) == 1 and fallback == target,
		"TL-4a: 手抖同行优先、无同行再上下偏、四周全堵回原格")
	var slot: int = -1
	for i: int in range(RunData.get_battle_deck().size()):
		if RunData.resolve_battle_slot(i).get("plant_id") == pd.plant_id:
			slot = i
	var cost: int = roundi(StatPipeline.get_plant_stat(pd, "sun_cost"))
	gm.current_sun = 999
	_aim(gm, target, pd, slot, 0.0)
	gm.try_place_selected_at(target, slot)
	var shifted: bool = (grid.get_plant_at(2, 3) != null or grid.get_plant_at(2, 5) != null) and grid.get_plant_at(2, 4) == null
	var steady := Vector2i(6, 3)
	_aim(gm, steady, pd, slot, 0.45)
	gm.try_place_selected_at(steady, slot)
	r.call("_ok", shifted and grid.get_plant_at(3, 6) != null and gm.current_sun == 999 - cost * 2
		and RunData.total_plants_placed == 2, "TL-4b: 真实种植入口急放偏移，稳住 0.45s 精确落子，两次各扣一次阳光")
	PlatformProfile.set_mobile_preview(true)
	var touch_cell := Vector2i(5, 4)
	var touch_world: Vector2 = grid.grid_to_world(touch_cell.y, touch_cell.x)
	var release_point: Vector2 = touch_world - PlatformProfile.get_drag_finger_offset()
	MobileTouchHelper.begin_card_drag(slot, Vector2.ZERO)
	_aim(gm, touch_cell, pd, slot, 0.45)
	var released: bool = MobileTouchHelper.handle_release(gm, release_point, Callable(gm.placement_preview, "_is_in_lawn"))
	PlatformProfile.reset_override()
	r.call("_ok", released and grid.get_plant_at(touch_cell.y, touch_cell.x) != null and gm.current_sun == 999 - cost * 3,
		"TL-4c: 移动端拖拽使用手指偏移后的目标格与稳手计时")
	var exempt: bool = LastStandService.is_jitter_exempt(pd, true)
	for id: String in ["cherry_bomb", "ice_shroom", "squash", "lily_pad", "flower_pot"]:
		exempt = exempt and LastStandService.is_jitter_exempt(DataRegistry.get_plant(id), false)
	r.call("_ok", exempt and not LastStandService.is_jitter_exempt(pd, false), "TL-5: 急救、同格堆叠与睡莲花盆豁免")


static func _test_settlement(r: Node) -> void:
	_reset()
	_pending(MapNode.NodeType.ELITE)
	TowerActConfig.finalize_battle_settlement(RunData, 2, 0, false)
	var base: Dictionary = RunData.last_wave_settlement.duplicate(true)
	_reset()
	_pending(MapNode.NodeType.ELITE)
	TowerActConfig.finalize_battle_settlement(RunData, 2, 0, true)
	var boosted: Dictionary = RunData.last_wave_settlement
	var base_gold: int = int(base["gold_settlement"]["total_gold"])
	var stand_gold: int = int(boosted["gold_settlement"]["total_gold"])
	var interest: int = int(base["gold_settlement"].get("interest_gold", 0))
	r.call("_ok", _hour() == 10 and stand_gold == interest + roundi(float(base_gold - interest) * 1.20)
		and int(boosted["total_exp"]) == roundi(float(base["total_exp"]) * 1.20), "TL-3b: 精英结算 +2h，锁存重伤赏金与脑细胞均 +20%")


static func _aim(gm: GameManager, cell: Vector2i, data: PlantData, slot: int, elapsed: float) -> void:
	var preview: PlacementPreview = gm.placement_preview
	gm.hud.set("selected_slot", slot)
	preview.set("_active_plant", data)
	preview.set("_hover_valid", true)
	preview.set("_hover_in_grid", true)
	preview.set("_hover_grid", cell)
	preview.set("_mouse_pos", gm.grid_manager.grid_to_world(cell.y, cell.x))
	LastStandPlacementFeedback.update_aim(preview, 0.0, RunData)
	LastStandPlacementFeedback.update_aim(preview, elapsed, RunData)


static func _reset() -> void:
	RunData.start_brotato_run("gardener", "day_frontyard", "normal", 27125)


static func _hour() -> int:
	return int(RunTimeService.get_state(RunData)["total_hours"])


static func _node(kind: MapNode.NodeType) -> MapNode:
	var node := MapNode.new()
	node.node_type = kind
	node.node_id = "time_test_%s" % str(kind)
	node.col = 3
	if node.is_combat_node(): node.spawn_entries.append({"id": "basic", "golden": false})
	return node


static func _pending(kind: MapNode.NodeType) -> MapNode:
	var node: MapNode = _node(kind)
	var start: MapNode = _node(MapNode.NodeType.START)
	start.col = 0
	start.connected_nodes.append(node)
	RunData.current_map = {"layers": [[start], [node]], "current_layer": 0, "current_node": start, "pending_node": node}
	return node


static func _enter_battle(r: Node) -> GameManager:
	var game: GameManager = BATTLE.instantiate() as GameManager
	r.get_tree().root.add_child(game)
	return game


static func _test_p1_season_and_ui(r: Node) -> void:
	# TL-8: 50/35/15 季节袋配比、同层互斥、连出衰减与兼容路线保底
	var bag_ok := true
	for s_i in range(4):
		var bag := SeasonMapDirector.get_map_bag_weights(s_i)
		var tier_sums := {"home": 0.0, "variant": 0.0, "guest": 0.0}
		for e in bag:
			var t := str(e.get("tier", ""))
			tier_sums[t] = float(tier_sums.get(t, 0.0)) + float(e.get("weight", 0.0))
		if not is_equal_approx(float(tier_sums["home"]), 50.0) or not is_equal_approx(float(tier_sums["variant"]), 35.0) or not is_equal_approx(float(tier_sums["guest"]), 15.0):
			bag_ok = false
	var decay_ok := is_equal_approx(SeasonMapDirector.compute_effective_weight({"preset": "ice_lanes", "weight": 28.0}, "ice_lanes"), 28.0 * 0.35) \
		and is_equal_approx(SeasonMapDirector.compute_effective_weight({"preset": "ice_lanes", "weight": 28.0}, "graves"), 28.0)
	var diversity_ok := true
	var compat_ok := true
	var spring_early_ok := true
	var seen_strong := false
	for seed_i in range(12):
		for act_i in [1, 2, 3]:
			var m := MapGenerator.generate_run_map("day_frontyard", 5100 + seed_i * 13 + act_i, "normal", act_i, {"deck": []})
			for l_i in range(1, m.size()):
				var combat: Array[MapNode] = []
				for nv in (m[l_i] as Array):
					var mn := nv as MapNode
					if mn != null and mn.is_combat_node():
						combat.append(mn)
						if act_i == 1 and l_i <= 2 and SeasonMapDirector.is_strong_mechanic_terrain(mn.terrain_preset):
							spring_early_ok = false
						if SeasonMapDirector.is_strong_mechanic_terrain(mn.terrain_preset):
							seen_strong = true
				if combat.size() >= 2:
					var presets: Dictionary = {}
					var has_land := false
					for cn in combat:
						presets[cn.terrain_preset] = true
						if not SeasonMapDirector.is_strong_mechanic_terrain(cn.terrain_preset):
							has_land = true
					if presets.size() < 2:
						diversity_ok = false
					if not has_land:
						compat_ok = false
				elif combat.size() == 1 and SeasonMapDirector.is_strong_mechanic_terrain(combat[0].terrain_preset):
					compat_ok = false
	var carrier_check := SeasonMapDirector.has_carrier_for_terrain([{"plant_id": "lily_pad"}], "pool_canal") \
		and not SeasonMapDirector.has_carrier_for_terrain([{"plant_id": "peashooter"}], "pool_canal") \
		and SeasonMapDirector.has_carrier_for_terrain([{"plant_id": "flower_pot"}], "roof")
	r.call("_ok", bag_ok and decay_ok and diversity_ok and compat_ok and spring_early_ok and seen_strong and carrier_check,
		"TL-8: 四季袋配比50/35/15、同层互斥、连出×0.35衰减与强机制兼容路线保底",
		"bag=%s dec=%s div=%s cmp=%s spr=%s strong=%s car=%s" % [str(bag_ok), str(decay_ok), str(diversity_ok), str(compat_ok), str(spring_early_ok), str(seen_strong), str(carrier_check)])

	# TL-9: 前瞻 3 层 pool/roof 标签与载具权重抬升
	var root_n := _node(MapNode.NodeType.START)
	var pool_n := _node(MapNode.NodeType.BATTLE); pool_n.terrain_preset = "pool_canal"
	var roof_n := _node(MapNode.NodeType.ELITE); roof_n.terrain_preset = "roof"
	root_n.connected_nodes.append(pool_n)
	pool_n.connected_nodes.append(roof_n)
	var up_tags := MapGenerator.get_upcoming_counter_tags(root_n, 3)
	var tag_ok := ("pool" in up_tags) and ("roof" in up_tags) \
		and SeasonMapDirector.get_upcoming_carrier_boost_mult("lily_pad", up_tags) > 2.0 \
		and SeasonMapDirector.get_upcoming_carrier_boost_mult("flower_pot", up_tags) > 2.0 \
		and ItemRelicBonusHelper.is_sea_shroom_offer_allowed(null, "day_frontyard", up_tags, false)
	r.call("_ok", tag_ok, "TL-9: 前瞻3层识别 pool/roof 标签并抬升睡莲/花盆/水兵菇权重", str(up_tags))

	# TL-10: 地图时钟胶囊无重叠与节点抵达预报
	_reset()
	RunData.ensure_map_initialized()
	var ls := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	r.get_tree().root.add_child(ls)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var clock_pill := ls.header_panel.get_node_or_null("ClockPill") as Control
	var dots_pill := ls.header_panel.get_node_or_null("ActDotsPill") as Control
	var level_pill := ls.header_panel.get_node_or_null("LevelExpPill") as Control
	var layout_ok := clock_pill != null and dots_pill != null and level_pill != null \
		and not clock_pill.get_rect().intersects(dots_pill.get_rect()) \
		and not clock_pill.get_rect().intersects(ls.layer_label.get_rect()) \
		and not ls.layer_label.get_rect().intersects(level_pill.get_rect())
	var cur := RunData.get_current_map_node()
	var next_n := cur.connected_nodes[0] as MapNode
	var deep_n := next_n.connected_nodes[0] as MapNode
	var fc_next := RunTimeService.estimate_arrival_hour(RunData, next_n)
	var fc_deep := RunTimeService.estimate_arrival_hour(RunData, deep_n)
	ls.inspector_panel.inspect_node(next_n, false, true)
	var arr_lbl := ls.inspector_panel.get_node_or_null("ArrivalForecastLabel") as Label
	var txt_next := arr_lbl.text if arr_lbl != null else ""
	ls.inspector_panel.inspect_node(deep_n, false, true)
	var txt_deep := arr_lbl.text if arr_lbl != null else ""
	var clock_txt := (clock_pill.get_child(0) as Label).text if (clock_pill != null and clock_pill.get_child_count() > 0) else ""
	ls.queue_free()
	await r.get_tree().process_frame
	var forecast_ok := layout_ok and ("春" in clock_txt) and ("D1 08:00" in clock_txt) \
		and int(fc_next["delta_hours"]) == 0 and int(fc_next["cost_hours"]) >= 1 \
		and int(fc_deep["delta_hours"]) >= 1 and ("+" in txt_next and "h" in txt_next) and ("预计 " in txt_deep)
	r.call("_ok", forecast_ok, "TL-10: 顶栏时钟胶囊无重叠且节点情报显示动态抵达预报",
		"layout=%s clk='%s' nxt='%s' deep='%s'" % [str(layout_ok), clock_txt, txt_next, txt_deep])


static func _test_p2_weather_events_travel(r: Node) -> void:
	# TL-11: WeatherCatalog 季节温度偏移与四季气候权重
	var base_day := WeatherCatalog.get_ambient_temp("clear", "day")
	var summer_day := WeatherCatalog.get_ambient_temp("clear", "day", SeasonMapDirector.SEASON_SUMMER)
	var autumn_day := WeatherCatalog.get_ambient_temp("clear", "day", SeasonMapDirector.SEASON_AUTUMN)
	var winter_day := WeatherCatalog.get_ambient_temp("clear", "day", SeasonMapDirector.SEASON_WINTER)
	var temp_ok := is_equal_approx(summer_day - base_day, 6.0) and is_equal_approx(autumn_day - base_day, -3.0) and is_equal_approx(winter_day - base_day, -12.0)
	var w_rng := RandomNumberGenerator.new(); w_rng.seed = 20261221
	var winter_cold := true
	var summer_night_no_heat := true
	for _i in range(40):
		var ww := WeatherCatalog.build_node_weather_plan(2, 5, 0, "standard", "day", w_rng, "normal", SeasonMapDirector.SEASON_WINTER)
		if not (str(ww["primary"]) in ["snow", "blizzard", "hail", "overcast"]) or int(ww.get("season_index", -1)) != 3:
			winter_cold = false
		var sw := WeatherCatalog.build_node_weather_plan(1, 5, 0, "standard", "night", w_rng, "normal", SeasonMapDirector.SEASON_SUMMER)
		if str(sw["primary"]) == "heatwave" or int(sw.get("season_index", -1)) != 1:
			summer_night_no_heat = false
	r.call("_ok", temp_ok and winter_cold and summer_night_no_heat, "TL-11: 四季天气权重与温度偏移生效且夏夜禁止酷暑",
		"temp=%s win=%s sum=%s" % [str(temp_ok), str(winter_cold), str(summer_night_no_heat)])

	# TL-12: 3 个时间/卖血重伤奇遇事件结算
	_reset()
	var ev_sun := MapEventService.get_event("time_sundial")
	MapEventService.apply_choice(RunData, ev_sun, 0)
	var sun_shift_ok := posmod(_hour(), 24) == 12 and int(RunModifierHelper.get_mods(RunData).get(CampRestService.SUN_KEY, 0)) == 45
	RunData.run_lives = 2
	var dmg_before := float(RunData.stats.get("damage_pct", 0.0))
	MapEventService.apply_choice(RunData, MapEventService.get_event("blood_furnace"), 0)
	var blood_ok := RunData.run_lives == 1 and LastStandService.is_active(RunData) and is_equal_approx(float(RunData.stats.get("damage_pct", 0.0)) - dmg_before, 0.16)
	RunData.run_lives = 3
	var g_before := RunData.gold
	var h_before := _hour()
	MapEventService.apply_choice(RunData, MapEventService.get_event("midnight_pact"), 0)
	var pact_ok := RunData.run_lives == 2 and _hour() == h_before + 6 and RunData.gold == g_before + 95 and int(RunModifierHelper.get_mods(RunData).get(CampRestService.SUN_KEY, 0)) == 50
	r.call("_ok", sun_shift_ok and blood_ok and pact_ok, "TL-12: 日晷祭坛/余烬血炉/守夜契约结算与重伤联动生效",
		"sun=%s blood=%s pact=%s" % [str(sun_shift_ok), str(blood_ok), str(pact_ok)])

	# TL-13: 无尽旅行启用 fixed_1h 与每 6 轮换季
	_reset()
	RunModifierHelper.set_mod(RunData, "travel_continue_ready", true)
	RunModifierHelper.set_mod(RunData, "travel_continue_snapshot", [])
	var entered := TravelRunService.enter_from_victory(RunData)
	var st0 := RunTimeService.get_state(RunData).duplicate(true)
	var node_r1 := TravelRoundDirector.build_round_node(RunData, DataRegistry)
	var tr_st := TravelRunService.get_state(RunData)
	tr_st["round"] = 7
	TravelRunService.set_state(RunData, tr_st)
	var node_r7 := TravelRoundDirector.build_round_node(RunData, DataRegistry)
	TravelRunService.on_round_cleared(null, RunData, RunData.run_lives, 0)
	var st_after := RunTimeService.get_state(RunData)
	var travel_ok := entered and str(st0.get("mode", "")) == RunTimeService.FIXED and int(st0.get("season_index", -1)) == 0 \
		and int(node_r1.wave_mod.get("travel_season_index", -1)) == 0 \
		and int(node_r7.wave_mod.get("travel_season_index", -1)) == 1 \
		and int(st_after.get("total_hours", 0)) == RunTimeService.START_HOUR + 1 \
		and int(st_after.get("season_index", -1)) == 1
	r.call("_ok", travel_ok, "TL-13: 无尽旅行启用 fixed_1h 单调时钟与每6轮四季轮回",
		"ent=%s m=%s r1=%d r7=%d h=%d s=%d" % [str(entered), str(st0.get("mode", "")), int(node_r1.wave_mod.get("travel_season_index", -1)), int(node_r7.wave_mod.get("travel_season_index", -1)), int(st_after.get("total_hours", 0)), int(st_after.get("season_index", -1))])
