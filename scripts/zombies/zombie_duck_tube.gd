extends RefCounted
class_name ZombieDuckTube

## Ducky-tube art already has the submerged torso and baked water ripples.
## Gameplay remains basic aquatic biting; armor only changes the sheet state.
const IDS := ["duck_tube", "duck_cone", "duck_bucket"]


## A complete navigable water lane starts at column 0. Small puddles and
## disconnected wet patches are not duck spawn lanes.
const WATER_RENDER_Y := 36.0
const ENTRY_MARGIN := 28.0

static func pool_span(grid: Node, row: int) -> Vector2:
	if grid == null or grid.call("get_cell", row, 0) == null: return Vector2.ZERO
	var first: Vector2 = grid.call("grid_to_world", row, 0)
	var next: Vector2 = grid.call("grid_to_world", row, 1)
	var width := next.x-first.x
	if width <= 0.0: return Vector2.ZERO
	var count := 0
	for col in range(64):
		if grid.call("get_cell", row, col) == null or int(grid.call("get_terrain_at",row,col)) != TerrainRule.TerrainType.WATER: break
		count += 1
	if count < 5: return Vector2.ZERO
	return Vector2(first.x-width*0.5, first.x-width*0.5+width*count)

static func pool_spawn_position(grid: Node, row: int, x: float) -> Variant:
	var span := pool_span(grid,row)
	if span.y <= span.x: return null
	var center: Vector2 = grid.call("grid_to_world",row,0)
	return Vector2(clampf(x,span.x+1.0,span.y-ENTRY_MARGIN),center.y)

static func prepare_spawn_entry(grid: Node, entry: Dictionary) -> Dictionary:
	if not str(entry.get("id","")) in IDS: return entry
	var rows: Array[int] = []
	if grid != null:
		for r in range(64):
			if grid.call("get_cell",r,0) == null: break
			if pool_span(grid,r).y > 0.0: rows.append(r)
	var chosen := int(entry.get("row",-1))
	var debug := bool(entry.get("debug_spawn",false))
	if rows.is_empty() or (debug and chosen not in rows):
		if debug: return {}
		var fallback := entry.duplicate(true); fallback["id"] = "polevault"; fallback.erase("spawn_pos"); return fallback
	if chosen not in rows: chosen = rows.pick_random()
	var out := entry.duplicate(true)
	out["row"] = chosen
	var requested: Variant = out.get("spawn_pos", Vector2(100000.0,0))
	var request: Vector2 = requested if requested is Vector2 else Vector2(100000.0,0)
	out["spawn_pos"] = pool_spawn_position(grid,chosen,request.x)
	out.erase("from_grave")
	return out

## No duck may advance into a dry cell. At the end of the pool, the existing
## row cleaner still gets its normal chance; otherwise the breach resolves.
static func guard_water(zb: Node2D) -> bool:
	if not is_duck(zb) or in_pool(zb): return false
	var grid := zb.call("_get_grid_manager") as Node
	var row := int(zb.get("row"))
	var span := pool_span(grid,row)
	if span.y <= span.x:
		if not in_pool(zb): zb.call("die");return true
		return false
	if zb.position.x < span.x:
		zb.position.x = span.x+1.0
		for mower in zb.get_parent().get_children():
			if mower is Node2D and mower.has_method("_activate") and int(mower.get("row")) == row and not mower.is_queued_for_deletion():
				if not bool(mower.get("is_running")): mower.call("_activate");return true
				if mower.position.x <= zb.position.x+160.0: return true
		zb.call("_reach_house");return true
	if zb.position.x >= span.y: zb.position.x = span.y-ENTRY_MARGIN
	if not in_pool(zb): zb.call("die");return true
	return false

static func clamp_pushback(zb: Node2D) -> void:
	if not is_duck(zb): return
	var grid := zb.call("_get_grid_manager") as Node
	var span := pool_span(grid,int(zb.get("row")))
	if span.y > span.x: zb.position.x = clampf(zb.position.x, span.x+1.0,span.y-ENTRY_MARGIN)

static func id_of(zb: Node) -> String:
	if zb == null: return ""
	var zd := zb.get("zombie_data") as Resource
	return str(zd.get("zombie_id")) if zd != null else ""

static func is_duck(zb: Node) -> bool:
	return id_of(zb) in IDS

