extends RefCounted
class_name WaterparkConveyorSuite

## Independent roof-waterpark terrain mechanics; no Easter egg mode required.
static func run(r: Node) -> void:
	await _ss15_roof_waterpark_conveyor(r)
	await _ss16_roof_waterpark_left_edge_and_anchor(r)
	var duck := WaterRoofCascadeHelper.init_duck_state()
	var cd_ok := float(duck["cooldown"]) >= WaterRoofCascadeHelper.DUCK_INTERVAL_MIN
	WaterRoofCascadeHelper.force_duck_for_preview(duck,1,500.0)
	WaterRoofCascadeHelper.tick_duck(duck,0.5,true)
	var moves := bool(duck["active"]) and float(duck["x"]) < 500.0
	WaterRoofCascadeHelper.tick_duck(duck,10.0,true)
	WaterTestFixture.ok(r,cd_ok and moves and not bool(duck["active"]) and FileAccess.file_exists(WaterRoofCascadeHelper.TEX_RUBBER_DUCK),"WP-3: 橡皮鸭沿滑道漂流并离场，迁移资源可读")
	await _wp4_roof_no_special_tiles(r)


static func _wp4_roof_no_special_tiles(r: Node) -> void:
	var sb := await WaterTestFixture.make(r)
	var g := sb["grid"] as GridManager
	var bad := 0
	for preset in ["roof", "roof_waterpark", "scorch_roof"]:
		g.apply_terrain_preset(preset, {"id": "energy_surge"})
		for cv in g.cells:
			var t := (cv as Cell).terrain_type
			if t == TerrainRule.TerrainType.POWER_TILE or t == TerrainRule.TerrainType.SUN_TILE:
				bad += 1
	var roof_map := load("res://resources/maps/roof_standard.tres") as BattleMapData
	g.apply_battle_map(roof_map, {"id": "energy_surge"})
	for cv in g.cells:
		var t := (cv as Cell).terrain_type
		if t == TerrainRule.TerrainType.POWER_TILE or t == TerrainRule.TerrainType.SUN_TILE:
			bad += 1
	WaterTestFixture.ok(r, bad == 0, "WP-4: 屋顶预设与 roof_standard 不生成能量砖或阳光砖", "bad=%d" % bad)
	await WaterTestFixture.clean(r, sb)

