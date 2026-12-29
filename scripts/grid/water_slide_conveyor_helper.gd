extends RefCounted
class_name WaterSlideConveyorHelper

## 屋顶水上乐园「顺流漂移滑道 · 末端拦停排队」（方案 A + A1）
## 每 11s（提前 2s 左向波纹预警）将水路行 [1,3] 的浮水植物整栈平滑左移 1 格；
## 左端充气防撞浮标处停靠排队（绝不坠毁），成功位移的植物获得 4s 冲浪加速 (+20% 攻速)。
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const WATER_ROWS: Array[int] = [1, 3]
const ANCHOR_PLANT_IDS: Array[String] = ["wallnut", "tall_nut"]
const FLAT_ZONE_MIN_COL := 5
const PULSE_INTERVAL := 11.0
const TELEGRAPH_SEC := 2.0
const SLIDE_ANIM_SEC := 0.42
const SURGE_FX_SEC := 0.55
const SURF_DURATION_MS := 4000
const SURF_SPEED_MULT := 1.20
const SURF_META := "water_slide_surf_until_ms"
const SURF_TINT_KEY := "water_slide_surf"
const SURF_TINT_COLOR := Color(0.84, 1.08, 1.20)
const BUMPER_X := 158.0
const BUMPER_HALF_H := 22.0
const SLIDE_TWEEN_META := "_water_slide_tw"


static func init_state() -> Dictionary:
	return {"timer": PULSE_INTERVAL, "telegraph": 0.0, "surge_fx": 0.0, "pulse_count": 0}


static func reset_conveyor_state(state: Dictionary) -> void:
	state["timer"] = PULSE_INTERVAL; state["telegraph"] = 0.0
	state["surge_fx"] = 0.0; state["pulse_count"] = 0


static func tick(grid: Node, state: Dictionary, delta: float) -> bool:
	if grid == null or not WaterUnitVisualHelper.is_waterpark_roof(grid):
		return false
	var gm: Node = grid.get_tree().get_first_node_in_group("game_manager") if grid.is_inside_tree() else null
	var prev_surge := float(state.get("surge_fx", 0.0))
	if gm != null and int(gm.get("game_state")) != 1:
		var kept := maxf(0.0, prev_surge - delta)
		state["surge_fx"] = kept
		return prev_surge > 0.0 or kept > 0.0

	var surge := maxf(0.0, prev_surge - delta)
	var t := float(state.get("timer", PULSE_INTERVAL)) - delta
	var tele := clampf((TELEGRAPH_SEC - t) / TELEGRAPH_SEC, 0.0, 1.0) if t <= TELEGRAPH_SEC else 0.0
	var pulsed := false

	if t <= 0.0:
		t = PULSE_INTERVAL
		tele = 0.0
		surge = SURGE_FX_SEC
		var pcnt := int(state.get("pulse_count", 0)) + 1
		state["pulse_count"] = pcnt
		pulsed = true
		var moved := execute_pulse(grid, (pcnt % 2) == 0)
		if moved > 0:
			Sfx.play("water_splash", 0.08, -6.0)

	state["timer"] = t
	state["telegraph"] = tele
	state["surge_fx"] = surge
	return pulsed or tele > 0.0 or surge > 0.0


static func _is_cell_empty(cell: Node) -> bool:
	return not bool(cell.get("is_occupied")) and not bool(cell.call("has_carrier")) and not bool(cell.call("has_shell"))


static func _can_receive_stack(dst: Node) -> bool:
	if dst == null or not bool(dst.get("is_available")) or int(dst.get("terrain_type")) != TerrainRule.TerrainType.WATER or not _is_cell_empty(dst):
		return false
	if bool(dst.get_meta(&"has_crater", false)) or bool(dst.get_meta("pansidong_web_active", false)) or BossCrackTileService.is_cracked(dst):
		return false
	return BattleClock.now_ms() >= int(dst.get_meta(&"lawn_potion_lock_until_ms", 0))


static func _is_net_bound(p: Node) -> bool:
	if not bool(p.get_meta("canal_net_bound", false)): return false
	var tid := int(p.get_meta("canal_net_tether_id", 0))
	if tid != 0:
		var obj: Object = instance_from_id(tid)
		if obj != null and is_instance_valid(obj) and not bool(obj.get("snapped")):
			return true
	p.set_meta("canal_net_bound", false); p.remove_meta("canal_net_tether_id")
	return false


static func is_anchored_plant(p: Node) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	var pd := p.get("plant_data") as PlantData
	return pd != null and pd.plant_id in ANCHOR_PLANT_IDS


