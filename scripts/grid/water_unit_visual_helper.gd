extends RefCounted
class_name WaterUnitVisualHelper

## 屋顶水上乐园 5x9 精准视觉曲线校准 + 水生单位接触涟漪/浮动/尾流 + 昼夜 TintCompositor 环境光
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const WATERPARK_META := "roof_waterpark_active"
const MOWER_POS: Array[Vector2] = [
	Vector2(138.0, 250.0),
	Vector2(138.0, 351.0),
	Vector2(136.0, 470.0),
	Vector2(135.0, 591.0),
	Vector2(134.0, 654.0),
]

# 基于 V4 lawn_roof_waterpark_day.jpg 实测中心线（5 行 x 9 列，col 0..8 -> wx 190..990）
const CELL_Y: Array = [
	[238.0, 218.0, 198.0, 178.0, 158.0, 140.0, 140.0, 140.0, 140.0],
	[340.0, 322.0, 302.0, 282.0, 262.0, 250.0, 250.0, 249.0, 249.0],
	[462.0, 444.0, 424.0, 404.0, 384.0, 366.0, 366.0, 366.0, 366.0],
	[583.0, 563.0, 541.0, 519.0, 499.0, 483.0, 483.0, 483.0, 483.0],
	[672.0, 656.0, 638.0, 620.0, 602.0, 584.0, 584.0, 584.0, 584.0],
]

const ZOMBIE_Y: Array = [
	[234.0, 214.0, 194.0, 174.0, 154.0, 136.0, 136.0, 136.0, 136.0],
	[334.0, 316.0, 296.0, 276.0, 256.0, 244.0, 244.0, 244.0, 244.0],
	[458.0, 440.0, 420.0, 400.0, 380.0, 362.0, 362.0, 362.0, 362.0],
	[577.0, 557.0, 535.0, 513.0, 493.0, 479.0, 479.0, 479.0, 479.0],
	[666.0, 650.0, 632.0, 614.0, 596.0, 578.0, 578.0, 578.0, 578.0],
]

const WATER_MID_R1: Array[float] = [352.8, 334.8, 313.2, 292.2, 271.8, 259.2, 259.2, 257.4, 257.4]
const WATER_MID_R3: Array[float] = [595.8, 575.4, 553.8, 531.0, 510.0, 495.0, 495.0, 498.0, 496.0]

const NIGHT_TINT_UNIT := Color(0.87, 0.91, 1.02)
const NIGHT_TINT_LILY := Color(0.78, 0.87, 0.98)