static func _ss15_roof_waterpark_conveyor(r: Node) -> void:
	WaterTestFixture.start_run(r,1501)
	var sb := await WaterTestFixture.make(r)
	var h := sb["holder"] as Node2D
	var g := sb["grid"] as GridManager
	g.apply_terrain_preset("roof", {})
	FloodTerrainService.apply_water_terrain(g, "roof", {})
	g.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(g)

	# Row 1: (1,0) lily bumper blocker, (1,1) lily+pea, (1,2) lily+pea+pumpkin 3-layer stack
	var l0 := WaterTestFixture.spawn_plant(h, "lily_pad", 1, 0, g)
	var l1 := WaterTestFixture.spawn_plant(h, "lily_pad", 1, 1, g)
	var p1 := WaterTestFixture.spawn_plant(h, "peashooter", 1, 1, g)
	var l2 := WaterTestFixture.spawn_plant(h, "lily_pad", 1, 2, g)
	var p2 := WaterTestFixture.spawn_plant(h, "peashooter", 1, 2, g)
	var sh2 := WaterTestFixture.spawn_plant(h, "pumpkin", 1, 2, g)
	# Row 3: standalone sea_shroom at (3,3), net-bound immovable at (3,5)
	var ss := WaterTestFixture.spawn_plant(h, "sea_shroom", 3, 3, g)
	var locked_ss := WaterTestFixture.spawn_plant(h, "sea_shroom", 3, 5, g)
	locked_ss.set_meta(LawnPotionService.META_LOCK_GLOVE, true)

	var p2_cd0 := p2.get_effective_stat("attack_cooldown")
	var ss_cd0 := ss.get_effective_stat("attack_cooldown")
	var moved1 := WaterSlideConveyorHelper.execute_pulse(g)
	var queue_ok := moved1 == 1 \
		and g.get_cell(1, 0).carrier_plant == l0 \
		and g.get_cell(1, 1).carrier_plant == l1 and g.get_cell(1, 1).current_plant == p1 \
		and g.get_cell(1, 2).carrier_plant == l2 and g.get_cell(1, 2).current_plant == p2 and g.get_cell(1, 2).shell_plant == sh2 \
		and is_equal_approx(WaterSlideConveyorHelper.get_surf_speed_mult(p1), 1.0) \
		and is_equal_approx(WaterSlideConveyorHelper.get_surf_speed_mult(p2), 1.0) \
		and g.get_cell(3, 2).current_plant == ss and ss.grid_pos == Vector2i(2, 3) and not g.get_cell(3, 3).is_occupied \
		and is_equal_approx(WaterSlideConveyorHelper.get_surf_speed_mult(ss), WaterSlideConveyorHelper.SURF_SPEED_MULT) \
		and ss.get_effective_stat("attack_cooldown") < ss_cd0 * 0.90 \
		and g.get_cell(3, 5).current_plant == locked_ss and not g.get_cell(3, 4).is_occupied

	g.remove_plant(1, 0, l0)
	l0.queue_free()
	await r.get_tree().process_frame
	var moved2 := WaterSlideConveyorHelper.execute_pulse(g)
	var c10 := g.get_cell(1, 0)
	var c11 := g.get_cell(1, 1)
	var c12 := g.get_cell(1, 2)
	var cascade_ok := moved2 == 3 \
		and c10.carrier_plant == l1 and c10.current_plant == p1 and p1.grid_pos == Vector2i(0, 1) \
		and c11.carrier_plant == l2 and c11.current_plant == p2 and c11.shell_plant == sh2 \
		and l2.is_active and p2.is_active and sh2.is_active \
		and l2.grid_pos == Vector2i(1, 1) and p2.grid_pos == Vector2i(1, 1) and sh2.grid_pos == Vector2i(1, 1) \
		and not c12.is_occupied and not c12.has_carrier() and not c12.has_shell() \
		and is_equal_approx(WaterSlideConveyorHelper.get_surf_speed_mult(p2), WaterSlideConveyorHelper.SURF_SPEED_MULT) \
		and p2.get_effective_stat("attack_cooldown") < p2_cd0 * 0.90 \
		and g.get_cell(3, 5).current_plant == locked_ss

	var mower_ok := true
	for mr in range(GridManager.ROWS):
		if WaterUnitVisualHelper.get_mower_pos(mr).x < 132.0:
			mower_ok = false
	WaterTestFixture.ok(r, queue_ok and cascade_ok and mower_ok,
		"WP-1: 屋顶水上乐园顺流漂移滑道(A1末端拦停/三层整栈级联/冲浪加速/网缚免疫/推车内收)",
		"m1=%d m2=%d q=%s c=%s mower=%s" % [moved1, moved2, str(queue_ok), str(cascade_ok), str(mower_ok)])
	await WaterTestFixture.clean(r,sb)