static func _can_drift_plant(p: Node, picked: Variant) -> bool:
	if p == null or not is_instance_valid(p) or (picked != null and p == picked): return false
	if is_anchored_plant(p): return false
	var pd := p.get("plant_data") as PlantData
	if pd != null and pd.occupies_multiple_cells() and not bool(p.get_meta("bowling_mode", false)): return false
	if _is_net_bound(p) or bool(p.get_meta(&"lawn_potion_lock_glove", false)): return false
	if pd != null and pd.plant_type == "bomber":
		if pd.plant_id == "potato_mine": return true
		if pd.plant_id == "squash": return not bool(p.get("is_jumping"))
		if pd.plant_id == "explode_o_nut": return not bool(p.get("is_rolling")) and not bool(p.get("has_detonated"))
		return false
	return true


static func _grant_surf_buff(p: Node) -> void:
	if p == null or not is_instance_valid(p):
		return
	p.set_meta(SURF_META, BattleClock.now_ms() + SURF_DURATION_MS)
	if p.has_method("set_tint_factor"):
		p.call("set_tint_factor", SURF_TINT_KEY, SURF_TINT_COLOR)


static func _migrate_ladder(src: Node, dst: Node) -> void:
	if not bool(src.get_meta("has_ladder", false)):
		return
	dst.set_meta("has_ladder", true)
	if src.has_meta("ladder_plant_id"):
		dst.set_meta("ladder_plant_id", src.get_meta("ladder_plant_id"))
		src.remove_meta("ladder_plant_id")
	src.set_meta("has_ladder", false)
	var ov := src.get_node_or_null("LadderOverlay")
	if ov != null:
		ov.reparent(dst, false)


