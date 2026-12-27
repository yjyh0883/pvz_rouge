extends RefCounted
class_name DoomShroomCraterSuite

## 毁灭菇与弹坑系统回归测试（DS-1 ~ DS-6）


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _make_sandbox(r: Node) -> Dictionary:
	var holder := Node2D.new()
	holder.name = "DoomShroomSandbox"
	r.add_child(holder)
	var grid := GridManager.new()
	holder.add_child(grid)
	await r.get_tree().process_frame
	return {"holder": holder, "grid": grid}


static func _cleanup_sandbox(r: Node, sb: Dictionary) -> void:
	var grid := sb.get("grid") as GridManager
	CraterService.clear_all(grid)
	var h := sb.get("holder") as Node
	if h != null and is_instance_valid(h):
		h.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func _spawn_plant(parent: Node, pid: String, row: int, col: int, grid: GridManager) -> PlantBase:
	var dr := parent.get_node("/root/DataRegistry")
	var pd := dr.call("get_plant", pid) as PlantData
	var sc := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p := sc.instantiate() as PlantBase
	p.grid_pos = Vector2i(col, row)
	p.position = grid.grid_to_world(row, col)
	p.setup(pd, 1, grid.get_terrain_at(row, col), 0)
	parent.add_child(p)
	grid.place_plant(p, row, col)
	return p


static func _spawn_zombie(parent: Node, zid: String, row: int, pos: Vector2) -> ZombieBase:
	var dr := parent.get_node("/root/DataRegistry")
	var zd := dr.call("get_zombie", zid) as ZombieData
	var sc := load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z := sc.instantiate() as ZombieBase
	z.row = row
	z.position = pos
	z.setup(zd)
	parent.add_child(z)
	return z


static func run(r: Node) -> void:
	print("\n---------- 毁灭菇与弹坑系统回归 ----------")
	await _test_ds1_assets_and_data(r)
	await _test_ds2_explode_leaves_crater(r)
	await _test_ds3_crater_blocks_placement(r)
	await _test_ds4_water_and_roof_variants(r)
	await _test_ds5_fade_and_expire(r)
	await _test_ds6_grid_clear_resets_craters(r)