static func _ss16_roof_waterpark_left_edge_and_anchor(r: Node) -> void:
	WaterTestFixture.start_run(r,1601)
	var sb := await WaterTestFixture.make(r)
	var h := sb["holder"] as Node2D
	var g := sb["grid"] as GridManager
	g.apply_terrain_preset("roof", {})
	FloodTerrainService.apply_water_terrain(g, "roof", {})
	g.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(g)

	# 1. 栈道推车坐标（防裁底）与斜坡倾角（过屋脊回正）
	var pos_ok := true
	for mr in range(GridManager.ROWS):
		var mp := WaterUnitVisualHelper.get_mower_pos(mr)
		if mp.x < 132.0 or mp.y > 665.0:
			pos_ok = false
	var rot_ok := WaterUnitVisualHelper.get_roof_mower_slope_rot(g, 138.0) < -0.10 \
		and is_equal_approx(WaterUnitVisualHelper.get_roof_mower_slope_rot(g, 700.0), 0.0)

	# 2. 坚果/高坚果吃水下锚筑坝，移除后后方顺流级联滑退
	var l2 := WaterTestFixture.spawn_plant(h, "lily_pad", 1, 2, g)
	var wn := WaterTestFixture.spawn_plant(h, "wallnut", 1, 2, g)
	var l3 := WaterTestFixture.spawn_plant(h, "lily_pad", 1, 3, g)
	var p3 := WaterTestFixture.spawn_plant(h, "peashooter", 1, 3, g)
	var m_dam := WaterSlideConveyorHelper.execute_pulse(g, true)
	var dam_hold_ok := m_dam == 0 and g.get_cell(1, 2).current_plant == wn and g.get_cell(1, 3).current_plant == p3
	g.remove_plant(1, 2, wn)
	wn.queue_free()
	g.remove_plant(1, 2, l2)
	l2.queue_free()
	await r.get_tree().process_frame
	var m_release := WaterSlideConveyorHelper.execute_pulse(g, true)
	var dam_release_ok := m_release == 1 and g.get_cell(1, 2).carrier_plant == l3 and g.get_cell(1, 2).current_plant == p3 and not g.get_cell(1, 3).is_occupied

	# 3. 屋顶折角平坡区(col>=5)每 2 脉冲缓漂 1 格（此时 row 1 的 (1,2) 也处于斜坡区同步漂移）
	var ss_slope := WaterTestFixture.spawn_plant(h, "sea_shroom", 3, 2, g)
	var ss_flat := WaterTestFixture.spawn_plant(h, "sea_shroom", 3, 6, g)
	var m_odd := WaterSlideConveyorHelper.execute_pulse(g, false)
	var odd_ok := m_odd == 2 and g.get_cell(1, 1).current_plant == p3 and g.get_cell(3, 1).current_plant == ss_slope and g.get_cell(3, 6).current_plant == ss_flat
	var m_even := WaterSlideConveyorHelper.execute_pulse(g, true)
	var even_ok := m_even == 3 and g.get_cell(1, 0).current_plant == p3 and g.get_cell(3, 0).current_plant == ss_slope and g.get_cell(3, 5).current_plant == ss_flat

	# 4. 合页滤水闸开启与回弹闭合
	var gs := WaterparkLeftEdgeHelper.init_gate_state()
	var trig_ok := WaterparkLeftEdgeHelper.trigger_gate(gs, 1)
	var dirty_open := WaterparkLeftEdgeHelper.tick_gates(gs, 0.12)
	var open_ok := trig_ok and dirty_open and float((gs["open"] as Dictionary)[1]) > 0.5
	WaterparkLeftEdgeHelper.tick_gates(gs, 1.0)
	var close_ok := is_equal_approx(float((gs["open"] as Dictionary)[1]), 0.0)

	# 5. 右端 U 型围栏裁剪边界：所有水面多边形顶点严禁超过内壁上限
	var outlet_ok := true
	for wr: int in [1, 3]:
		var poly := WaterparkOutletHelper.build_water_surface_poly(wr, 140.0, 1040.0)
		var max_allowed := WaterparkOutletHelper.get_inner_max_x(wr)
		if poly.size() < 6 or max_allowed >= 990.0:
			outlet_ok = false
		for pt: Vector2 in poly:
			if pt.x > max_allowed + 0.01:
				outlet_ok = false

	WaterTestFixture.ok(r, pos_ok and rot_ok and dam_hold_ok and dam_release_ok and odd_ok and even_ok and open_ok and close_ok and outlet_ok,
		"WP-2: 屋顶水乐园左缘栈道/推车倾角/合页滤水闸/坚果筑坝/折角缓漂/右端围栏裁剪",
		"pos=%s rot=%s dam=%s/%s zone=%s/%s gate=%s/%s outlet=%s" % [str(pos_ok), str(rot_ok), str(dam_hold_ok), str(dam_release_ok), str(odd_ok), str(even_ok), str(open_ok), str(close_ok), str(outlet_ok)])
	await WaterTestFixture.clean(r,sb)