static func _start_glide_tween(p: Node, old_pos: Vector2, is_docking: bool = false) -> void:
	if DisplayServer.get_name() == "headless" or not (p is Node2D) or not is_instance_valid(p) or not p.is_inside_tree():
		return
	var n := p as Node2D
	var target_pos := n.position
	if p.has_meta(SLIDE_TWEEN_META):
		var prev_v: Variant = p.get_meta(SLIDE_TWEEN_META)
		if prev_v is Tween and (prev_v as Tween).is_valid():
			(prev_v as Tween).kill()
	n.position = old_pos
	var tw := n.create_tween()
	if is_docking:
		tw.tween_property(n, "position", target_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(n, "position", target_pos, SLIDE_ANIM_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	p.set_meta(SLIDE_TWEEN_META, tw)


static func execute_pulse(grid: Node, include_flat_zone: bool = true) -> int:
	if grid == null or not WaterUnitVisualHelper.is_waterpark_roof(grid):
		return 0
	var tactical: Node = grid.get_tree().get_first_node_in_group("tactical_controller") if grid.is_inside_tree() else null
	var picked: Variant = tactical.get("picked_plant") if tactical != null else null
	var moved_stacks := 0
	var headless := DisplayServer.get_name() == "headless"

	for r: int in WATER_ROWS:
		for c in range(1, 9):
			if not include_flat_zone and c >= FLAT_ZONE_MIN_COL:
				continue
			var src := grid.call("get_cell", r, c) as Node
			var dst := grid.call("get_cell", r, c - 1) as Node
			if src == null or dst == null:
				continue
			if int(src.get("terrain_type")) != TerrainRule.TerrainType.WATER or not _can_receive_stack(dst):
				continue
			if _is_cell_empty(src):
				continue

			var car: Node = src.get("carrier_plant") as Node if bool(src.call("has_carrier")) else null
			var cp: Node = src.get("current_plant") as Node
			var main: Node = cp if (bool(src.get("is_occupied")) and cp != null and is_instance_valid(cp)) else null
			var sh: Node = src.get("shell_plant") as Node if bool(src.call("has_shell")) else null

			var layers: Array[Node] = []
			if car != null: layers.append(car)
			if main != null: layers.append(main)
			if sh != null: layers.append(sh)
			if layers.is_empty(): continue
			var can_all := true
			for p: Node in layers:
				if not _can_drift_plant(p, picked): can_all = false; break
			if not can_all: continue
			var old_positions: Array[Vector2] = []
			for p: Node in layers: old_positions.append((p as Node2D).position if p is Node2D else Vector2.ZERO)
			# 原子迁移：绝不调用 src.remove_carrier()，否则会误杀载具上方的植物与护壳
			src.set("carrier_plant", null); src.set("current_plant", null); src.set("is_occupied", false); src.set("shell_plant", null)
			_migrate_ladder(src, dst)
			var dst_gp := dst.get("grid_pos") as Vector2i
			if car != null: dst.set("carrier_plant", car); car.set("grid_pos", dst_gp); car.set("carrier_id", "")
			if main != null: dst.set("current_plant", main); dst.set("is_occupied", true); main.set("grid_pos", dst_gp)
			if sh != null: dst.set("shell_plant", sh); sh.set("grid_pos", dst_gp)
			dst.call("_sync_slot_layout")

			var dst_col := c - 1
			var left_blocked := (dst_col == 0)
			if not left_blocked:
				var ahead := grid.call("get_cell", r, dst_col - 1) as Node
				left_blocked = (ahead == null or not _is_cell_empty(ahead))
			for i in range(layers.size()):
				var p: Node = layers[i]
				_grant_surf_buff(p)
				_start_glide_tween(p, old_positions[i], left_blocked)

			if not headless and grid.get_parent() != null and dst is Node2D:
				var dp := (dst as Node2D).position
				FeedbackFX.spawn_ring_burst(grid.get_parent(), dp + Vector2(0.0, 12.0), Color(0.76, 0.96, 1.0, 0.58), 32.0, 0.38)
				if left_blocked:
					FeedbackFX.spawn_ring_burst(grid.get_parent(), dp + Vector2(-20.0 if dst_col == 0 else -10.0, 12.0), Color(0.90, 0.99, 1.0, 0.68), 22.0, 0.26)
			moved_stacks += 1

	return moved_stacks


static func get_surf_speed_mult(plant: Node) -> float:
	if plant == null or not is_instance_valid(plant):
		return 1.0
	return SURF_SPEED_MULT if BattleClock.now_ms() < int(plant.get_meta(SURF_META, 0)) else 1.0


static func sync_plant_surf_tint(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant) or not plant.has_meta(SURF_META):
		return
	if BattleClock.now_ms() >= int(plant.get_meta(SURF_META, 0)):
		plant.remove_meta(SURF_META)
		if plant.has_method("clear_tint_factor"):
			plant.call("clear_tint_factor", SURF_TINT_KEY)


static func draw_slide_fx(canvas: CanvasItem, state: Dictionary, phase: float, is_night: bool) -> void:
	if canvas == null:
		return
	var tele := float(state.get("telegraph", 0.0))
	var surge := float(state.get("surge_fx", 0.0))
	var x0 := RoofLayoutHelper.ROOF_START_X

	for r: int in WATER_ROWS:
		var x1 := WaterparkOutletHelper.get_inner_max_x(r) - 34.0
		var span_w := maxf(100.0, x1 - x0)
		# 脉冲前 2s 左向双折线箭头预警
		if tele > 0.01:
			var pulse := 0.72 + 0.28 * sin(phase * 10.0)
			var alpha := minf(0.54, tele * 0.54) * pulse
			var chev_c := Color(0.78, 0.93, 1.0, alpha) if is_night else Color(0.92, 1.0, 1.0, alpha)
			for i in range(4):
				var frac := fmod(float(i) * 0.25 + phase * 0.24, 1.0)
				var cx := x1 - frac * (span_w - 40.0)
				var cy := WaterUnitVisualHelper.get_water_mid_y(r, cx)
				for dx: float in [0.0, 13.0]:
					var px := cx + dx
					var py := WaterUnitVisualHelper.get_water_mid_y(r, px)
					canvas.draw_polyline(PackedVector2Array([
						Vector2(px + 9.0, py - 11.0),
						Vector2(px - 2.0, py),
						Vector2(px + 9.0, py + 11.0),
					]), chev_c, 2.8, true)

		# 3. 推水脉冲白浪锋面
		if surge > 0.01:
			var prog := 1.0 - clampf(surge / SURGE_FX_SEC, 0.0, 1.0)
			var fx_x := x1 - prog * span_w
			var fy := WaterUnitVisualHelper.get_water_mid_y(r, fx_x)
			var fa := sin(prog * PI) * (0.58 if is_night else 0.70)
			var crest_c := Color(0.80, 0.93, 1.0, fa) if is_night else Color(0.95, 1.0, 1.0, fa)
			canvas.draw_polyline(PackedVector2Array([
				Vector2(fx_x + 12.0, fy - 24.0),
				Vector2(fx_x - 4.0, fy - 9.0),
				Vector2(fx_x + 3.0, fy + 2.0),
				Vector2(fx_x - 6.0, fy + 16.0),
				Vector2(fx_x + 10.0, fy + 24.0),
			]), crest_c, 5.5, true)
			canvas.draw_circle(Vector2(fx_x + 10.0, fy - 12.0), 4.2, Color(crest_c.r, crest_c.g, crest_c.b, fa * 0.78))
			canvas.draw_circle(Vector2(fx_x + 14.0, fy + 10.0), 3.6, Color(crest_c.r, crest_c.g, crest_c.b, fa * 0.70))
