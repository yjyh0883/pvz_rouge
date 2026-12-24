extends RefCounted

static func corpse_for(gm: Node, id: String, before: Array[int]) -> AnimatedSprite2D:
	for n in gm.get_children():
		if n is AnimatedSprite2D and str(n.get_meta("canal_death_id","")) == id and not n.get_instance_id() in before:
			return n
	return null

static func run(r: Node) -> void:
	for id in ZombieCanalDeathFX.IDS:
		var sf := ZombieCanalDeathFX.get_frames(id)
		r.call("_ok", sf != null and sf.has_animation("death_forward") and sf.has_animation("death_forward_alt") and sf.get_frame_count("death_forward") == 10 and sf.get_frame_count("death_forward_alt") == 10 and not sf.get_animation_loop("death_forward") and sf.get_frame_texture("death_forward",0).get_size() == Vector2(408,240), "CDEATH art %s: 2 dedicated nonlooping state strips" % id)
	RunData.start_brain_run("ocd",["wallnut","lily_pad"],"day_frontyard","normal",78124)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	for i in range(ZombieCanalDeathFX.IDS.size()):
		var id := ZombieCanalDeathFX.IDS[i]
		for broken in [false,true]:
			var zs := DebugActions.spawn_zombie_at(gm,Vector2(850,gm.grid_manager.grid_to_world(i,0).y),i,id)
			if zs.is_empty(): r.call("_ok",false,"CDEATH spawn "+id);continue
			var z := zs[0]
			z.set_process(false)
			if broken:
				z.strip_metal_armor(z.current_armor_health)
				z.take_damage(z.zombie_data.max_health * 0.65)
			var old: Array[int]=[]
			for n in gm.get_children():
				if n.has_meta("canal_death_id"): old.append(n.get_instance_id())
			var pos:=z.position
			var expected:="death_forward_alt" if broken else "death_forward"
			var is_broken_before := z.armor_broken
			z.die()
			var c:=corpse_for(gm,id,old)
			r.call("_ok", c != null and c.animation == expected and c.position.is_equal_approx(pos+z._base_sprite_pos*z.scale) and not z.is_active and z.arm_dropped and z.armor_broken == is_broken_before,"CDEATH %s %s: exact armor state, armless, positioned and single corpse" % [id,expected])
			if c != null:
				z.die()
				var total:=0
				for n in gm.get_children():
					if n.has_meta("canal_death_id") and not n.get_instance_id() in old:total+=1
				r.call("_ok",total==1,"CDEATH %s %s: repeat die cannot duplicate corpse" % [id,expected])
				c.animation_finished.emit();c.call("_process",0.66)
				r.call("_ok",c.is_queued_for_deletion(),"CDEATH %s %s: corpse cleans up" % [id,expected])
			await gm.get_tree().process_frame
	await water_cases(r,gm)
	await r.call("_free_game",gm)
	RunData.reset_run()


static func water_fx_for(gm: Node, id: String) -> Node2D:
	for n in gm.get_children():
		if n is Node2D and str(n.get_meta("canal_water_death_id","")) == id and not n.is_queued_for_deletion(): return n
	return null

static func water_cases(r: Node, gm: GameManager) -> void:
	gm.grid_manager.apply_terrain_preset("pool_canal", {})
	# Explicit pool tile: the right-side dry road must never be water.
	gm.grid_manager.get_cell(2, 4).set_terrain_type(TerrainRule.TerrainType.WATER)
	for id in ZombieCanalWaterDeathFX.IDS:
		for broken in ([false,true] if id in ZombieCanalDeathFX.IDS else [true]):
			var pos := gm.grid_manager.grid_to_world(2,4)
			var zs := DebugActions.spawn_zombie_at(gm,pos,2,id)
			if zs.is_empty(): r.call("_ok",false,"CWATER spawn "+id);continue
			var z := zs[0]
			z.set_process(false)
			if broken:
				z.strip_metal_armor(z.current_armor_health)
				z.take_damage(z.zombie_data.max_health*0.60)
			# Enter water normally before death, including diver loop.
			z._process(0.01)
			z._process(0.70)
			z.die()
			var fx := water_fx_for(gm,id)
			var state := "head_drop_sink" if id not in ZombieCanalDeathFX.IDS else ("death_forward_alt" if broken else "death_forward")
			r.call("_ok",fx != null and fx.get_meta("canal_water_death_state") == state and not z.is_active and z.arm_dropped,"CWATER %s %s: correct state, water-only corpse" % [id,state])
			if fx != null:
				var sp := fx.get_node("SubmergingBody") as Sprite2D
				var mat := sp.material as ShaderMaterial
				var start_y := sp.position.y
				if id not in ZombieCanalDeathFX.IDS: r.call("_ok",fx.get_node_or_null("DetachedHead") is Sprite2D,"CWATER %s separate head, headless body" % id)
				r.call("_ok",mat != null and is_equal_approx(float(mat.get_shader_parameter("cutoff_y")),fx.global_position.y+BodyShaderHelper.WATER_LINE_OFFSET_Y),"CWATER %s clipped at fixed surface" % id)
				z.die()
				fx.call("_process",0.59)
				r.call("_ok",sp.position.y > start_y and sp.position.x < 0.0 and sp.visible,"CWATER %s sinks and moves toward front" % id)
				fx.call("_process",0.55)
				r.call("_ok",not sp.visible and not fx.is_queued_for_deletion(),"CWATER %s body sinks, bubbles remain" % id)
				fx.call("_process",0.6)
				r.call("_ok",fx.is_queued_for_deletion(),"CWATER %s cleans up entire effect" % id)
			await gm.get_tree().process_frame
	var road := DebugActions.spawn_zombie_at(gm,Vector2(GridManager.GRID_START_X+GridManager.CELL_SIZE.x*GridManager.COLS+20,gm.grid_manager.grid_to_world(2,4).y),2,"canal_diver")
	if not road.is_empty():
		var z := road[0]
		z.set_meta("_water_submerged",true)
		r.call("_ok",not ZombieCanalWaterDeathFX.on_pool_cell(z),"CWATER dry road ignores stale submerged metadata")
		z.die()
		r.call("_ok",water_fx_for(gm,"canal_diver")==null,"CWATER dry road keeps land death")
		await gm.get_tree().process_frame