static func in_pool(zb: Node2D) -> bool:
	var grid := zb.call("_get_grid_manager") as Node
	if grid == null: return false
	var first: Vector2 = grid.call("grid_to_world", 0, 0)
	var next: Vector2 = grid.call("grid_to_world", 0, 1)
	var width := next.x - first.x
	if width <= 0.0: return false
	var col := int(floor((zb.position.x - first.x + width * 0.5) / width))
	return col >= 0 and grid.call("get_cell", int(zb.get("row")), col) != null and int(grid.call("get_terrain_at", int(zb.get("row")), col)) == TerrainRule.TerrainType.WATER

static func action(zb: Node, eating: bool) -> String:
	var base := "eat" if eating else "swim"
	var broken := id_of(zb) != "duck_tube" and (bool(zb.get("armor_broken")) or float(zb.get("current_armor_health")) <= 0.0)
	return base + ("_alt" if broken else "")

static func sync_water(zb: Node2D, water: bool) -> bool:
	if not is_duck(zb): return false
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp == null: return true
	zb.set_meta("_water_submerged", water)
	WaterUnitVisualHelper.sync_zombie_visuals(zb, water, 0.016)
	zb.set_meta("_water_sink_offset", WATER_RENDER_Y if water else 0.0)
	zb.set_meta("_duck_render_y", WATER_RENDER_Y if water else 0.0)
	var shadow := zb.get("shadow_sprite") as CanvasItem
	if shadow != null: shadow.visible = false
	sp.visible = water
	BodyShaderHelper.clear_body_clip(sp)
	var ripple := zb.get_node_or_null("WaterRipple") as CanvasItem
	if ripple != null: ripple.visible = false
	sp.position.y = (zb.get("_base_sprite_pos") as Vector2).y + (WATER_RENDER_Y if water else 0.0)
	var wanted := action(zb, bool(zb.get("is_eating")))
	if sp.sprite_frames != null and sp.sprite_frames.has_animation(wanted) and str(sp.animation) != wanted: sp.play(wanted)
	return true

static func armor_break(zb: Node2D, suppress_pop: bool) -> bool:
	if id_of(zb) not in ["duck_cone", "duck_bucket"]: return false
	if not suppress_pop and in_pool(zb) and not bool(zb.call("is_hidden_in_fog")) and zb.get_parent() != null:
		var part := Sprite2D.new()
		var file := "bucket_broken.png" if id_of(zb)=="duck_bucket" else "cone_broken.png"
		part.texture = load("res://assets/zombies/parts/"+file) as Texture2D
		part.scale = zb.scale*0.78
		part.modulate = zb.call("_get_base_tint")
		part.z_index = 6
		part.position = zb.position+Vector2(-2.0,WATER_RENDER_Y-66.0)*zb.scale
		zb.get_parent().add_child(part)
		var tw := part.create_tween()
		tw.tween_property(part,"position",part.position+Vector2(16,-25)*zb.scale,0.16)
		tw.parallel().tween_property(part,"rotation",1.2,0.16)
		tw.tween_property(part,"position",zb.position+Vector2(30,28)*zb.scale,0.36)
		tw.parallel().tween_property(part,"rotation",2.8,0.36)
		tw.tween_property(part,"modulate:a",0.0,0.18)
		tw.tween_callback(part.queue_free)
	return true

static func spawn_death(zb: Node2D) -> bool:
	if not is_duck(zb) or zb.get_parent() == null: return false
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp == null or sp.sprite_frames == null: return false
	if not in_pool(zb): return true
	var death := "die"
	if not sp.sprite_frames.has_animation(death): return false
	# The source has a headless body sinking. Its detached head is separately
	# composited in the strip; never emit the generic land corpse a second time.
	var corpse := AnimatedSprite2D.new()
	corpse.name = "DuckTubeCorpse"
	corpse.set_meta("duck_death_id", id_of(zb))
	corpse.set_meta("duck_death_water", death == "die")
	corpse.z_index = 5
	corpse.sprite_frames = sp.sprite_frames
	corpse.flip_h = sp.flip_h
	corpse.scale = sp.scale * zb.scale
	corpse.position = zb.position + Vector2((-1 if sp.flip_h else 1) * (zb.get("_base_sprite_pos") as Vector2).x, (zb.get("_base_sprite_pos") as Vector2).y + WATER_RENDER_Y) * zb.scale
	corpse.modulate = zb.call("_get_base_tint")
	zb.get_parent().add_child(corpse)
	corpse.animation_finished.connect(func() -> void:
		if not is_instance_valid(corpse): return
		var tw := corpse.create_tween()
		if death == "die_land": tw.tween_interval(0.2)
		tw.tween_property(corpse, "modulate:a", 0.0, 0.25)
		tw.tween_callback(corpse.queue_free)
	)
	corpse.play(death)
	if float(zb.get("current_armor_health")) > 0.0: armor_break(zb, false)
	return true