class WaterContactRing extends Node2D:
	var is_shroom: bool = false
	var is_night: bool = false
	var phase: float = 0.0

	func _draw() -> void:
		var base_c := Color(0.62, 0.78, 0.98) if is_night else Color(0.82, 0.97, 0.99)
		var sh_c := Color(0.06, 0.16, 0.28, 0.34 if is_night else 0.26)
		var ry := 12.0 if is_shroom else 14.0
		var rx := 24.0 if is_shroom else 31.0
		# 浅蓝水面接触阴影，取代悬空黑色陆地椭圆影
		draw_set_transform(Vector2(0.0, 19.0 if is_shroom else 16.0), 0.0, Vector2(1.0, ry / rx))
		draw_circle(Vector2.ZERO, rx * 0.92, sh_c)
		var r_ring := rx * (0.98 + 0.08 * sin(phase))
		draw_arc(Vector2.ZERO, r_ring, 0.15, PI * 1.15, 16, Color(base_c.r, base_c.g, base_c.b, 0.42), 1.8, true)
		draw_arc(Vector2.ZERO, r_ring * 1.12, PI * 1.25, PI * 1.92, 12, Color(base_c.r, base_c.g, base_c.b, 0.28), 1.4, true)
		if is_shroom:
			# 底部 12% 浅蓝浸水弧边，消除水兵菇漂浮感
			draw_arc(Vector2(0.0, -4.0), 20.0, 0.12, PI - 0.12, 16, Color(base_c.r, base_c.g, base_c.b, 0.60), 3.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class WaterWakeNode extends Node2D:
	var is_dolphin: bool = false
	var is_night: bool = false
	var wake_alpha: float = 0.0
	var phase: float = 0.0
	var wake_x: float = 10.0
	var wake_y: float = 34.0

	func _draw() -> void:
		if wake_alpha <= 0.02:
			return
		var col := Color(0.76, 0.88, 1.0, wake_alpha * 0.48) if is_night else Color(0.90, 0.99, 1.0, wake_alpha * 0.56)
		var col_soft := Color(col.r, col.g, col.b, col.a * 0.55)
		var y0 := wake_y
		var x0 := wake_x
		var spread := 14.0 if is_dolphin else 9.0
		var length := 38.0 if is_dolphin else 26.0
		var drift := fmod(phase * 12.0, 9.0)
		# 柔和双弧尾流 + 散落水泡（避免僵硬折线箭头感）
		var top_pts := PackedVector2Array([
			Vector2(x0, y0 - 1.0),
			Vector2(x0 + length * 0.45, y0 - spread * 0.55),
			Vector2(x0 + length + drift * 0.6, y0 - spread),
		])
		var bot_pts := PackedVector2Array([
			Vector2(x0, y0 + 2.0),
			Vector2(x0 + length * 0.45, y0 + spread * 0.55),
			Vector2(x0 + length + drift * 0.6, y0 + spread),
		])
		draw_polyline(top_pts, col, 2.0, true)
		draw_polyline(bot_pts, col_soft, 1.8, true)
		draw_circle(Vector2(x0 + 8.0 + drift * 1.1, y0 - 1.0), 2.4, col)
		draw_circle(Vector2(x0 + 19.0 + drift * 1.0, y0 + 3.0), 1.9, col_soft)
		draw_circle(Vector2(x0 + 28.0 + drift * 0.9, y0 - spread * 0.45), 1.6, col_soft)


static func is_waterpark_roof(grid: Node) -> bool:
	return grid != null and is_instance_valid(grid) and bool(grid.get("is_roof_layout")) and bool(grid.get_meta(WATERPARK_META, false))


static func get_cell_y(row: int, col: int) -> float:
	var r := clampi(row, 0, GridManager.ROWS - 1)
	var c := clampi(col, 0, GridManager.COLS - 1)
	return float((CELL_Y[r] as Array)[c])


static func _sample_row_x(arr: Array, world_x: float) -> float:
	var t := (world_x - 190.0) / 100.0
	if t <= 0.0:
		var slope0 := float(arr[1]) - float(arr[0])
		return float(arr[0]) + clampf(t, -0.7, 0.0) * slope0
	if t >= 8.0:
		return float(arr[8])
	var i0 := int(floor(t))
	var f := t - float(i0)
	return lerpf(float(arr[i0]), float(arr[i0 + 1]), f)


static func get_ground_y(row: int, world_x: float) -> float:
	var r := clampi(row, 0, GridManager.ROWS - 1)
	return _sample_row_x(ZOMBIE_Y[r] as Array, world_x)


static func get_water_mid_y(row: int, world_x: float) -> float:
	if row == 1:
		return _sample_row_x(WATER_MID_R1, world_x)
	if row == 3:
		return _sample_row_x(WATER_MID_R3, world_x)
	return get_ground_y(row, world_x)


static func pick_closest_row(col: int, world_y: float) -> int:
	var c := clampi(col, 0, GridManager.COLS - 1)
	var best_r := 0
	var best_d := INF
	for r in range(GridManager.ROWS):
		var d := absf(world_y - get_cell_y(r, c))
		if d < best_d:
			best_d = d
			best_r = r
	return best_r


static func get_mower_pos(row: int) -> Vector2:
	return MOWER_POS[clampi(row, 0, GridManager.ROWS - 1)]


static func get_roof_mower_slope_rot(grid: Node, world_x: float) -> float:
	if not RoofLayoutHelper.is_roof_active(grid):
		return 0.0
	if world_x <= RoofLayoutHelper.RIDGE_X - 24.0:
		return -0.19
	if world_x < RoofLayoutHelper.RIDGE_X + 24.0:
		return lerpf(-0.19, 0.0, (world_x - (RoofLayoutHelper.RIDGE_X - 24.0)) / 48.0)
	if world_x > RoofLayoutHelper.RIGHT_RIDGE_X:
		return lerpf(0.0, 0.14, clampf((world_x - RoofLayoutHelper.RIGHT_RIDGE_X) / 48.0, 0.0, 1.0))
	return 0.0


static func attach_cleaner_water_ring(mower: Node) -> void:
	if mower == null or not is_instance_valid(mower):
		return
	var ring := mower.get_node_or_null("CleanerWaterRing") as WaterContactRing
	if ring == null:
		ring = WaterContactRing.new()
		ring.name = "CleanerWaterRing"
		ring.is_shroom = false
		ring.z_index = -1
		ring.scale = Vector2(0.84, 0.78)
		ring.rotation = -0.19
		ring.position = Vector2(0.0, 4.0)
		mower.add_child(ring)
		mower.move_child(ring, 0)
	ring.visible = true
	ring.is_night = is_night_scene(mower)
	ring.queue_redraw()


static func is_night_scene(node: Node) -> bool:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return false
	var gm := node.get_tree().get_first_node_in_group("game_manager")
	if gm == null:
		return false
	var bg := gm.get("background") as TextureRect
	if bg == null or bg.texture == null:
		return false
	return "night" in bg.texture.resource_path


static func sync_unit_night_tint(unit: Node) -> void:
	if unit == null or not is_instance_valid(unit) or not unit.is_inside_tree():
		return
	var tc_v: Variant = unit.get("tint_comp")
	var anim := unit.get("anim_sprite") as CanvasItem
	if not (tc_v is TintCompositor) or anim == null:
		return
	var tc := tc_v as TintCompositor
	if is_night_scene(unit):
		var pd := unit.get("plant_data") as PlantData
		var is_lily := pd != null and pd.plant_id == "lily_pad"
		tc.set_factor("night_ambient", NIGHT_TINT_LILY if is_lily else NIGHT_TINT_UNIT, anim)
	else:
		tc.clear_factor("night_ambient", anim)


static func is_aquatic_plant(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd := plant.get("plant_data") as PlantData
	return pd != null and pd.plant_id in ["lily_pad", "sea_shroom", "cattail"]


static func tick_plant_visuals(plant: PlantBase, delta: float) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	sync_unit_night_tint(plant)
	if plant.has_meta("water_slide_surf_until_ms") and BattleClock.now_ms() >= int(plant.get_meta("water_slide_surf_until_ms", 0)):
		plant.remove_meta("water_slide_surf_until_ms")
		plant.clear_tint_factor("water_slide_surf")
	var on_water := plant.cell_terrain == TerrainRule.TerrainType.WATER or plant.carrier_id == "lily_pad"
	var pd := plant.plant_data
	var pid := pd.plant_id if pd != null else ""
	var direct_water := plant.cell_terrain == TerrainRule.TerrainType.WATER and (pid in ["lily_pad", "sea_shroom", "cattail"])

	# 原生水生植物直接在水面时隐藏陆地黑影并挂浅蓝接触水纹
	var ring := plant.get_node_or_null("WaterContactRing") as WaterContactRing
	if direct_water:
		if plant.shadow_sprite != null:
			plant.shadow_sprite.visible = false
		if ring == null:
			ring = WaterContactRing.new()
			ring.name = "WaterContactRing"
			ring.is_shroom = (pid == "sea_shroom")
			ring.z_index = -1
			plant.add_child(ring)
			plant.move_child(ring, 0)
			if not bool(plant.get_meta("_water_ripple_init", false)) and plant.is_inside_tree():
				plant.set_meta("_water_ripple_init", true)
				if DisplayServer.get_name() != "headless":
					FeedbackFX.spawn_ring_burst(plant.get_parent(), plant.position + Vector2(0.0, 14.0), Color(0.80, 0.96, 1.0, 0.55), 34.0, 0.42)
		ring.is_night = is_night_scene(plant)
		ring.phase += delta * 2.2
		ring.queue_redraw()
	elif ring != null:
		ring.visible = false

	# 睡莲、睡莲上方植物与水兵菇同步 1.5px 轻柔浮动
	if on_water and plant.anim_sprite != null:
		var t_bob := float(plant.get_meta("_water_bob_t", 0.0)) + delta * 2.1
		plant.set_meta("_water_bob_t", t_bob)
		var base_phase := float(plant.grid_pos.x * 3 + plant.grid_pos.y * 5) * 0.65
		var bob := sin(t_bob + base_phase) * 1.5
		plant.anim_sprite.position.y = 2.0 + bob


static func sync_zombie_visuals(zb: Node2D, in_water: bool, delta: float) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	sync_unit_night_tint(zb)
	var wake := zb.get_node_or_null("WaterWakeNode") as WaterWakeNode
	if not in_water:
		if wake != null:
			wake.visible = false
			wake.wake_alpha = 0.0
		return
	if wake == null:
		wake = WaterWakeNode.new()
		wake.name = "WaterWakeNode"
		var zd := zb.get("zombie_data") as ZombieData
		wake.is_dolphin = (zd != null and zd.zombie_id == "dolphin_rider")
		wake.z_index = -1
		zb.add_child(wake)
		zb.move_child(wake, 0)
	wake.visible = true
	wake.is_night = is_night_scene(zb)
	wake.wake_x = float(zb.get_meta("_water_wake_x", 10.0))
	wake.wake_y = float(zb.get_meta("_water_line_y", 26.0))
	var moving := not bool(zb.get("is_eating")) and not bool(zb.get("is_stunned"))
	var target_a := 1.0 if moving else 0.0
	wake.wake_alpha = move_toward(wake.wake_alpha, target_a, maxf(0.05, delta * 2.8))
	wake.phase += delta
	wake.queue_redraw()
