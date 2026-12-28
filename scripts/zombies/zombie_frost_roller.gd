extends RefCounted
class_name ZombieFrostRoller

## Non-classic ice roller art, with a single timer for action and actual impact.
const TRAIL_OFFSET_X := 6.0
const ROLL_REACH := 145.0
const BREAK_VULN_MS := 1800
const SEAL_DURATION := 10.0

static func is_roller(z: ZombieBase) -> bool:
	return z != null and z.zombie_data != null and z.zombie_data.zombie_id == "frost_ice_roller"

static func tick_trail(z: ZombieBase, delta: float = 0.0) -> void:
	if not is_roller(z) or not z.is_active or z.current_armor_health <= 0.0: return
	var grid := z._get_grid_manager()
	if grid == null: return
	var col := clampi(int((z.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	if grid.get_terrain_at(z.row, col) == TerrainRule.TerrainType.WATER: return
	var trail_x := z.position.x + TRAIL_OFFSET_X * z.scale.x
	var lawn_right := GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	if grid.ice_trail_layer != null and trail_x < lawn_right - 1.0 and not FrozenLakeService.is_active(grid):
		grid.ice_trail_layer.extend_row_heavy_trail(z.row, trail_x, lawn_right)
	_tick_frost_spray(z, delta)
	consume_overlapping_spikes(z)
	var last_col := int(z.trait_state.get("last_ice_col", -1))
	if col != last_col:
		z.trait_state["last_ice_col"] = col
		var trail_col := col + 1
		if trail_col >= 2 and trail_col < GridManager.COLS:
			var cell := grid.get_cell(z.row, trail_col)
			if cell != null and not cell.is_occupied and cell.terrain_type == TerrainRule.TerrainType.GRASS:
				cell.set_terrain_type(TerrainRule.TerrainType.ICE)

static func _tick_frost_spray(z: ZombieBase, delta: float) -> void:
	if delta <= 0.0 or z.get_parent() == null or z.is_hidden_in_fog() or z.is_eating: return
	var cd := float(z.trait_state.get("frost_fx_cd", 0.0)) - delta
	if cd > 0.0: z.trait_state["frost_fx_cd"] = cd; return
	z.trait_state["frost_fx_cd"] = 0.24
	var p := z.position + Vector2(TRAIL_OFFSET_X * z.scale.x - 10.0, 28.0)
	var puff := ColorRect.new(); puff.size = Vector2(9.0, 6.0); puff.position = p
	puff.color = Color(0.84, 0.96, 1.0, 0.72); puff.z_index = 3; puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z.get_parent().add_child(puff)
	var tw := puff.create_tween().set_parallel(true)
	tw.tween_property(puff, "position", p + Vector2(randf_range(16.0, 34.0), randf_range(-18.0, -4.0)), 0.36)
	tw.tween_property(puff, "modulate:a", 0.0, 0.36)
	tw.chain().tween_callback(puff.queue_free)

static func on_roll_warn(z: ZombieBase, reach: float) -> void:
	if z.get_parent() == null or z.is_hidden_in_fog(): return
	var parent := z.get_parent()
	FeedbackFX.spawn_ring_burst(parent, z.position + Vector2(-reach * 0.45, 22), Color(0.45, 0.86, 1.0, 0.82), reach * 0.55, 0.95)
	var zone := ColorRect.new(); zone.name = "RollerTelegraph"
	zone.position = z.position + Vector2(-reach, -34.0); zone.size = Vector2(reach + 12.0, 82.0)
	zone.color = Color(0.38, 0.84, 1.0, 0.22); zone.z_index = 1; zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(zone)
	var tw := zone.create_tween()
	tw.tween_property(zone, "color:a", 0.42, 0.55)
	tw.tween_property(zone, "color:a", 0.0, 0.65)
	tw.tween_callback(zone.queue_free)

static func crush_plant(z: ZombieBase, p: PlantBase) -> bool:
	if not is_instance_valid(p) or not p.is_active or p.plant_data == null or p.plant_data.plant_type == "trap":
		return false
	var max_hp := maxf(0.0, float(p.get("max_effective_health")))
	var crush_d: float
	if p.plant_data.plant_id == "giant_wallnut":
		crush_d = HeavyOrdnanceService.cap_defender_crush_damage(p, maxf(350.0, max_hp * 0.5))
	elif p.plant_data.plant_id == "garlic" and p.star_level >= 3:
		crush_d = HeavyOrdnanceService.cap_defender_crush_damage(p, max_hp * 0.55)
	else:
		crush_d = HeavyOrdnanceService.cap_defender_crush_damage(p, maxf(9999.0, (max_hp + 1000.0) * 3.0))
	p.take_damage(crush_d, z)
	if z.get_parent() != null and not z.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(z.get_parent(), p.position, Color(0.55, 0.90, 1.0, 0.8), 62.0, 0.35)
	return true

static func on_before_bite(z: ZombieBase, plant: Node) -> Variant:
	if not is_roller(z) or z.current_armor_health <= 0.0:
		return null
	var p := plant as PlantBase
	if not crush_plant(z, p):
		return null
	var survived := is_instance_valid(p) and p.is_active
	var stalled := survived and p.plant_data != null and p.plant_data.plant_id in ["tall_nut", "giant_wallnut"]
	if z.get_parent() != null and not z.is_hidden_in_fog():
		FeedbackFX.shake_node(z.get_parent(), 5.2 if stalled else 3.8, 0.22 if stalled else 0.16)
		Sfx.play("hit_plastic" if stalled else "zomboni_crush", 0.06, -1.0 if stalled else -2.0)
	if survived:
		EarlyBossCombat.recover(z, 1.4 if stalled else 0.9)
	return true

static func on_roll_impact(z: ZombieBase) -> float:
	if z.current_armor_health <= 0.0: return 0.5
	var grid := z._get_grid_manager()
	var stalled := false; var hit_any := false
	if grid != null:
		FrozenLakeService.on_heavy_impact(grid, z.row, clampi(int((z.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1), 60.0)
		for c in range(GridManager.COLS):
			var p := grid.get_bite_target_at(z.row, c) as PlantBase
			if not is_instance_valid(p) or not p.is_active or p.plant_data == null or p.plant_data.plant_type == "trap": continue
			var dx := z.position.x - p.position.x
			if dx >= -12.0 and dx <= ROLL_REACH:
				if crush_plant(z, p):
					hit_any = true
					if is_instance_valid(p) and p.is_active and p.plant_data.plant_id in ["tall_nut", "giant_wallnut"]:
						stalled = true
	if hit_any and z.get_parent() != null and not z.is_hidden_in_fog():
		FeedbackFX.shake_node(z.get_parent(), 5.2 if stalled else 3.8, 0.22 if stalled else 0.16)
		if stalled:
			Sfx.play("hit_plastic", 0.06, -1.0)
		else:
			Sfx.play("zomboni_crush", 0.06, -2.0)
	EarlyBossCombat.lay_trail(z)
	return 1.4 if stalled else 0.8

static func on_armor_broken(z: ZombieBase) -> void:
	z.trait_state["early_vulnerability_until"] = BattleClock.now_ms() + BREAK_VULN_MS
	if z.get_parent() == null or z.is_hidden_in_fog(): return
	FeedbackFX.spawn_ring_burst(z.get_parent(), z.position + Vector2(-28, 18), Color(0.75, 0.93, 1.0, 0.9), 72.0, 0.38)
	FeedbackFX.shake_node(z.get_parent(), 4.5, 0.2)

static func on_spike_hit(z: ZombieBase) -> void:
	if not is_roller(z) or not z.is_active or z.get_parent() == null or z.is_hidden_in_fog(): return
	var now := BattleClock.now_ms()
	if now < int(z.trait_state.get("spike_fx_until", 0)): return
	z.trait_state["spike_fx_until"] = now + 260
	FeedbackFX.spawn_hit_spark(z.get_parent(), z.position + Vector2(-34.0, 32.0), Color(1.0, 0.84, 0.38))


static func consume_spike_on_hit(z: ZombieBase, spike: PlantBase, dmg: float) -> bool:
	if not is_roller(z) or not z.is_active or z.current_armor_health <= 0.0:
		return false
	if not is_instance_valid(spike) or not spike.is_active or bool(spike.get_meta("_roller_consumed", false)):
		return false
	spike.set_meta("_roller_consumed", true)
	z.take_damage(maxf(0.0, dmg), "trap")
	on_spike_hit(z)
	if z.get_parent() != null and not z.is_hidden_in_fog():
		Sfx.play("hit_plastic", 0.08, -2.0)
		FeedbackFX.shake_node(z.get_parent(), 2.8, 0.14)
	spike.die()
	return true


static func consume_overlapping_spikes(z: ZombieBase) -> void:
	if not is_roller(z) or not z.is_active or z.current_armor_health <= 0.0:
		return
	var grid := z._get_grid_manager()
	if grid == null:
		return
	for c in range(GridManager.COLS):
		var cell := grid.get_cell(z.row, c)
		if cell == null:
			continue
		var p := cell.current_plant as PlantBase
		if p == null or not is_instance_valid(p) or not p.is_active or p.plant_data == null:
			continue
		if p.plant_data.plant_id in ["spikeweed", "spikerock"] and absf(p.position.x - z.position.x) <= 56.0:
			consume_spike_on_hit(z, p, p.get_effective_stat("attack_damage"))

static func attach_seal_overlay(cell: Node, duration: float = SEAL_DURATION) -> void:
	var old := cell.get_node_or_null("EarlyIceTrail")
	if old != null: old.queue_free()
	var root := Node2D.new(); root.name = "EarlyIceTrail"; root.z_index = 1
	var frame := ColorRect.new(); frame.position = Vector2(-46, -40); frame.size = Vector2(92, 80)
	frame.color = Color(0.32, 0.74, 1.0, 0.16); frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	for pts in [
		[Vector2(-44, -36), Vector2(-24, -18), Vector2(-10, -24)],
		[Vector2(44, -34), Vector2(22, -16), Vector2(30, -2)],
		[Vector2(-42, 32), Vector2(-18, 18), Vector2(-6, 26)],
	]:
		var ln := Line2D.new(); ln.width = 2.0; ln.default_color = Color(0.88, 0.98, 1.0, 0.78)
		for pt: Vector2 in pts: ln.add_point(pt)
		root.add_child(ln)
	var bar_bg := ColorRect.new(); bar_bg.position = Vector2(-42, 36); bar_bg.size = Vector2(84, 5)
	bar_bg.color = Color(0.08, 0.22, 0.36, 0.65); bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_bg)
	var bar := ColorRect.new(); bar.position = Vector2(-42, 36); bar.size = Vector2(84, 5)
	bar.color = Color(0.62, 0.93, 1.0, 0.95); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	cell.add_child(root)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(bar, "size:x", 0.0, duration)
	tw.chain().tween_callback(root.queue_free)
	var fade := root.create_tween()
	fade.tween_interval(maxf(0.1, duration - 1.2))
	fade.tween_property(root, "modulate:a", 0.0, 1.2)

static func walk(z: ZombieBase) -> String:
	if z.current_armor_health <= 0.0: return "damaged2"
	return "damaged1" if z.current_armor_health < z.zombie_data.armor_health * z.custom_hp_mult * 0.66 else "walk"

static func action(z: ZombieBase) -> String:
	var pose := str(z.trait_state.get("early_pose",""))
	if pose=="roll" and z.current_armor_health>0.0: return "roll"
	if pose=="recover":
		if bool(z.trait_state.get("roller_break",false)): return "wheel_break"
		return "recover_broken" if z.current_armor_health<=0.0 else "recover"
	return ("eat_broken" if z.current_armor_health<=0.0 else "eat") if z.is_eating else walk(z)

static func sync_damage(z: ZombieBase) -> void:
	if not is_roller(z) or z.anim_sprite==null or z.anim_sprite.sprite_frames==null: return
	var target:=action(z)
	if z.anim_sprite.sprite_frames.has_animation(target) and z.anim_sprite.animation!=target:
		z.anim_sprite.play(target)

static func tick_pose(z: ZombieBase, pose: String, remaining: float) -> void:
	if pose not in ["roll","recover"] or z.anim_sprite==null or z.anim_sprite.sprite_frames==null: return
	sync_damage(z)
	var a:=z.anim_sprite
	var n:=a.sprite_frames.get_frame_count(a.animation)
	var duration:=1.2 if pose=="roll" else (0.6 if bool(z.trait_state.get("roller_break",false)) else (0.8 if z.current_armor_health>0.0 else 0.6))
	a.set_frame_and_progress(clampi(floori((1.0-clampf(remaining/duration,0.0,1.0))*n),0,n-1),0.0)

static func spawn_death(z: ZombieBase) -> bool:
	if not is_roller(z) or z.get_parent()==null or z.anim_sprite==null: return false
	var frames:=z.anim_sprite.sprite_frames
	var anim:="die" if z.current_armor_health<=0.0 else "die_intact"
	if frames==null or not frames.has_animation(anim): return false
	var sp:=AnimatedSprite2D.new()
	sp.name="FrostRollerDeath"; sp.sprite_frames=frames;sp.z_index=4
	sp.position=z.position+z.anim_sprite.position*z.scale
	sp.scale=z.anim_sprite.scale*z.scale;sp.flip_h=z.anim_sprite.flip_h
	sp.modulate=z._get_base_tint()
	if z._last_damage_type=="burn": sp.modulate=Color(0.53,0.50,0.48)
	z.get_parent().add_child(sp)
	sp.play(anim)
	sp.animation_finished.connect(func():
		if not is_instance_valid(sp): return
		var tw:=sp.create_tween()
		tw.tween_interval(0.25);tw.tween_property(sp,"modulate:a",0.0,0.4);tw.tween_callback(sp.queue_free))
	return true