static func _test_ds1_assets_and_data(r: Node) -> void:
	var dr := r.get_node("/root/DataRegistry")
	var pd := dr.call("get_plant", "doom_shroom") as PlantData
	_ok(r, pd != null, "DS-1: DataRegistry 注册 doom_shroom")
	if pd == null:
		return
	_ok(r, pd.bomber_mode == "doom_blast" and pd.sun_cost == 125 and pd.explosion_damage >= 1800.0, "DS-1: 毁灭菇数值与模式正确", "mode=%s cost=%d dmg=%.0f" % [pd.bomber_mode, pd.sun_cost, pd.explosion_damage])
	_ok(r, ResourceLoader.exists("res://scenes/plants/doom_shroom.tscn"), "DS-1: doom_shroom 场景存在")
	_ok(r, ResourceLoader.exists("res://assets/cards/card_doom_shroom.png"), "DS-1: 毁灭菇卡面存在")
	_ok(r, ResourceLoader.exists("res://assets/audio/sfx/doom_boom.ogg"), "DS-1: 毁灭菇音效存在")
	var sf := VisualAssets.get_plant_frames("doom_shroom")
	_ok(r, sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") >= 10, "DS-1: 毁灭菇待机帧就绪", "frames=%d" % (sf.get_frame_count("idle") if sf != null and sf.has_animation("idle") else 0))
	for fn: String in [
		"crater_day.png", "crater_night.png", "crater_fading_day.png", "crater_fading_night.png",
		"crater_roof_center.png", "crater_roof_center_fading.png", "crater_roof_left.png", "crater_roof_left_fading.png",
		"crater_water_day.png", "crater_water_day_fading.png", "crater_water_night.png", "crater_water_night_fading.png",
	]:
		_ok(r, ResourceLoader.exists("res://assets/effects/crater/" + fn), "DS-1: 弹坑贴图存在 " + fn)
	for fn: String in ["base.png", "stem.png", "top.png", "boom_word.png"]:
		_ok(r, ResourceLoader.exists("res://assets/effects/doom_shroom/" + fn), "DS-1: 蘑菇云贴图存在 " + fn)


static func _test_ds2_explode_leaves_crater(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var doom := _spawn_plant(holder, "doom_shroom", 2, 4, grid) as CherryBomb
	var cell := grid.get_cell(2, 4)
	var z_near := _spawn_zombie(holder, "basic", 2, grid.grid_to_world(2, 5))
	var z_far := _spawn_zombie(holder, "basic", 0, grid.grid_to_world(0, 8))
	await r.get_tree().process_frame
	doom._explode()
	await r.get_tree().process_frame
	_ok(r, not is_instance_valid(z_near) or not z_near.is_active, "DS-2: 毁灭菇击杀范围内僵尸")
	_ok(r, is_instance_valid(z_far) and z_far.is_active, "DS-2: 范围外僵尸不受毁灭菇秒杀")
	_ok(r, CraterService.has_crater(cell), "DS-2: 毁灭菇爆炸后留下弹坑标记")
	_ok(r, cell.get_node_or_null(CraterService.OVERLAY_NAME) != null, "DS-2: 弹坑格挂载 CraterOverlay 贴图")
	_ok(r, absf(CraterService.get_remaining(Vector2i(4, 2)) - CraterService.DEFAULT_DURATION) < 1.0, "DS-2: 弹坑初始时长 180s", "rem=%.1f" % CraterService.get_remaining(Vector2i(4, 2)))
	await _cleanup_sandbox(r, sb)


static func _test_ds3_crater_blocks_placement(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var dr := r.get_node("/root/DataRegistry")
	var cell := grid.get_cell(1, 3)
	_ok(r, CraterService.spawn_crater(grid, 1, 3, null, 180.0, true), "DS-3: 生成弹坑成功")
	var pea := dr.call("get_plant", "peashooter") as PlantData
	var pump := dr.call("get_plant", "pumpkin") as PlantData
	var pad := dr.call("get_plant", "lily_pad") as PlantData
	_ok(r, not CellSlotHelper.can_place_in_cell(cell, pea), "DS-3: 弹坑禁止种植主植物")
	_ok(r, not CellSlotHelper.can_place_in_cell(cell, pump), "DS-3: 弹坑禁止放置护盾壳")
	_ok(r, not CellSlotHelper.can_place_in_cell(cell, pad), "DS-3: 弹坑禁止放置载具")
	_ok(r, CellSlotHelper.get_placement_reject_reason(cell, pea) == "弹坑尚未恢复！", "DS-3: 禁种提示正确", CellSlotHelper.get_placement_reject_reason(cell, pea))
	var mv := GloveSwapHelper.can_host_moved_main_plant(grid, cell, pea, null)
	_ok(r, not bool(mv.get("ok", true)), "DS-3: 手套禁止移入弹坑格")
	await _cleanup_sandbox(r, sb)


static func _test_ds4_water_and_roof_variants(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var w_cell := grid.get_cell(2, 3)
	w_cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	var pad := _spawn_plant(holder, "lily_pad", 2, 3, grid)
	var doom := _spawn_plant(holder, "doom_shroom", 2, 3, grid) as CherryBomb
	await r.get_tree().process_frame
	var prev_theme := VisualAssets.active_theme_id
	VisualAssets.set_active_theme("day_frontyard")
	doom._explode()
	await r.get_tree().process_frame
	_ok(r, not w_cell.has_carrier() and (not is_instance_valid(pad) or not pad.is_active), "DS-4: 水域毁灭菇摧毁睡莲")
	_ok(r, CraterService.get_variant(Vector2i(3, 2)) == "water_day", "DS-4: 昼泳池弹坑变体 water_day", CraterService.get_variant(Vector2i(3, 2)))
	VisualAssets.set_active_theme("mist_night")
	CraterService.spawn_crater(grid, 2, 4, null, 180.0, true)
	_ok(r, CraterService.get_variant(Vector2i(4, 2)) == "night", "DS-4: 黑夜草坪弹坑变体 night", CraterService.get_variant(Vector2i(4, 2)))
	VisualAssets.set_active_theme(prev_theme)
	grid.is_roof_layout = true
	CraterService.spawn_crater(grid, 1, 2, null, 180.0, true)
	CraterService.spawn_crater(grid, 1, 6, null, 180.0, true)
	_ok(r, CraterService.get_variant(Vector2i(2, 1)) == "roof_left", "DS-4: 屋顶左坡弹坑变体 roof_left", CraterService.get_variant(Vector2i(2, 1)))
	_ok(r, CraterService.get_variant(Vector2i(6, 1)) == "roof_center", "DS-4: 屋顶平顶弹坑变体 roof_center", CraterService.get_variant(Vector2i(6, 1)))
	await _cleanup_sandbox(r, sb)


static func _test_ds5_fade_and_expire(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var grid := sb["grid"] as GridManager
	var cell := grid.get_cell(3, 5)
	CraterService.spawn_crater(grid, 3, 5, null, 180.0, true)
	CraterService.tick(grid, 95.0)
	_ok(r, CraterService.has_crater(cell) and CraterService.is_fading(Vector2i(5, 3)), "DS-5: 过半时间切换 fading 状态")
	CraterService.tick(grid, 82.0)
	var ov := cell.get_node_or_null(CraterService.OVERLAY_NAME) as Sprite2D
	_ok(r, ov != null and ov.modulate.a < 0.99, "DS-5: 最后6秒平滑淡出 alpha", "a=%.2f" % (ov.modulate.a if ov != null else -1.0))
	CraterService.tick(grid, 5.0)
	_ok(r, not CraterService.has_crater(cell) and cell.get_node_or_null(CraterService.OVERLAY_NAME) == null, "DS-5: 到期自动清除弹坑并恢复")
	await _cleanup_sandbox(r, sb)


static func _test_ds6_grid_clear_resets_craters(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var grid := sb["grid"] as GridManager
	var dr := r.get_node("/root/DataRegistry")
	var cell := grid.get_cell(0, 0)
	CraterService.spawn_crater(grid, 0, 0, null, 180.0, true)
	grid.clear_all()
	var pea := dr.call("get_plant", "peashooter") as PlantData
	_ok(r, CraterService.count_active() == 0 and not CraterService.has_crater(cell) and CellSlotHelper.can_place_in_cell(cell, pea), "DS-6: clear_all 清空弹坑并恢复可种植")
	await _cleanup_sandbox(r, sb)
